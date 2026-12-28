// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

interface ITreasury {
    // ---- Accounting --------------------------------------------------------

    /// @notice Total WETH-equivalent value held across all adapters + idle balance.
    function totalCollateralValue() external view returns (uint256);

    /// @notice Total liabilities owed to the senior tranche, denominated in WETH.
    ///         Computed by Treasury as `ETHR.totalSupply() * redemptionValue / ETHperUSD`.
    function totalSeniorLiabilities() external view returns (uint256);

    /// @notice Net asset value attributable to the junior (= ETHX) tranche, in WETH.
    ///         May go negative; clamped to 0 here for display purposes — callers that
    ///         need the signed value must compute it themselves.
    function juniorNAV() external view returns (uint256);

    /// @notice Per-ETHR redemption value, expressed in USD with 1e18 precision.
    ///         Always ≤ par when liabilities exceed capacity (par-targeting, not
    ///         par-guarantee). Used by ETHR.redeem() and consumed by sETHR / oracle.
    function redemptionValue() external view returns (uint256);

    /// @notice Convenience: WETH per 1 USD using the Chainlink ETH/USD feed.
    function wethPerUSD() external view returns (uint256);

    // ---- Treasury management (restricted to governor / strategist) ---------

    function addAdapter(address adapter, uint256 weightBps) external;
    function removeAdapter(address adapter) external;
    function rebalance(address adapter, uint256 targetAssets) external;

    /// @notice Pull WETH from the Treasury. Callable by the ETHR redeemer
    ///         (mint/redeem path) and by the YieldDistributor (yield sweep).
    function pull(address to, uint256 amount) external;

    /// @notice Push WETH/ETH into Treasury (callable by anyone; only ETH is wrapped).
    function pushETH() external payable;
    function pushWETH(uint256 amount) external;

    /// @notice Harvest accrued yield (idle WETH above the high-water mark) and
    ///         stream it to the YieldDistributor. Returns harvested amount in WETH.
    function harvest() external returns (uint256);

    // ---- Events ------------------------------------------------------------
    event AdapterAdded(address indexed adapter, uint256 weightBps);
    event AdapterRemoved(address indexed adapter);
    event Rebalanced(address indexed adapter, uint256 targetAssets, uint256 movedAssets);
    event Harvested(uint256 gross, uint256 perfFee, uint256 toDistributor);
    event Pulled(address indexed to, uint256 amount);
    event Pushed(address indexed from, uint256 amount);
    event PerformanceFeeUpdated(uint256 oldBps, uint256 newBps);
}
