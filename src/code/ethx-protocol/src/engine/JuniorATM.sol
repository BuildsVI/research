// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {IERC20}            from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20}         from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard}   from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

import {IETHX}              from "../interfaces/IETHX.sol";
import {IJuniorATM}         from "../interfaces/IJuniorATM.sol";
import {INAVOracle}         from "../interfaces/INAVOracle.sol";
import {ITreasury}          from "../interfaces/ITreasury.sol";
import {IYieldDistributor}  from "../interfaces/IYieldDistributor.sol";
import {ISwapRouter}        from "../interfaces/ISwapRouter.sol";
import {IWETH}              from "../interfaces/external/IWETH.sol";
import {Errors}             from "../lib/Errors.sol";

/// @title  JuniorATM (mNAV Engine)
/// @notice Mints fresh ETHX and sells it for WETH whenever ETHX trades at a
///         meaningful premium to its NAV. Proceeds are split:
///           subsidyShare → YieldDistributor (subvenciona el dividendo del
///                          senior).
///           rest         → Treasury (accretive, lifts NAV-per-ETHX).
///
/// @dev    Anti-abuse guardrails:
///         - Premium threshold (default 500 bps).
///         - Per-epoch ETHX issuance cap (anti-supply-shock).
///         - Slippage guard (router enforces minOut; we double-check).
///         - Permissionless trigger but rate-limited per epoch.
///         - All proceeds in WETH only (no exotic tokens).
contract JuniorATM is IJuniorATM, ReentrancyGuard {
    using SafeERC20 for IERC20;

    IETHX public immutable ethx;
    IWETH public immutable weth;

    uint16 public override premiumThresholdBps = 500; // 5% above NAV
    uint16 public override subsidyShareBps     = 5_000; // 50% to senior, 50% to treasury
    uint256 public override epochIssueCap;             // absolute ETHX per epoch
    uint64  public epochLength;                        // seconds

    address public override swapRouter;

    // Per-epoch tracking
    mapping(uint64 => uint256) public mintedInEpoch;

    modifier onlyGovernor() {
        if (msg.sender != ethx.governor()) revert Errors.NotAuthorized(msg.sender);
        _;
    }

    constructor(
        address ethx_,
        address weth_,
        address router_,
        uint64  epochLength_,
        uint256 epochIssueCap_
    ) {
        if (ethx_ == address(0) || weth_ == address(0) || router_ == address(0)) revert Errors.ZeroAddress();
        if (epochLength_ == 0) revert Errors.InvalidConfig();
        ethx           = IETHX(ethx_);
        weth           = IWETH(weth_);
        swapRouter     = router_;
        epochLength    = epochLength_;
        epochIssueCap  = epochIssueCap_;
    }

    /// @inheritdoc IJuniorATM
    function execute(uint256 ethxOutMax, uint256 minWethOut) external nonReentrant returns (uint256 wethProceeds) {
        if (ethxOutMax == 0) revert Errors.ZeroAmount();

        INAVOracle oracle = INAVOracle(ethx.navOracle());
        oracle.assertHealthy();

        // Premium check
        int256 premium = oracle.ethxPremiumBps();
        if (premium < int256(uint256(premiumThresholdBps))) {
            revert Errors.PremiumTooLow(premium);
        }

        // Epoch cap check
        uint64 epoch = uint64(block.timestamp) / epochLength;
        uint256 used = mintedInEpoch[epoch];
        if (used >= epochIssueCap) revert Errors.RateLimitHit();
        uint256 remaining = epochIssueCap - used;
        uint256 toMint = ethxOutMax > remaining ? remaining : ethxOutMax;

        // Mint to self.
        ethx.mintFromATM(address(this), toMint);
        mintedInEpoch[epoch] = used + toMint;

        // Approve router and swap.
        IERC20(address(ethx)).forceApprove(swapRouter, toMint);
        wethProceeds = ISwapRouter(swapRouter).swap(
            address(ethx),
            address(weth),
            toMint,
            minWethOut,
            address(this)
        );
        if (wethProceeds < minWethOut) revert Errors.SlippageExceeded(minWethOut, wethProceeds);

        // Split proceeds.
        uint256 toSubsidy = (wethProceeds * subsidyShareBps) / 10_000;
        uint256 toTreasury = wethProceeds - toSubsidy;

        ITreasury treasury = ITreasury(ethx.treasury());
        IERC20(address(weth)).safeTransfer(address(treasury), toTreasury);

        if (toSubsidy > 0) {
            address dist = ethx.yieldDistributor();
            IERC20(address(weth)).safeTransfer(dist, toSubsidy);
            IYieldDistributor(dist).push(toSubsidy);
        }

        emit ATMExecuted(epoch, toMint, wethProceeds, toTreasury, toSubsidy);
    }

    // ---- Admin -------------------------------------------------------------
    function setPremiumThresholdBps(uint16 bps) external onlyGovernor {
        if (bps > 10_000) revert Errors.InvalidConfig();
        emit ParamUpdated("PREMIUM_THRESHOLD", premiumThresholdBps, bps);
        premiumThresholdBps = bps;
    }

    function setSubsidyShareBps(uint16 bps) external onlyGovernor {
        if (bps > 10_000) revert Errors.InvalidConfig();
        emit ParamUpdated("SUBSIDY_SHARE", subsidyShareBps, bps);
        subsidyShareBps = bps;
    }

    function setEpochIssueCap(uint256 cap) external onlyGovernor {
        emit ParamUpdated("EPOCH_ISSUE_CAP", epochIssueCap, cap);
        epochIssueCap = cap;
    }

    function setSwapRouter(address r) external onlyGovernor {
        if (r == address(0)) revert Errors.ZeroAddress();
        emit ParamUpdated("SWAP_ROUTER", uint256(uint160(swapRouter)), uint256(uint160(r)));
        swapRouter = r;
    }
}
