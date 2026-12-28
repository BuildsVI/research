// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {IERC20}        from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20}     from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {IYieldAdapter} from "../../interfaces/IYieldAdapter.sol";
import {IAaveV3Pool}   from "../../interfaces/external/IAaveV3Pool.sol";
import {IETHX}         from "../../interfaces/IETHX.sol";
import {Errors}        from "../../lib/Errors.sol";

/// @title  AaveV3Adapter
/// @notice Supplies WETH to Aave v3 on behalf of the Treasury. aWETH is held
///         by the adapter; only the Treasury can deposit/withdraw via this
///         adapter.
contract AaveV3Adapter is IYieldAdapter {
    using SafeERC20 for IERC20;

    IETHX        public immutable ethx;
    IERC20       public immutable weth;
    IAaveV3Pool  public immutable pool;
    IERC20       public immutable aWETH; // aToken (interest-bearing 1:1 receipt)

    string private _name;

    modifier onlyTreasury() {
        if (msg.sender != ethx.treasury()) revert Errors.NotAuthorized(msg.sender);
        _;
    }

    constructor(address ethx_, address pool_, address weth_, string memory name_) {
        if (ethx_ == address(0) || pool_ == address(0) || weth_ == address(0)) revert Errors.ZeroAddress();
        ethx = IETHX(ethx_);
        weth = IERC20(weth_);
        pool = IAaveV3Pool(pool_);
        IAaveV3Pool.ReserveDataLegacy memory rd = IAaveV3Pool(pool_).getReserveData(weth_);
        if (rd.aTokenAddress == address(0)) revert Errors.InvalidConfig();
        aWETH = IERC20(rd.aTokenAddress);
        _name = name_;

        // Pre-approve Aave to pull WETH on every deposit.
        IERC20(weth_).forceApprove(pool_, type(uint256).max);
    }

    function asset() external view returns (address) { return address(weth); }
    function name()  external view returns (string memory) { return _name; }

    /// @notice aToken balance == WETH-denominated assets (Aave v3 invariant).
    function totalAssets() public view returns (uint256) {
        return aWETH.balanceOf(address(this));
    }

    /// @inheritdoc IYieldAdapter
    function deposit(uint256 amount) external onlyTreasury {
        if (amount == 0) revert Errors.ZeroAmount();
        pool.supply(address(weth), amount, address(this), 0);
    }

    /// @inheritdoc IYieldAdapter
    function withdraw(uint256 amount, address to) external onlyTreasury returns (uint256 withdrawn) {
        if (amount == 0) revert Errors.ZeroAmount();
        withdrawn = pool.withdraw(address(weth), amount, to);
    }

    function maxWithdraw() external view returns (uint256) {
        // Aave honours withdrawals up to the underlying available in the reserve;
        // returning aToken balance is a conservative upper bound for callers.
        return totalAssets();
    }
}
