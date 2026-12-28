// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

/// @title  IYieldAdapter
/// @notice Pluggable wrapper around an external yield venue (Aave, Morpho, LST...).
///         Only the Treasury talks to adapters. Each adapter is denominated in WETH.
interface IYieldAdapter {
    /// @notice Underlying asset (WETH).
    function asset() external view returns (address);

    /// @notice WETH-denominated value held by this adapter at the venue.
    ///         Used by Treasury's NAV computation.
    function totalAssets() external view returns (uint256);

    /// @notice Supply `amount` of `asset` (already transferred to this adapter).
    function deposit(uint256 amount) external;

    /// @notice Withdraw up to `amount` of `asset` back to the Treasury.
    /// @return withdrawn Actual amount withdrawn (may be capped by venue liquidity).
    function withdraw(uint256 amount, address to) external returns (uint256 withdrawn);

    /// @notice Max WETH that can be withdrawn right now (best-effort).
    function maxWithdraw() external view returns (uint256);

    /// @notice Human-readable identifier ("aave-v3", "morpho-blue:USDC", "lido-stETH"...).
    function name() external view returns (string memory);
}
