// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {IERC20}            from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {IETHX}             from "../interfaces/IETHX.sol";
import {ITreasury}         from "../interfaces/ITreasury.sol";
import {INAVOracle}        from "../interfaces/INAVOracle.sol";
import {IPegController}    from "../interfaces/IPegController.sol";
import {IBuffer}           from "../interfaces/IBuffer.sol";
import {Errors}            from "../lib/Errors.sol";

/// @title  PegController
/// @notice Implements the THREE LEVER peg defense for ETHR:
///         (1) `targetDividendBps`: rate paid to sETHR holders, capped by the
///             `dynamicCapBps` derived from on-chain base yield + buffer carry.
///             Raised when ETHR trades below par, lowered when it trades above.
///         (2) `atPar` flag: when ETHR < par, opens a privileged at-par mint
///             window for whitelisted arbs so they can mint cheap ETHR and
///             buy the discount, closing the gap. When ETHR > par, opens an
///             at-par redeem window to absorb supply.
///         (3) `redemptionPremiumBps`: small redemption premium that arbs
///             collect when defending peg from the under-par side.
///
/// @dev    `poke()` is permissionless and rate-limited to one call per
///         `epochLength`. Anyone (a bot, an arb, a guardian) can poke it.
contract PegController is IPegController {
    uint16 public constant MAX_DIVIDEND_BPS = 2_000; // 20% APR ceiling, ever
    uint16 public override targetDividendBps;
    uint16 public override dynamicCapBps;
    uint64 public override lastPokeEpoch;
    uint64 public override epochLength;

    // Three-lever state surfaced to other modules / off-chain UI.
    bool public atParMintOpen;     // arbs can mint at par (no premium) — for ETHR < par
    bool public atParRedeemOpen;   // arbs can redeem at par — for ETHR > par
    uint16 public redemptionPremiumBps; // extra basis points over RV when defending

    IETHX public immutable ethx;

    // Tuning constants for the controller. These are bps adjustments per epoch.
    uint16 public stepBps = 50;        // 0.5% per epoch dividend nudge
    int16  public lowerHysteresisBps = -10; // ETHR <= 99.9% of par → raise
    int16  public upperHysteresisBps =  10; // ETHR >= 100.1% of par → lower
    int16  public deepDeviationBps   = -50; // < 99.5% of par → arm atParMint

    modifier onlyGovernor() {
        if (msg.sender != ethx.governor()) revert Errors.NotAuthorized(msg.sender);
        _;
    }

    constructor(address ethx_, uint64 epochLength_, uint16 initialTargetBps) {
        if (ethx_ == address(0)) revert Errors.ZeroAddress();
        if (epochLength_ == 0)   revert Errors.InvalidConfig();
        if (initialTargetBps > MAX_DIVIDEND_BPS) revert Errors.InvalidConfig();
        ethx = IETHX(ethx_);
        epochLength = epochLength_;
        targetDividendBps = initialTargetBps;
        dynamicCapBps     = initialTargetBps; // until first poke
    }

    function poke() external {
        uint64 epochNow = uint64(block.timestamp) / epochLength;
        if (epochNow == lastPokeEpoch) revert Errors.RateLimitHit();
        lastPokeEpoch = epochNow;

        INAVOracle oracle = INAVOracle(ethx.navOracle());
        oracle.assertHealthy(); // breakers can trip here

        int256 dev = oracle.ethrPegDeviationBps();

        // ---- Recompute dynamic cap ----------------------------------------
        uint16 cap = _computeDynamicCap();
        dynamicCapBps = cap;

        // ---- Lever 1: dividend rate ---------------------------------------
        uint16 newTarget = targetDividendBps;
        if (dev <= lowerHysteresisBps) {
            // ETHR < par → raise dividend (subject to cap)
            uint256 up = uint256(newTarget) + stepBps;
            newTarget = up > cap ? cap : uint16(up);
        } else if (dev >= upperHysteresisBps) {
            // ETHR > par → lower dividend
            newTarget = newTarget > stepBps ? newTarget - stepBps : 0;
        }
        // Hard ceiling = MAX, hard floor = 0, and never above cap.
        if (newTarget > MAX_DIVIDEND_BPS) newTarget = MAX_DIVIDEND_BPS;
        if (newTarget > cap) newTarget = cap;
        targetDividendBps = newTarget;

        // ---- Lever 2: atPar mint / redeem windows -------------------------
        // `deepDeviationBps` is a NEGATIVE number (e.g. -50). Symmetric upper
        // bound for "atParRedeem" is its absolute value.
        int256 deepAbs = int256(deepDeviationBps) < 0 ? -int256(deepDeviationBps) : int256(deepDeviationBps);
        bool newAtParMint   = (dev <= int256(deepDeviationBps));
        bool newAtParRedeem = (dev >= deepAbs);
        if (newAtParMint != atParMintOpen) {
            atParMintOpen = newAtParMint;
            emit LeverArmed("AT_PAR_MINT", newAtParMint);
        }
        if (newAtParRedeem != atParRedeemOpen) {
            atParRedeemOpen = newAtParRedeem;
            emit LeverArmed("AT_PAR_REDEEM", newAtParRedeem);
        }

        // ---- Lever 3: redemption premium ----------------------------------
        if (dev <= deepDeviationBps) {
            // Small bonus to arbs that redeem cheap secondary ETHR for par WETH.
            redemptionPremiumBps = 25; // 0.25%
        } else {
            redemptionPremiumBps = 0;
        }

        emit Poked(epochNow, dev, newTarget, cap);
    }

    /// @dev Dynamic cap formula: how much dividend can be paid sustainably
    ///      assuming the JuniorATM premium → 0 (worst case).
    ///        baseYieldBps    = annualized treasury base yield (we use a
    ///                          governor-set "expectedBaseYieldBps").
    ///        bufferCoverBps  = annualized cover from buffer drawdown.
    ///        cap             = baseYieldBps + bufferCoverBps, clamped by MAX.
    uint16 public expectedBaseYieldBps = 350; // 3.5% default (Aave + LST mix)

    function setExpectedBaseYieldBps(uint16 bps) external onlyGovernor {
        if (bps > 1_500) revert Errors.InvalidConfig();
        expectedBaseYieldBps = bps;
    }

    function setStepBps(uint16 bps) external onlyGovernor {
        if (bps > 200) revert Errors.InvalidConfig();
        stepBps = bps;
    }

    function setHysteresis(int16 lower, int16 upper, int16 deep) external onlyGovernor {
        if (lower > 0 || upper < 0 || deep > lower) revert Errors.InvalidConfig();
        lowerHysteresisBps = lower;
        upperHysteresisBps = upper;
        deepDeviationBps   = deep;
    }

    function _computeDynamicCap() internal view returns (uint16) {
        // Buffer carry: monthsOfCoverX100 / 12 / 100 -> annual fraction; in bps
        // approximate as floor at 0; we keep it small to be conservative.
        IBuffer buf = IBuffer(ethx.buffer());
        uint256 monthsX100 = buf.monthsOfCoverX100();
        uint16 bufferCoverBps;
        if (monthsX100 >= 1200) {            // ≥12 months of cover
            bufferCoverBps = 100;            // +1% headroom
        } else if (monthsX100 >= 600) {      // ≥6 months
            bufferCoverBps = 50;             // +0.5% headroom
        } else {
            bufferCoverBps = 0;
        }
        uint256 raw = uint256(expectedBaseYieldBps) + bufferCoverBps;
        if (raw > MAX_DIVIDEND_BPS) raw = MAX_DIVIDEND_BPS;
        return uint16(raw);
    }
}
