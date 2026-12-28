// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

interface INAVOracle {
    /// @notice ETH price in USD, 1e18 precision.
    function ethUsd() external view returns (uint256);

    /// @notice TWAP-derived USD price of one ETHX, 1e18 precision.
    function ethxUsd() external view returns (uint256);

    /// @notice TWAP-derived USD price of one ETHR, 1e18 precision.
    function ethrUsd() external view returns (uint256);

    /// @notice Per-ETHX NAV in USD, 1e18 precision.
    function ethxNAV() external view returns (uint256);

    /// @notice (ethxUsd - ethxNAV) / ethxNAV in basis points, signed.
    ///         Positive => premium; negative => discount.
    function ethxPremiumBps() external view returns (int256);

    /// @notice (ethrUsd - 1$) / 1$ in basis points, signed.
    function ethrPegDeviationBps() external view returns (int256);

    /// @notice Reverts if any feed is stale or out of band. Used as a pre-check
    ///         by JuniorATM, PegController, and ETHR redeem.
    function assertHealthy() external view;

    event TwapPoolUpdated(address indexed token, address indexed pool);
    event HeartbeatUpdated(uint256 oldHeartbeat, uint256 newHeartbeat);
}
