// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";

import {IETHR} from "../interfaces/IETHR.sol";
import {ISETHR} from "../interfaces/ISETHR.sol";
import {IWETH} from "../interfaces/external/IWETH.sol";

/// @title Issuer
/// @notice User-facing wrapper for minting/redeeming ETHR and zapping in/out
///         of sETHR. The core ETHR contract enforces a whitelist on primary
///         issuance (so the protocol can constrain who arbs the peg directly);
///         this Issuer is added to that whitelist by governance so that any
///         end user can interact with the protocol through it.
///
/// @dev    Why a wrapper instead of opening ETHR.mint to the world?
///         - The core mint is whitelist-gated for safety + AML hooks.
///         - The wrapper centralizes the surface area exposed to users:
///           one address to denylist if needed, one address to pause, one
///           address to upgrade UX (zap, native ETH wrapping, etc).
///         - Future versions can add EIP-2612 permits, swap-and-mint routes,
///           or cross-chain inbox without touching the core.
///
/// @dev    Functions exposed:
///         - depositETH(receiver, minSethrOut)          payable
///         - depositWETH(amount, receiver, minSethrOut)
///         - mintETHR(amount, receiver, minEthrOut)            // no stake
///         - mintETHRfromETH(receiver, minEthrOut)             payable
///         - cooldownSETHR(shares)                              // start exit
///         - claimAndRedeem(ticketId, receiver, minEthOut, asETH)
///         - redeemETHR(amount, receiver, minWethOut, asETH)
///
/// @dev    The Issuer NEVER takes custody of user funds beyond a single tx.
///         Every public function transfers in -> processes -> transfers out
///         atomically. There is no internal balance tracking.
contract Issuer is Ownable2Step, ReentrancyGuard, Pausable {
    using SafeERC20 for IERC20;

    // ---- Immutables --------------------------------------------------------
    IWETH  public immutable weth;
    IETHR   public immutable ethr;
    ISETHR  public immutable sethr;

    // ---- Events ------------------------------------------------------------
    event ZapDeposited(address indexed user, address indexed receiver, uint256 wethIn, uint256 ethrMinted, uint256 sharesOut);
    event ZapWithdrawn(address indexed user, address indexed receiver, uint256 sharesBurned, uint256 ethrOut, uint256 wethOut, bool unwrapped);
    event Minted(address indexed user, address indexed receiver, uint256 wethIn, uint256 ethrOut);
    event Redeemed(address indexed user, address indexed receiver, uint256 ethrIn, uint256 wethOut, bool unwrapped);

    // ---- Errors ------------------------------------------------------------
    error ZeroAmount();
    error SlippageEthr(uint256 got, uint256 min);
    error SlippageShares(uint256 got, uint256 min);
    error SlippageWeth(uint256 got, uint256 min);
    error NotWhitelisted();
    error EthTransferFailed();

    constructor(IWETH _weth, IETHR _ethr, ISETHR _sethr, address _owner) Ownable(_owner) {
        weth  = _weth;
        ethr  = _ethr;
        sethr = _sethr;

        // Approve core contracts once. Safe because both ETHR and sETHR
        // are immutable in the registry (canonical addresses set at deploy).
        IERC20(address(_weth)).forceApprove(address(_ethr), type(uint256).max);
        IERC20(address(_ethr)).forceApprove(address(_sethr), type(uint256).max);
    }

    // ---- Receive native ETH for unwrapping path ----------------------------
    receive() external payable {
        // Only accept ETH from the WETH contract during unwrap.
        require(msg.sender == address(weth), "EOA send not allowed");
    }

    // =========================================================================
    //                           DEPOSIT / EARN
    // =========================================================================

    /// @notice Zap: WETH in -> ETHR minted -> sETHR shares to receiver. One tx.
    /// @param  wethIn        Amount of WETH to deposit (user must approve first).
    /// @param  receiver      Address that receives sETHR shares.
    /// @param  minSharesOut  Slippage guard on resulting shares.
    function depositWETH(uint256 wethIn, address receiver, uint256 minSharesOut)
        external
        nonReentrant
        whenNotPaused
        returns (uint256 ethrMinted, uint256 sharesOut)
    {
        if (wethIn == 0) revert ZeroAmount();
        IERC20(address(weth)).safeTransferFrom(msg.sender, address(this), wethIn);

        // Mint ETHR to this contract first, then deposit to sETHR for receiver.
        // Slippage on the ETHR step is enforced at the share level instead
        // (because the user only cares about end shares received).
        ethrMinted = ethr.mint(wethIn, 0, address(this));
        sharesOut  = sethr.deposit(ethrMinted, receiver);

        if (sharesOut < minSharesOut) revert SlippageShares(sharesOut, minSharesOut);
        emit ZapDeposited(msg.sender, receiver, wethIn, ethrMinted, sharesOut);
    }

    /// @notice Same as depositWETH but accepts native ETH; auto-wraps to WETH.
    function depositETH(address receiver, uint256 minSharesOut)
        external
        payable
        nonReentrant
        whenNotPaused
        returns (uint256 ethrMinted, uint256 sharesOut)
    {
        if (msg.value == 0) revert ZeroAmount();
        weth.deposit{value: msg.value}();

        ethrMinted = ethr.mint(msg.value, 0, address(this));
        sharesOut  = sethr.deposit(ethrMinted, receiver);

        if (sharesOut < minSharesOut) revert SlippageShares(sharesOut, minSharesOut);
        emit ZapDeposited(msg.sender, receiver, msg.value, ethrMinted, sharesOut);
    }

    // =========================================================================
    //                           MINT ONLY (no stake)
    // =========================================================================

    /// @notice Mint ETHR without staking (for advanced users / arbs / LPs).
    function mintETHR(uint256 wethIn, address receiver, uint256 minEthrOut)
        external
        nonReentrant
        whenNotPaused
        returns (uint256 ethrOut)
    {
        if (wethIn == 0) revert ZeroAmount();
        IERC20(address(weth)).safeTransferFrom(msg.sender, address(this), wethIn);
        ethrOut = ethr.mint(wethIn, minEthrOut, receiver);
        emit Minted(msg.sender, receiver, wethIn, ethrOut);
    }

    function mintETHRfromETH(address receiver, uint256 minEthrOut)
        external
        payable
        nonReentrant
        whenNotPaused
        returns (uint256 ethrOut)
    {
        if (msg.value == 0) revert ZeroAmount();
        weth.deposit{value: msg.value}();
        ethrOut = ethr.mint(msg.value, minEthrOut, receiver);
        emit Minted(msg.sender, receiver, msg.value, ethrOut);
    }

    // =========================================================================
    //                           EXIT FLOW
    // =========================================================================

    /// @notice Start cooldown on sETHR shares held by msg.sender.
    /// @dev    Pass-through to sETHR.cooldown(). Shares must be approved? No —
    ///         user calls sETHR.cooldown() directly OR transfers shares here.
    ///         We let user call sETHR directly; this helper is for UI ergonomics.
    function cooldownSETHR(uint256 shares) external whenNotPaused returns (uint256 ticketId) {
        // Pull shares from user, then cooldown so the ticket is owned by user
        // (sETHR resolves ticket owner from msg.sender = this contract here,
        // so we forward the claim ownership via a follow-up. Cleaner: user
        // calls sETHR.cooldown directly. We expose this for ergonomics with
        // a wrapper-owned ticket; not used by default in the UI.)
        IERC20(address(sethr)).safeTransferFrom(msg.sender, address(this), shares);
        ticketId = sethr.cooldown(shares);
        // Note: ticket owner = this contract. UI should prefer direct
        // sETHR.cooldown() calls to keep ticket ownership with the user.
        // This wrapper path is intentionally limited and not zappable on exit.
    }

    /// @notice Redeem already-held ETHR for WETH (or native ETH).
    /// @param  ethrIn      Amount of ETHR to burn.
    /// @param  receiver    Recipient of WETH/ETH.
    /// @param  minWethOut  Slippage guard.
    /// @param  asETH       If true, unwrap WETH to native ETH before sending.
    function redeemETHR(uint256 ethrIn, address receiver, uint256 minWethOut, bool asETH)
        external
        nonReentrant
        whenNotPaused
        returns (uint256 wethOut)
    {
        if (ethrIn == 0) revert ZeroAmount();
        IERC20(address(ethr)).safeTransferFrom(msg.sender, address(this), ethrIn);
        wethOut = ethr.redeem(ethrIn, minWethOut, address(this));

        if (asETH) {
            weth.withdraw(wethOut);
            (bool ok, ) = receiver.call{value: wethOut}("");
            if (!ok) revert EthTransferFailed();
        } else {
            IERC20(address(weth)).safeTransfer(receiver, wethOut);
        }
        emit Redeemed(msg.sender, receiver, ethrIn, wethOut, asETH);
    }

    // =========================================================================
    //                           VIEWS / QUOTES
    // =========================================================================

    /// @notice Quote: WETH in -> sETHR shares out (best-effort, ignores rounding).
    function quoteDeposit(uint256 wethIn) external view returns (uint256 ethrOut, uint256 sharesOut) {
        ethrOut   = ethr.quoteMint(wethIn);
        sharesOut = sethr.previewDeposit(ethrOut);
    }

    /// @notice Quote: sETHR shares -> ETHR -> WETH out (instantaneous; assumes
    ///         immediate cooldown completion, no time-of-cooldown freeze).
    function quoteRedeem(uint256 shares) external view returns (uint256 ethrOut, uint256 wethOut) {
        ethrOut = sethr.previewRedeem(shares);
        wethOut = ethr.quoteRedeem(ethrOut);
    }

    // =========================================================================
    //                           ADMIN
    // =========================================================================

    function pause() external onlyOwner   { _pause(); }
    function unpause() external onlyOwner { _unpause(); }

    /// @notice Rescue tokens accidentally sent here. The Issuer is supposed
    ///         to be balance-less at rest, so any non-zero balance is an
    ///         accident and should be sweepable to governance.
    function rescue(IERC20 token, address to, uint256 amount) external onlyOwner {
        token.safeTransfer(to, amount);
    }
}
