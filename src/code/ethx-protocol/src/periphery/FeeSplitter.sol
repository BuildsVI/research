// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {IERC20}            from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20}         from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard}   from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @notice Minimal Synthetix-style StakingRewards interface used by ETHXStaking.
interface IRewardsDistributor {
    function notifyRewardAmount(uint256 reward) external;
    function rewardsToken() external view returns (address);
}

/// @title  FeeSplitter
/// @notice Receives WETH (the ETHX/WETH Uniswap V3 pool fee asset, after
///         LiquidityManager.collectFees() routes here) and splits it between
///         three immutable destinations:
///
///           - stakingDest:  receives `stakingBps / 10_000` of every distribute call.
///                           Must implement notifyRewardAmount(uint256) (Synthetix
///                           StakingRewards pattern). FeeSplitter transfers the
///                           reward and then notifies, so periodFinish on the
///                           staking contract advances correctly.
///           - opsDest:      receives `opsBps / 10_000`. The protocol-operations
///                           wallet. No notify hook is invoked; pure safeTransfer.
///           - reserveDest:  receives the remainder (10_000 − stakingBps − opsBps).
///                           Intended to be the StrategicReserve contract
///                           (immutable, governor-timelocked allocation,
///                           no rug surface).
///
/// @dev    Design properties:
///           - All routing addresses are IMMUTABLE at construction. There is
///             no setter for any destination, no owner, no upgradeability.
///           - The split ratios (stakingBps, opsBps) are also IMMUTABLE.
///             Changing the split requires deploying a new FeeSplitter and
///             pointing LiquidityManager's feeReceiver at the new one (which
///             only the LM owner can do).
///           - Anyone can call `distribute()`. The destinations are fixed at
///             deploy, so caller identity does not affect where funds go.
///             This means a keeper, the UI, or even a holder can trigger
///             distribution without trusted operator availability.
///
/// @dev    NON-GOALS:
///           - This contract does NOT collect from Uniswap. LiquidityManager
///             does that. LM is configured so feeReceiver == address(this).
///           - This contract does NOT swap. The pool is ETHX/WETH; the fee
///             accrues in WETH and ETHX. ETHX fees are forwarded raw to the
///             reserve (the reserve can hold ETHX too). WETH fees are split.
///           - Holding ETHX in the reserve is intentional — it is the analog
///             to MicroStrategy holding its own equity-backed asset. It is
///             never sold automatically.
contract FeeSplitter is ReentrancyGuard {
    using SafeERC20 for IERC20;

    // ---- Immutables --------------------------------------------------------

    /// @notice The asset that gets split. In the ETHR/STRC topology this is WETH.
    IERC20  public immutable feeAsset;

    /// @notice ETHX is forwarded raw (not split) to the reserve. Stored so we
    ///         can recognise it via `forwardSecondaryAsset()`. Set to zero to
    ///         disable secondary forwarding.
    IERC20  public immutable secondaryAsset;

    /// @notice Destination for the staking-reward portion. Must accept
    ///         IRewardsDistributor.notifyRewardAmount(uint256). Typically
    ///         ETHXStaking.
    address public immutable stakingDest;

    /// @notice Destination for the operations portion. A wallet or contract
    ///         that receives the protocol-ops share of LP fees. Pure
    ///         safeTransfer; no notify hook is invoked.
    address public immutable opsDest;

    /// @notice Destination for the reserve portion. Typically StrategicReserve.
    address public immutable reserveDest;

    /// @notice Basis points of every feeAsset distribute that go to staking.
    ///         stakingBps + opsBps must be <= 10_000; reserve receives the
    ///         remainder.
    uint16  public immutable stakingBps;

    /// @notice Basis points that go to opsDest. See above.
    uint16  public immutable opsBps;

    /// @notice Minimum feeAsset balance required to allow a distribute call.
    ///         Prevents griefing the staking contract with tiny notifications
    ///         that shrink the rewardRate (Synthetix StakingRewards has this
    ///         pathology if notified with dust mid-period).
    uint256 public immutable minDistribute;

    // ---- Events ------------------------------------------------------------

    event Distributed(
        address indexed caller,
        uint256 totalFeeAsset,
        uint256 toStaking,
        uint256 toOps,
        uint256 toReserve
    );
    event SecondaryForwarded(address indexed caller, uint256 amount);

    // ---- Errors ------------------------------------------------------------

    error ZeroAddress();
    error InvalidBps();
    error BelowMinDistribute();
    error NothingToForward();
    error StakingAssetMismatch();

    constructor(
        IERC20  _feeAsset,
        IERC20  _secondaryAsset,    // may be address(0)
        address _stakingDest,       // must accept IRewardsDistributor
        address _opsDest,
        address _reserveDest,
        uint16  _stakingBps,
        uint16  _opsBps,
        uint256 _minDistribute
    ) {
        if (address(_feeAsset) == address(0)) revert ZeroAddress();
        if (_stakingDest == address(0) || _opsDest == address(0) || _reserveDest == address(0)) {
            revert ZeroAddress();
        }
        // staking + ops must leave room for reserve (or exactly fill it).
        if (uint256(_stakingBps) + uint256(_opsBps) > 10_000) revert InvalidBps();

        // Sanity-check: the staking contract pays its rewards in feeAsset.
        // If a misconfigured staking contract is wired, distribute() would
        // either fail or worse, silently send notifyRewardAmount without
        // funds. Fail fast at deploy.
        address rewardsToken = IRewardsDistributor(_stakingDest).rewardsToken();
        if (rewardsToken != address(_feeAsset)) revert StakingAssetMismatch();

        feeAsset       = _feeAsset;
        secondaryAsset = _secondaryAsset;
        stakingDest    = _stakingDest;
        opsDest        = _opsDest;
        reserveDest    = _reserveDest;
        stakingBps     = _stakingBps;
        opsBps         = _opsBps;
        minDistribute  = _minDistribute;
    }

    // =========================================================================
    //                              DISTRIBUTE
    // =========================================================================

    /// @notice Split current feeAsset balance between stakingDest, opsDest
    ///         and reserveDest. Permissionless. Reverts if balance < minDistribute.
    function distribute() external nonReentrant returns (
        uint256 toStaking,
        uint256 toOps,
        uint256 toReserve
    ) {
        uint256 bal = feeAsset.balanceOf(address(this));
        if (bal < minDistribute) revert BelowMinDistribute();

        toStaking = (bal * stakingBps) / 10_000;
        toOps     = (bal * opsBps)     / 10_000;
        // Reserve gets the remainder (handles integer-division rounding so
        // every wei is accounted for in exactly one bucket).
        toReserve = bal - toStaking - toOps;

        if (toStaking > 0) {
            // Standard Synthetix pattern: transfer reward, then notify.
            feeAsset.safeTransfer(stakingDest, toStaking);
            IRewardsDistributor(stakingDest).notifyRewardAmount(toStaking);
        }
        if (toOps > 0) {
            feeAsset.safeTransfer(opsDest, toOps);
        }
        if (toReserve > 0) {
            feeAsset.safeTransfer(reserveDest, toReserve);
        }

        emit Distributed(msg.sender, bal, toStaking, toOps, toReserve);
    }

    /// @notice Forward the entire secondaryAsset balance to the reserve, raw,
    ///         no split. Used for ETHX fees accruing in the pool (we don't
    ///         want to convert them into staking rewards because that would
    ///         dilute holders without market price).
    function forwardSecondaryAsset() external nonReentrant returns (uint256 amount) {
        if (address(secondaryAsset) == address(0)) revert NothingToForward();
        amount = secondaryAsset.balanceOf(address(this));
        if (amount == 0) revert NothingToForward();
        secondaryAsset.safeTransfer(reserveDest, amount);
        emit SecondaryForwarded(msg.sender, amount);
    }

    // ---- Views -------------------------------------------------------------

    /// @notice Preview the next distribution at current balances.
    function previewDistribute() external view returns (
        uint256 currentBalance,
        uint256 wouldGoToStaking,
        uint256 wouldGoToOps,
        uint256 wouldGoToReserve,
        bool    callable
    ) {
        currentBalance   = feeAsset.balanceOf(address(this));
        wouldGoToStaking = (currentBalance * stakingBps) / 10_000;
        wouldGoToOps     = (currentBalance * opsBps)     / 10_000;
        wouldGoToReserve = currentBalance - wouldGoToStaking - wouldGoToOps;
        callable         = currentBalance >= minDistribute;
    }
}
