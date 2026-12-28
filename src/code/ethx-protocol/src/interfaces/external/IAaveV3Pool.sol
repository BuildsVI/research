// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @notice Minimal interface for Aave v3's Pool contract — supply / withdraw only.
interface IAaveV3Pool {
    function supply(address asset, uint256 amount, address onBehalfOf, uint16 referralCode) external;
    function withdraw(address asset, uint256 amount, address to) external returns (uint256);

    struct ReserveDataLegacy {
        // bitmap of the configuration of the reserve
        uint256 configuration;
        // liquidity index in ray (1e27)
        uint128 liquidityIndex;
        // current supply rate
        uint128 currentLiquidityRate;
        // variable borrow index
        uint128 variableBorrowIndex;
        // current variable borrow rate
        uint128 currentVariableBorrowRate;
        // current stable borrow rate (deprecated)
        uint128 currentStableBorrowRate;
        // last update timestamp
        uint40 lastUpdateTimestamp;
        // id of the reserve
        uint16 id;
        // aToken address
        address aTokenAddress;
        // stable debt token (deprecated)
        address stableDebtTokenAddress;
        // variable debt token
        address variableDebtTokenAddress;
        // interest rate strategy
        address interestRateStrategyAddress;
        // current treasury balance, scaled
        uint128 accruedToTreasury;
        // outstanding unbacked aTokens minted through bridges
        uint128 unbacked;
        // outstanding debt borrowed against this asset in isolation mode
        uint128 isolationModeTotalDebt;
    }

    function getReserveData(address asset) external view returns (ReserveDataLegacy memory);
}
