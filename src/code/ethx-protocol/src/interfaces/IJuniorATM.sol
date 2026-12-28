// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

interface IJuniorATM {
    /// @notice Run the mNAV engine: if ETHX premium ≥ threshold and rate-limit
    ///         allows, mint ETHX and sell into the AMM, splitting proceeds
    ///         between Treasury (accretive) and YieldDistributor (subsidy).
    ///         Permissionless to trigger; bounded by per-epoch cap.
    function execute(uint256 ethxOutMax, uint256 minWethOut) external returns (uint256 wethProceeds);

    /// @notice Premium threshold in basis points above NAV before the ATM arms.
    function premiumThresholdBps() external view returns (uint16);

    /// @notice Per-epoch ETHX issuance cap (anti-supply-shock).
    function epochIssueCap() external view returns (uint256);

    /// @notice Fraction of proceeds routed to YieldDistributor (rest to Treasury), bps.
    function subsidyShareBps() external view returns (uint16);

    /// @notice Where to send the sell order.
    function swapRouter() external view returns (address);

    event ATMExecuted(uint64 indexed epoch, uint256 ethxMinted, uint256 wethProceeds, uint256 toTreasury, uint256 toDistributor);
    event ParamUpdated(bytes32 indexed key, uint256 oldVal, uint256 newVal);
}
