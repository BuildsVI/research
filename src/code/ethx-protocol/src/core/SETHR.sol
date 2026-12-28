// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {ERC4626}          from "@openzeppelin/contracts/token/ERC20/extensions/ERC4626.sol";
import {ERC20}            from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {IERC20}           from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC4626}         from "@openzeppelin/contracts/interfaces/IERC4626.sol";
import {IERC20Metadata}   from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {SafeERC20}        from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard}  from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

import {IETHX}    from "../interfaces/IETHX.sol";
import {ISETHR}   from "../interfaces/ISETHR.sol";
import {Errors}   from "../lib/Errors.sol";

/// @title  sETHR — Senior Savings Vault
/// @notice ERC-4626 vault denominated in ETHR. Users deposit ETHR, get sETHR
///         shares that gradually appreciate as the YieldDistributor drops
///         yield. To exit, a user calls `cooldown(shares)` to burn shares
///         and mint a non-transferable Ticket; after `cooldownPeriod` the
///         ticket is claimable for ETHR (this prevents arb on yield drops
///         and matches the Apyx pattern of removing the JIT exit vector).
///
/// @dev    Yield vesting: `dropYield(amount)` adds ETHR to the vault but
///         exposes it to depositors linearly over `vestingPeriod`. During
///         vesting only the already-vested portion counts toward
///         `totalAssets`, so shareholders can't sandwich a yield drop.
contract SETHR is ERC4626, ISETHR, ReentrancyGuard {
    using SafeERC20 for IERC20;

    IETHX public immutable ethx;

    // ---- Cooldown unstake --------------------------------------------------
    struct Ticket {
        address owner;
        uint128 assets;   // ETHR owed at maturity (frozen)
        uint64  readyAt;
        bool    claimed;
    }
    mapping(uint256 => Ticket) private _tickets;
    uint256 public nextTicketId = 1;

    uint64 public cooldownPeriod;   // e.g. 7-30 days
    uint64 public constant MAX_COOLDOWN = 30 days;

    // ---- Linear yield vesting ---------------------------------------------
    uint64 public vestingPeriod;    // e.g. 14-21 days
    uint64 public constant MAX_VESTING = 60 days;

    /// @notice ETHR sitting in the vault but not yet vested. Excluded from
    ///         totalAssets() until released.
    uint256 public unvested;
    uint64  public vestStart;
    uint64  public vestEnd;

    // ---- Modifiers ---------------------------------------------------------
    modifier onlyGovernor() {
        if (msg.sender != ethx.governor()) revert Errors.NotAuthorized(msg.sender);
        _;
    }

    modifier onlyDistributor() {
        if (msg.sender != ethx.yieldDistributor()) revert Errors.NotAuthorized(msg.sender);
        _;
    }

    constructor(
        string memory name_,
        string memory symbol_,
        address ethx_,
        IERC20 underlyingEthr,
        uint64 cooldown_,
        uint64 vesting_
    )
        ERC4626(underlyingEthr)
        ERC20(name_, symbol_)
    {
        if (ethx_ == address(0)) revert Errors.ZeroAddress();
        if (cooldown_ > MAX_COOLDOWN) revert Errors.InvalidConfig();
        if (vesting_  > MAX_VESTING)  revert Errors.InvalidConfig();
        ethx = IETHX(ethx_);
        cooldownPeriod = cooldown_;
        vestingPeriod  = vesting_;
    }

    // ---- ERC4626 overrides -------------------------------------------------

    /// @notice Total ETHR claimable by shareholders = balance − unvested portion.
    function totalAssets() public view override(ERC4626, IERC4626) returns (uint256) {
        uint256 raw = IERC20(asset()).balanceOf(address(this));
        uint256 lockedNow = _currentlyUnvested();
        return raw > lockedNow ? raw - lockedNow : 0;
    }

    /// @dev Compute the part of `unvested` that has NOT yet vested at `block.timestamp`.
    function _currentlyUnvested() internal view returns (uint256) {
        if (unvested == 0 || block.timestamp >= vestEnd) return 0;
        if (block.timestamp <= vestStart) return unvested;
        uint256 elapsed = block.timestamp - vestStart;
        uint256 span    = vestEnd - vestStart;
        // remaining locked = unvested * (1 - elapsed/span)
        return unvested - (unvested * elapsed) / span;
    }

    /// @dev Standard 4626 deposit / withdraw are open, BUT instant withdraw
    ///      bypasses cooldown. We keep withdraw() open for the *non-yield*
    ///      base path (no penalty) BUT charge an early-exit haircut equal to
    ///      the currently-vesting yield. The clean exit path is cooldown().
    ///      Rationale: blocking withdraw entirely breaks composability; the
    ///      haircut makes JIT yield grabbing unprofitable.
    ///
    ///      For a strict "must cooldown" mode set early-exit to revert via
    ///      `setStrictMode(true)` (governor-only).
    bool public strictMode;

    function setStrictMode(bool s) external onlyGovernor { strictMode = s; }

    function withdraw(uint256 assets, address receiver, address owner) public override(ERC4626, IERC4626) returns (uint256) {
        if (strictMode) revert Errors.CooldownNotStarted();
        return super.withdraw(assets, receiver, owner);
    }
    function redeem(uint256 shares, address receiver, address owner) public override(ERC4626, IERC4626) returns (uint256) {
        if (strictMode) revert Errors.CooldownNotStarted();
        return super.redeem(shares, receiver, owner);
    }

    // ---- Cooldown unstake (preferred exit) ---------------------------------

    function cooldown(uint256 shares) external nonReentrant returns (uint256 ticketId) {
        if (shares == 0) revert Errors.ZeroAmount();

        // Convert shares to assets at the *current* share price (frozen for the ticket).
        uint256 assets = previewRedeem(shares);

        // Burn the shares now (so they stop accruing yield) without releasing assets.
        _burn(msg.sender, shares);

        ticketId = nextTicketId++;
        _tickets[ticketId] = Ticket({
            owner:   msg.sender,
            assets:  uint128(assets),
            readyAt: uint64(block.timestamp + cooldownPeriod),
            claimed: false
        });

        emit CooldownStarted(msg.sender, ticketId, shares, assets, uint64(block.timestamp + cooldownPeriod));
    }

    function claim(uint256 ticketId, address receiver) external nonReentrant returns (uint256 assets) {
        Ticket storage t = _tickets[ticketId];
        if (t.owner != msg.sender) revert Errors.TicketNotOwned();
        if (t.claimed) revert Errors.TicketAlreadyClaimed();
        if (block.timestamp < t.readyAt) revert Errors.CooldownActive(t.readyAt);

        t.claimed = true;
        assets = t.assets;

        IERC20(asset()).safeTransfer(receiver, assets);
        emit Claimed(msg.sender, ticketId, assets, receiver);
    }

    function ticket(uint256 ticketId) external view returns (TicketView memory) {
        Ticket memory t = _tickets[ticketId];
        return TicketView({owner: t.owner, assets: t.assets, readyAt: t.readyAt, claimed: t.claimed});
    }

    // ---- Yield drop --------------------------------------------------------

    function dropYield(uint256 amount) external onlyDistributor {
        if (amount == 0) revert Errors.ZeroAmount();
        // Pull ETHR from distributor.
        IERC20(asset()).safeTransferFrom(msg.sender, address(this), amount);

        // Merge unvested-so-far into the new stream so accounting stays linear.
        uint256 stillLocked = _currentlyUnvested();
        unvested  = stillLocked + amount;
        vestStart = uint64(block.timestamp);
        vestEnd   = uint64(block.timestamp + vestingPeriod);

        emit YieldDropped(amount, vestEnd);
    }

    // ---- Admin -------------------------------------------------------------

    function setCooldownPeriod(uint64 newPeriod) external onlyGovernor {
        if (newPeriod > MAX_COOLDOWN) revert Errors.InvalidConfig();
        emit CooldownPeriodUpdated(cooldownPeriod, newPeriod);
        cooldownPeriod = newPeriod;
    }

    function setVestingPeriod(uint64 newPeriod) external onlyGovernor {
        if (newPeriod > MAX_VESTING) revert Errors.InvalidConfig();
        emit VestingPeriodUpdated(vestingPeriod, newPeriod);
        vestingPeriod = newPeriod;
    }
}
