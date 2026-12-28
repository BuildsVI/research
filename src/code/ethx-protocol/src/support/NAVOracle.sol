// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {IERC20}            from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {IETHX}             from "../interfaces/IETHX.sol";
import {ITreasury}         from "../interfaces/ITreasury.sol";
import {INAVOracle}        from "../interfaces/INAVOracle.sol";
import {IPriceProvider}    from "../interfaces/IPriceProvider.sol";
import {IAggregatorV3}     from "../interfaces/external/IAggregatorV3.sol";
import {Errors}            from "../lib/Errors.sol";

/// @title  NAVOracle
/// @notice Single source of truth for prices and NAV reads used by the
///         protocol. Chainlink ETH/USD provides the dollar-rail. ETHX and
///         ETHR market prices come from pluggable IPriceProvider instances
///         (a Uniswap v3 TWAP provider in production; a stub set by governor
///         pre-bootstrap).
contract NAVOracle is INAVOracle {
    uint256 internal constant WAD = 1e18;

    IETHX           public immutable ethx;
    IAggregatorV3   public ethUsdFeed;
    uint256         public ethUsdHeartbeat = 1 hours;

    IPriceProvider  public ethxProvider;
    IPriceProvider  public ethrProvider;

    /// @notice Acceptable deviation of redemption value from par, bps. If
    ///         redemption value drops below par - bandBps, assertHealthy()
    ///         reverts to trip downstream circuit breakers.
    uint16 public rvLowerBandBps = 500; // 5% below par triggers breaker by default

    modifier onlyGovernor() {
        if (msg.sender != ethx.governor()) revert Errors.NotAuthorized(msg.sender);
        _;
    }

    constructor(address ethx_, address ethUsdFeed_) {
        if (ethx_ == address(0) || ethUsdFeed_ == address(0)) revert Errors.ZeroAddress();
        ethx       = IETHX(ethx_);
        ethUsdFeed = IAggregatorV3(ethUsdFeed_);
    }

    // ---- Reads ------------------------------------------------------------

    function ethUsd() public view returns (uint256) {
        (, int256 ans,, uint256 updatedAt,) = ethUsdFeed.latestRoundData();
        if (ans <= 0) revert Errors.PriceOutOfBand(ans);
        if (block.timestamp - updatedAt > ethUsdHeartbeat) revert Errors.StaleOracle(updatedAt, ethUsdHeartbeat);
        uint8 d = ethUsdFeed.decimals();
        // Normalize to 1e18.
        if (d == 18) return uint256(ans);
        if (d <  18) return uint256(ans) * (10 ** (18 - d));
        return uint256(ans) / (10 ** (d - 18));
    }

    /// @notice USD price of one ETHX, 1e18. Falls back to NAV when no
    ///         secondary-market price provider is configured.
    function ethxUsd() public view returns (uint256) {
        if (address(ethxProvider) == address(0)) return ethxNAV();
        return ethxProvider.priceUsd(address(ethx));
    }

    function ethrUsd() public view returns (uint256) {
        if (address(ethrProvider) == address(0)) {
            // Pre-bootstrap fallback: secondary price unknown → assume par.
            return WAD;
        }
        return ethrProvider.priceUsd(ethx.ethr());
    }

    /// @notice Per-ETHX NAV in USD (1e18). NAV = juniorNAV (WETH) * ethUsd / WAD / ethxSupply.
    function ethxNAV() public view returns (uint256) {
        ITreasury t = ITreasury(ethx.treasury());
        uint256 juniorWeth = t.juniorNAV();
        uint256 ethxSupply = IERC20(address(ethx)).totalSupply();
        if (ethxSupply == 0) return 0;
        return (juniorWeth * ethUsd()) / ethxSupply;
    }

    function ethxPremiumBps() external view returns (int256) {
        uint256 nav = ethxNAV();
        if (nav == 0) return 0;
        uint256 px  = ethxUsd();
        // signed bps = (px - nav) * 10_000 / nav
        if (px >= nav) {
            return int256(((px - nav) * 10_000) / nav);
        } else {
            return -int256(((nav - px) * 10_000) / nav);
        }
    }

    function ethrPegDeviationBps() external view returns (int256) {
        uint256 px = ethrUsd();
        if (px >= WAD) {
            return int256(((px - WAD) * 10_000) / WAD);
        } else {
            return -int256(((WAD - px) * 10_000) / WAD);
        }
    }

    function assertHealthy() external view {
        // Chainlink freshness (re-evaluated via ethUsd()).
        ethUsd();

        // Redemption-value lower-band guard.
        uint256 rv = ITreasury(ethx.treasury()).redemptionValue();
        uint256 floor = WAD - (WAD * rvLowerBandBps) / 10_000;
        if (rv < floor) revert Errors.CircuitBreakerTripped("RV_BELOW_BAND");
    }

    // ---- Admin ------------------------------------------------------------

    function setEthxProvider(address p) external onlyGovernor {
        ethxProvider = IPriceProvider(p);
        emit TwapPoolUpdated(address(ethx), p);
    }

    function setEthrProvider(address p) external onlyGovernor {
        ethrProvider = IPriceProvider(p);
        emit TwapPoolUpdated(ethx.ethr(), p);
    }

    function setEthUsdHeartbeat(uint256 newHb) external onlyGovernor {
        emit HeartbeatUpdated(ethUsdHeartbeat, newHb);
        ethUsdHeartbeat = newHb;
    }

    function setRvLowerBandBps(uint16 bps) external onlyGovernor {
        if (bps > 2_000) revert Errors.InvalidConfig(); // hard ceiling 20%
        rvLowerBandBps = bps;
    }
}
