// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {IERC20}            from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20}         from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard}   from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

import {IETHX}              from "../interfaces/IETHX.sol";
import {IETHR}              from "../interfaces/IETHR.sol";
import {ISETHR}             from "../interfaces/ISETHR.sol";
import {ITreasury}          from "../interfaces/ITreasury.sol";
import {IYieldDistributor}  from "../interfaces/IYieldDistributor.sol";
import {IPegController}     from "../interfaces/IPegController.sol";
import {IBuffer}            from "../interfaces/IBuffer.sol";
import {IWETH}              from "../interfaces/external/IWETH.sol";
import {Errors}             from "../lib/Errors.sol";

/// @title  YieldDistributor
/// @notice Receives WETH (from Treasury.harvest or JuniorATM subsidy), mints
///         ETHR against it via the Treasury at par, and drops the ETHR into
///         sETHR as a linear vest. Also enforces the DYNAMIC DIVIDEND CAP:
///         pays at most the cap × ETHR.totalSupply() / yr per cycle.
///
/// @dev    "Mints ETHR at par" technically: we send WETH to the Treasury and
///         use the senior token's primary mint pathway. To avoid requiring the
///         distributor to be whitelisted on ETHR, we do the equivalent
///         book-keeping operation: push WETH → treasury, then call ETHR.mint
///         via the "system mint" privileged path (this contract is
///         whitelisted at deploy by the factory).
contract YieldDistributor is IYieldDistributor, ReentrancyGuard {
    using SafeERC20 for IERC20;

    uint256 internal constant WAD = 1e18;
    uint256 internal constant YEAR = 365 days;

    IETHX  public immutable ethx;
    IWETH  public immutable weth;

    uint256 public override totalDistributed;
    uint64  public override lastDropAt;

    /// @dev Tracks dividend paid in the current "year" rolling window.
    uint256 public paidThisYearWeth;
    uint64  public yearStart;

    modifier onlyGovernor() {
        if (msg.sender != ethx.governor()) revert Errors.NotAuthorized(msg.sender);
        _;
    }

    constructor(address ethx_, address weth_) {
        if (ethx_ == address(0) || weth_ == address(0)) revert Errors.ZeroAddress();
        ethx      = IETHX(ethx_);
        weth      = IWETH(weth_);
        yearStart = uint64(block.timestamp);
    }

    /// @notice Push WETH into the distributor. The distributor will:
    ///         1. Cap the amount it actually distributes by the dynamic
    ///            dividend cap (PegController.dynamicCapBps).
    ///         2. Mint ETHR at par against the capped WETH (using its own
    ///            whitelisted mint allowance on the senior token).
    ///         3. Hand ETHR to sETHR.dropYield() for linear vesting.
    ///         4. Spill any uncapped remainder into the Buffer.
    function push(uint256 wethAmount) external nonReentrant {
        if (wethAmount == 0) revert Errors.ZeroAmount();
        // Accept incoming WETH; tolerate the case where Treasury already
        // pre-funded us before calling push (avoid double transfer).
        uint256 bal = weth.balanceOf(address(this));
        if (bal < wethAmount) {
            uint256 missing = wethAmount - bal;
            IERC20(address(weth)).safeTransferFrom(msg.sender, address(this), missing);
        }

        // ---- Dynamic dividend cap enforcement ------------------------------
        IPegController peg = IPegController(ethx.pegController());
        uint16 capBps = peg.dynamicCapBps();
        if (capBps == 0) {
            // Pause: route everything to buffer.
            _spillToBuffer(wethAmount);
            return;
        }

        // Year rollover.
        if (block.timestamp >= yearStart + YEAR) {
            yearStart = uint64(block.timestamp);
            paidThisYearWeth = 0;
        }

        // Cap = capBps * ETHR.totalSupply() (in USD) per year → convert to WETH.
        ITreasury t   = ITreasury(ethx.treasury());
        uint256 ethrSupply = IERC20(ethx.ethr()).totalSupply();
        uint256 annualUsdCap = (ethrSupply * capBps) / 10_000; // USD with 1e18
        uint256 wPerUSD = t.wethPerUSD();
        uint256 annualWethCap = (annualUsdCap * wPerUSD) / WAD;

        uint256 remainingCap = annualWethCap > paidThisYearWeth ? annualWethCap - paidThisYearWeth : 0;
        uint256 toDistribute = wethAmount > remainingCap ? remainingCap : wethAmount;
        uint256 toBuffer     = wethAmount - toDistribute;

        if (toDistribute > 0) {
            paidThisYearWeth += toDistribute;
            _mintEthrAndDrop(toDistribute);
        }
        if (toBuffer > 0) {
            _spillToBuffer(toBuffer);
        }

        totalDistributed += toDistribute;
        lastDropAt        = uint64(block.timestamp);
    }

    function _mintEthrAndDrop(uint256 wethAmount) internal {
        // Push WETH → Treasury, then mint ETHR to ourselves.
        IETHR senior = IETHR(ethx.ethr());

        // Distributor is pre-whitelisted in ETHR by the factory.
        IERC20(address(weth)).forceApprove(address(senior), wethAmount);
        // ETHR.mint pulls WETH from us and forwards to Treasury.
        uint256 ethrOut = senior.mint(wethAmount, 0, address(this));

        // Forward ETHR to sETHR vault and start vesting.
        ISETHR vault = ISETHR(ethx.sETHR());
        IERC20(address(senior)).forceApprove(address(vault), ethrOut);
        vault.dropYield(ethrOut);

        emit YieldRouted(wethAmount, ethrOut);
    }

    function _spillToBuffer(uint256 wethAmount) internal {
        // Buffer is denominated in USD-stable (USDC/sDAI). For v1 we keep it
        // simple: send WETH directly to Buffer; Buffer's topUp accepts either
        // its reserveAsset directly OR raw WETH (Buffer wraps the conversion
        // through a swap adapter set by governor; if no swap adapter is
        // configured Buffer reverts here). MVP: route via Treasury as idle.
        ITreasury t = ITreasury(ethx.treasury());
        IERC20(address(weth)).safeTransfer(address(t), wethAmount);
        // No event emitted by Treasury for direct ERC20 transfer; that's fine —
        // accounting picks it up automatically via NAV.
    }
}
