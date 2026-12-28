// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {IERC20}            from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20}         from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard}   from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

import {IETHX}             from "../interfaces/IETHX.sol";
import {ITreasury}         from "../interfaces/ITreasury.sol";
import {IYieldAdapter}     from "../interfaces/IYieldAdapter.sol";
import {INAVOracle}        from "../interfaces/INAVOracle.sol";
import {IETHR}             from "../interfaces/IETHR.sol";
import {IWETH}             from "../interfaces/external/IWETH.sol";
import {Errors}            from "../lib/Errors.sol";

/// @title  Treasury
/// @notice WETH-denominated treasury of the protocol. Holds idle WETH and
///         distributes it to yield adapters (Aave v3 in v1; pluggable). Owns
///         all NAV / redemption-value accounting.
///
/// @dev    Redemption value flows as:
///           totalAssetsWETH = idleWETH + Σ adapters.totalAssets()
///           seniorLiabUSD   = ETHR.totalSupply() * 1 USD = totalSupply()  (1e18)
///           seniorLiabWETH  = seniorLiabUSD / ethUsd  (oracle)
///           juniorNAVwETH   = max(0, totalAssetsWETH - seniorLiabWETH)
///         Per-ETHR redemption (USD, 1e18):
///           if totalAssetsWETH * ethUsd >= seniorLiabUSD     -> 1e18 (par)
///           else                                            -> totalAssetsWETH * ethUsd / ETHR.totalSupply()
///         i.e. par-targeting, not par-guarantee. When the treasury is
///         underwater the senior takes the loss pro-rata, exactly as in the
///         Apyx model.
contract Treasury is ITreasury, ReentrancyGuard {
    using SafeERC20 for IERC20;

    // ---- Immutables --------------------------------------------------------
    IETHX  public immutable ethx;
    IWETH  public immutable weth;
    uint256 public immutable WAD = 1e18;

    // ---- Adapters ----------------------------------------------------------
    address[] public adapters;
    mapping(address => uint256) public weightBps; // target weight (informational)
    mapping(address => bool)    public isAdapter;

    // ---- Parameters --------------------------------------------------------
    uint16 public performanceFeeBps = 1_000; // 10% of yield goes to ETHX (junior cashflow)
    uint16 public constant MAX_PERF_FEE_BPS = 3_000;

    /// @notice High-water mark for harvestable yield, in WETH. Set on every
    ///         successful harvest. Yield = totalAssets() - HWM - liabilitiesWETH.
    uint256 public hwm;

    /// @notice Address that collects the performance fee (typically ETHX hub
    ///         multisig / treasury of treasury).
    address public perfFeeReceiver;

    // ---- Modifiers ---------------------------------------------------------
    modifier onlyGovernor() {
        if (msg.sender != ethx.governor()) revert Errors.NotAuthorized(msg.sender);
        _;
    }

    modifier onlyModule(bytes32 id) {
        if (msg.sender != ethx.module(id)) revert Errors.NotAuthorized(msg.sender);
        _;
    }

    modifier onlySeniorOrDistributor() {
        if (msg.sender != ethx.ethr() && msg.sender != ethx.yieldDistributor() && msg.sender != ethx.juniorATM()) {
            revert Errors.NotAuthorized(msg.sender);
        }
        _;
    }

    constructor(address ethx_, address weth_, address perfFeeReceiver_) {
        if (ethx_ == address(0) || weth_ == address(0) || perfFeeReceiver_ == address(0)) revert Errors.ZeroAddress();
        ethx = IETHX(ethx_);
        weth = IWETH(weth_);
        perfFeeReceiver = perfFeeReceiver_;
    }

    receive() external payable {
        weth.deposit{value: msg.value}();
        emit Pushed(msg.sender, msg.value);
    }

    // ---- NAV accounting ----------------------------------------------------

    /// @inheritdoc ITreasury
    function totalCollateralValue() public view returns (uint256 total) {
        total = weth.balanceOf(address(this));
        uint256 n = adapters.length;
        for (uint256 i; i < n; ++i) {
            total += IYieldAdapter(adapters[i]).totalAssets();
        }
    }

    /// @inheritdoc ITreasury
    function wethPerUSD() public view returns (uint256) {
        // ethUsd is USD per 1 ETH (1e18). WETH per 1 USD = WAD * WAD / ethUsd.
        uint256 ethUsd = INAVOracle(ethx.navOracle()).ethUsd();
        if (ethUsd == 0) revert Errors.InvalidConfig();
        return (WAD * WAD) / ethUsd;
    }

    /// @inheritdoc ITreasury
    function totalSeniorLiabilities() public view returns (uint256) {
        uint256 ethrSupply = IETHR(ethx.ethr()).totalSupply();
        // Each ETHR claims 1 USD of treasury value at par.
        // seniorLiabWETH = ethrSupply * 1USD * WETHperUSD / 1e18
        return (ethrSupply * wethPerUSD()) / WAD;
    }

    /// @inheritdoc ITreasury
    function juniorNAV() external view returns (uint256) {
        uint256 tcv = totalCollateralValue();
        uint256 liab = totalSeniorLiabilities();
        return tcv > liab ? tcv - liab : 0;
    }

    /// @inheritdoc ITreasury
    function redemptionValue() public view returns (uint256) {
        uint256 ethrSupply = IETHR(ethx.ethr()).totalSupply();
        if (ethrSupply == 0) return WAD; // par by definition before bootstrap

        uint256 ethUsd = INAVOracle(ethx.navOracle()).ethUsd();
        uint256 tcvUSD = (totalCollateralValue() * ethUsd) / WAD; // USD with 1e18
        uint256 parUSD = ethrSupply; // 1 USD per ETHR (1e18 each)

        if (tcvUSD >= parUSD) return WAD;            // healthy → par
        return (tcvUSD * WAD) / ethrSupply;          // pro-rata pay-down
    }

    // ---- Liquidity pulls (privileged) --------------------------------------

    /// @inheritdoc ITreasury
    function pull(address to, uint256 amount) external nonReentrant onlySeniorOrDistributor {
        if (amount == 0) revert Errors.ZeroAmount();
        _ensureIdle(amount);
        weth.transfer(to, amount);
        emit Pulled(to, amount);
    }

    function pushETH() external payable {
        if (msg.value == 0) revert Errors.ZeroAmount();
        weth.deposit{value: msg.value}();
        emit Pushed(msg.sender, msg.value);
    }

    function pushWETH(uint256 amount) external {
        if (amount == 0) revert Errors.ZeroAmount();
        IERC20(address(weth)).safeTransferFrom(msg.sender, address(this), amount);
        emit Pushed(msg.sender, amount);
    }

    // ---- Adapters ----------------------------------------------------------

    function addAdapter(address adapter, uint256 _weightBps) external onlyGovernor {
        if (adapter == address(0)) revert Errors.ZeroAddress();
        if (isAdapter[adapter]) revert Errors.InvalidConfig();
        if (_weightBps > 10_000) revert Errors.InvalidConfig();
        if (IYieldAdapter(adapter).asset() != address(weth)) revert Errors.InvalidConfig();

        adapters.push(adapter);
        isAdapter[adapter] = true;
        weightBps[adapter] = _weightBps;
        emit AdapterAdded(adapter, _weightBps);
    }

    function removeAdapter(address adapter) external onlyGovernor {
        if (!isAdapter[adapter]) revert Errors.InvalidConfig();
        // Drain it back to idle first.
        uint256 bal = IYieldAdapter(adapter).totalAssets();
        if (bal > 0) {
            IYieldAdapter(adapter).withdraw(bal, address(this));
        }
        // Remove from array (swap-and-pop).
        uint256 n = adapters.length;
        for (uint256 i; i < n; ++i) {
            if (adapters[i] == adapter) {
                adapters[i] = adapters[n - 1];
                adapters.pop();
                break;
            }
        }
        isAdapter[adapter] = false;
        delete weightBps[adapter];
        emit AdapterRemoved(adapter);
    }

    /// @notice Rebalance one adapter to a target asset level (in WETH).
    function rebalance(address adapter, uint256 targetAssets) external onlyGovernor nonReentrant {
        if (!isAdapter[adapter]) revert Errors.VenueDisabled(adapter);
        uint256 current = IYieldAdapter(adapter).totalAssets();
        uint256 moved;
        if (targetAssets > current) {
            uint256 needed = targetAssets - current;
            if (weth.balanceOf(address(this)) < needed) revert Errors.InsufficientLiquidity();
            weth.transfer(adapter, needed);
            IYieldAdapter(adapter).deposit(needed);
            moved = needed;
        } else if (targetAssets < current) {
            uint256 back = current - targetAssets;
            moved = IYieldAdapter(adapter).withdraw(back, address(this));
        }
        emit Rebalanced(adapter, targetAssets, moved);
    }

    // ---- Harvest -----------------------------------------------------------

    /// @inheritdoc ITreasury
    /// @notice Skim WETH above (HWM + senior liabilities). Treasury keeps the
    ///         performance fee for the junior (ETHX) and forwards the rest to
    ///         the YieldDistributor for the senior dividend.
    function harvest() external nonReentrant returns (uint256 toDistributor) {
        uint256 tcv = totalCollateralValue();
        uint256 liab = totalSeniorLiabilities();
        uint256 floor = liab > hwm ? liab : hwm; // protect liabilities first

        if (tcv <= floor) {
            hwm = tcv; // never rachet down, but keep accounting consistent if tcv > hwm
            return 0;
        }
        uint256 gross = tcv - floor;
        uint256 perfFee = (gross * performanceFeeBps) / 10_000;
        toDistributor = gross - perfFee;

        // Ensure idle WETH is available for the actual transfers.
        _ensureIdle(gross);

        if (perfFee > 0) {
            weth.transfer(perfFeeReceiver, perfFee);
        }
        if (toDistributor > 0) {
            address dist = ethx.yieldDistributor();
            weth.transfer(dist, toDistributor);
            // Push notification: distributor pulls the WETH it just received.
            (bool ok, ) = dist.call(abi.encodeWithSignature("push(uint256)", toDistributor));
            // We tolerate distributor failure — funds are already with it; it can
            // call push() itself later. We only revert on truly unexpected paths.
            ok;
        }
        // After paying, HWM is the floor again.
        hwm = totalCollateralValue();

        emit Harvested(gross, perfFee, toDistributor);
    }

    // ---- Internals ---------------------------------------------------------

    /// @dev If idle WETH is insufficient for `amount`, pull pro-rata from
    ///      adapters in declaration order.
    function _ensureIdle(uint256 amount) internal {
        uint256 idle = weth.balanceOf(address(this));
        if (idle >= amount) return;
        uint256 needed = amount - idle;

        uint256 n = adapters.length;
        for (uint256 i; i < n && needed > 0; ++i) {
            IYieldAdapter a = IYieldAdapter(adapters[i]);
            uint256 avail = a.maxWithdraw();
            if (avail == 0) continue;
            uint256 take = avail < needed ? avail : needed;
            uint256 got = a.withdraw(take, address(this));
            needed = needed > got ? needed - got : 0;
        }
        if (needed > 0) revert Errors.InsufficientLiquidity();
    }

    // ---- Governance --------------------------------------------------------

    function setPerformanceFee(uint16 newBps) external onlyGovernor {
        if (newBps > MAX_PERF_FEE_BPS) revert Errors.InvalidConfig();
        emit PerformanceFeeUpdated(performanceFeeBps, newBps);
        performanceFeeBps = newBps;
    }

    function setPerfFeeReceiver(address r) external onlyGovernor {
        if (r == address(0)) revert Errors.ZeroAddress();
        perfFeeReceiver = r;
    }

    function adaptersLength() external view returns (uint256) { return adapters.length; }
}
