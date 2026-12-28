// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

interface IYieldDistributor {
    /// @notice Push WETH yield into the distributor. Converts to ETHR at
    ///         `Treasury.redemptionValue()` and forwards to sETHR.dropYield().
    function push(uint256 wethAmount) external;

    /// @notice Performance metrics.
    function totalDistributed() external view returns (uint256);
    function lastDropAt() external view returns (uint64);

    event YieldRouted(uint256 wethIn, uint256 ethrOut);
}
