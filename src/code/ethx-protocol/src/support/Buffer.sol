// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {IERC20}            from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Metadata}    from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {SafeERC20}         from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard}   from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

import {IETHX}              from "../interfaces/IETHX.sol";
import {IBuffer}            from "../interfaces/IBuffer.sol";
import {IPegController}     from "../interfaces/IPegController.sol";
import {Errors}             from "../lib/Errors.sol";

/// @title  Buffer
/// @notice USD-stable reserve (USDC or sDAI) sized to cover ≥N months of
///         senior dividend at the current `targetDividendBps`. Drainable
///         only by the YieldDistributor.
contract Buffer is IBuffer, ReentrancyGuard {
    using SafeERC20 for IERC20;

    IETHX  public immutable ethx;
    IERC20 public immutable reserve;

    uint16 public override targetMonths;
    uint8  public immutable reserveDecimals;

    modifier onlyGovernor() {
        if (msg.sender != ethx.governor()) revert Errors.NotAuthorized(msg.sender);
        _;
    }

    modifier onlyDistributor() {
        if (msg.sender != ethx.yieldDistributor()) revert Errors.NotAuthorized(msg.sender);
        _;
    }

    constructor(address ethx_, address reserve_, uint16 targetMonths_) {
        if (ethx_ == address(0) || reserve_ == address(0)) revert Errors.ZeroAddress();
        ethx = IETHX(ethx_);
        reserve = IERC20(reserve_);
        targetMonths = targetMonths_;
        reserveDecimals = IERC20Metadata(reserve_).decimals();
    }

    function reserveAsset() external view returns (address) { return address(reserve); }

    function balance() public view returns (uint256) {
        return reserve.balanceOf(address(this));
    }

    /// @notice Months × 100 of senior dividend currently covered by the
    ///         buffer at the *current* target dividend rate. Returns 0 if
    ///         dividend rate is 0 (cap-locked).
    function monthsOfCoverX100() public view returns (uint256) {
        IPegController peg = IPegController(ethx.pegController());
        uint16 div = peg.targetDividendBps();
        if (div == 0) return type(uint256).max; // ∞ cover when paying nothing

        // ETHR.totalSupply() in 1e18 = USD notional.
        uint256 ethrSupply = IERC20(ethx.ethr()).totalSupply();
        // Annual dividend in USD (1e18) = ethrSupply * div / 10_000
        uint256 annualUsd1e18 = (ethrSupply * div) / 10_000;
        if (annualUsd1e18 == 0) return type(uint256).max;

        // Monthly dividend in USD (1e18)
        uint256 monthlyUsd1e18 = annualUsd1e18 / 12;
        if (monthlyUsd1e18 == 0) return type(uint256).max;

        // Normalize buffer balance to 1e18 USD.
        uint256 bal = balance();
        uint256 bal1e18;
        if (reserveDecimals == 18) {
            bal1e18 = bal;
        } else if (reserveDecimals < 18) {
            bal1e18 = bal * (10 ** (18 - reserveDecimals));
        } else {
            bal1e18 = bal / (10 ** (reserveDecimals - 18));
        }

        // months = bal / monthly; × 100 for two decimals of resolution.
        return (bal1e18 * 100) / monthlyUsd1e18;
    }

    function drain(uint256 amount, address to) external nonReentrant onlyDistributor {
        if (to == address(0)) revert Errors.ZeroAddress();
        if (amount == 0) revert Errors.ZeroAmount();
        reserve.safeTransfer(to, amount);
        emit Drained(to, amount);
    }

    function topUp(uint256 amount) external nonReentrant {
        if (amount == 0) revert Errors.ZeroAmount();
        reserve.safeTransferFrom(msg.sender, address(this), amount);
        emit ToppedUp(msg.sender, amount);
    }

    function setTargetMonths(uint16 m) external onlyGovernor {
        emit TargetMonthsUpdated(targetMonths, m);
        targetMonths = m;
    }
}
