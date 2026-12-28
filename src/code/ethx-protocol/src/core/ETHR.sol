// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {ERC20}            from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {ERC20Permit}      from "@openzeppelin/contracts/token/ERC20/extensions/ERC20Permit.sol";
import {IERC20}           from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20}        from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard}  from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

import {IETHX}      from "../interfaces/IETHX.sol";
import {IETHR}      from "../interfaces/IETHR.sol";
import {ITreasury}  from "../interfaces/ITreasury.sol";
import {IWETH}      from "../interfaces/external/IWETH.sol";
import {Errors}     from "../lib/Errors.sol";

/// @title  ETHR — Senior par-stable token of the ETHX system
/// @notice 1 ETHR targets 1 USD of treasury value. Primary mint/redeem is
///         whitelisted (arbitrageurs / market makers) and goes against the
///         Treasury. Secondary market price is defended by the PegController
///         (dividend, ATM at par, redemption at par+ε).
///
/// @dev    Redemption is at the live `redemptionValue` from the Treasury,
///         which may be < par when the treasury is underwater. That is
///         intentional and honest — par-targeting, not par-guarantee — and
///         is what makes this NOT a Ponzi: junior absorbs vol, senior absorbs
///         residual losses below floor. UI must surface RV clearly.
contract ETHR is ERC20, ERC20Permit, IETHR, ReentrancyGuard {
    using SafeERC20 for IERC20;

    uint256 internal constant WAD = 1e18;

    IETHX  public immutable ethx;
    IWETH  public immutable weth;

    // ---- Access lists ------------------------------------------------------
    mapping(address => bool) public override isWhitelisted;
    mapping(address => bool) public override isDenylisted;

    // ---- Fees & caps -------------------------------------------------------
    uint16 public mintFeeBps;     // taken from WETH-in (engorda Treasury)
    uint16 public redeemFeeBps;   // taken from WETH-out
    uint256 public mintCap;       // hard cap on total ETHR supply (anti-bootstrap-risk)

    // ---- Modifiers ---------------------------------------------------------
    modifier onlyGovernor() {
        if (msg.sender != ethx.governor()) revert Errors.NotAuthorized(msg.sender);
        _;
    }

    modifier onlyGovernorOrGuardian() {
        if (msg.sender != ethx.governor() && msg.sender != ethx.guardian()) {
            revert Errors.NotAuthorized(msg.sender);
        }
        _;
    }

    constructor(string memory name_, string memory symbol_, address ethx_, address weth_)
        ERC20(name_, symbol_)
        ERC20Permit(name_)
    {
        if (ethx_ == address(0) || weth_ == address(0)) revert Errors.ZeroAddress();
        ethx = IETHX(ethx_);
        weth = IWETH(weth_);
        mintFeeBps   = 5;   // 0.05%
        redeemFeeBps = 5;   // 0.05%
        mintCap      = type(uint256).max;
    }

    // ---- Mint / redeem -----------------------------------------------------

    /// @inheritdoc IETHR
    function mint(uint256 wethIn, uint256 minEthrOut, address receiver) external nonReentrant returns (uint256 ethrOut) {
        if (!isWhitelisted[msg.sender]) revert Errors.NotWhitelisted(msg.sender);
        if (isDenylisted[receiver])     revert Errors.Denylisted(receiver);
        if (wethIn == 0)                revert Errors.ZeroAmount();

        // Pull WETH from sender first.
        IERC20(address(weth)).safeTransferFrom(msg.sender, address(this), wethIn);

        uint256 feeWeth = (wethIn * mintFeeBps) / 10_000;
        uint256 netWeth = wethIn - feeWeth;

        // Forward all WETH (including fee) to Treasury — fee stays in treasury,
        // which is accretive to ETHX (junior) NAV.
        IERC20(address(weth)).safeTransfer(address(_treasury()), wethIn);

        ethrOut = _wethToEthrAtPar(netWeth);
        if (ethrOut < minEthrOut) revert Errors.SlippageExceeded(minEthrOut, ethrOut);
        if (totalSupply() + ethrOut > mintCap) revert Errors.MintCapExceeded();

        _mint(receiver, ethrOut);
        emit Minted(receiver, wethIn, ethrOut, feeWeth);
    }

    /// @inheritdoc IETHR
    function redeem(uint256 ethrIn, uint256 minWethOut, address receiver) external nonReentrant returns (uint256 wethOut) {
        if (isDenylisted[msg.sender])  revert Errors.Denylisted(msg.sender);
        if (ethrIn == 0)               revert Errors.ZeroAmount();

        // Compute WETH owed at current redemption value (may be < par).
        uint256 grossWeth = _ethrToWethAtRV(ethrIn);
        uint256 feeWeth   = (grossWeth * redeemFeeBps) / 10_000;
        wethOut           = grossWeth - feeWeth;

        if (wethOut < minWethOut) revert Errors.SlippageExceeded(minWethOut, wethOut);

        // Burn first, then pull WETH from treasury — keeps NAV monotonic.
        _burn(msg.sender, ethrIn);

        ITreasury t = _treasury();
        // Treasury pays both the receiver and keeps the fee (fee goes to junior).
        t.pull(receiver, wethOut);
        if (feeWeth > 0) {
            // Fee stays in the treasury, do nothing more — it remains as TCV
            // and lifts ETHX juniorNAV.
        }

        emit Redeemed(receiver, ethrIn, wethOut, feeWeth);
    }

    // ---- Quotes ------------------------------------------------------------

    function quoteMint(uint256 wethIn) external view returns (uint256) {
        uint256 net = wethIn - (wethIn * mintFeeBps) / 10_000;
        return _wethToEthrAtPar(net);
    }

    function quoteRedeem(uint256 ethrIn) external view returns (uint256) {
        uint256 gross = _ethrToWethAtRV(ethrIn);
        return gross - (gross * redeemFeeBps) / 10_000;
    }

    function redemptionValue() public view returns (uint256) {
        return _treasury().redemptionValue();
    }

    // ---- Internal pricing --------------------------------------------------

    /// @dev WETH → ETHR at par (1 ETHR = 1 USD).
    ///      ethrOut = wethIn * ethUsd / 1e18.
    function _wethToEthrAtPar(uint256 wethIn) internal view returns (uint256) {
        ITreasury t = _treasury();
        uint256 wPerUSD = t.wethPerUSD();
        if (wPerUSD == 0) revert Errors.InvalidConfig();
        // ethrOut (USD, 1e18) = wethIn / wethPerUSD
        return (wethIn * WAD) / wPerUSD;
    }

    /// @dev ETHR → WETH at live redemption value.
    ///      grossWeth = ethrIn * rvUSD * wethPerUSD / 1e36.
    function _ethrToWethAtRV(uint256 ethrIn) internal view returns (uint256) {
        ITreasury t = _treasury();
        uint256 rvUSD  = t.redemptionValue();
        uint256 wPerUSD = t.wethPerUSD();
        // ethrIn * rvUSD = USD value, * wPerUSD / 1e18 = WETH.
        // = ethrIn * rvUSD * wPerUSD / 1e36
        return (ethrIn * rvUSD * wPerUSD) / (WAD * WAD);
    }

    function _treasury() internal view returns (ITreasury) {
        return ITreasury(ethx.treasury());
    }

    // ---- Access lists ------------------------------------------------------

    function setWhitelist(address account, bool ok) external onlyGovernor {
        isWhitelisted[account] = ok;
        emit WhitelistUpdated(account, ok);
    }

    function setDenylist(address account, bool ok) external onlyGovernorOrGuardian {
        isDenylisted[account] = ok;
        emit DenylistUpdated(account, ok);
    }

    // ---- Fees & caps -------------------------------------------------------

    function setMintFeeBps(uint16 bps) external onlyGovernor {
        if (bps > 100) revert Errors.InvalidConfig(); // hard upper bound 1%
        emit MintFeeUpdated(mintFeeBps, bps);
        mintFeeBps = bps;
    }

    function setRedeemFeeBps(uint16 bps) external onlyGovernor {
        if (bps > 100) revert Errors.InvalidConfig();
        emit RedeemFeeUpdated(redeemFeeBps, bps);
        redeemFeeBps = bps;
    }

    function setMintCap(uint256 newCap) external onlyGovernor {
        emit MintCapUpdated(mintCap, newCap);
        mintCap = newCap;
    }

    // ---- Transfers --------------------------------------------------------

    /// @dev Block transfers from/to denylisted addresses (OFAC-style guardrail).
    function _update(address from, address to, uint256 value) internal override(ERC20) {
        if (from != address(0) && isDenylisted[from]) revert Errors.Denylisted(from);
        if (to   != address(0) && isDenylisted[to])   revert Errors.Denylisted(to);
        super._update(from, to, value);
    }
}
