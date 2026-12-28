// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {IERC20}    from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ERC20}    from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Ownable}    from "@openzeppelin/contracts/access/Ownable.sol";
import {Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";

/// @title ETHXStaking — Synthetix-style staking rewards for ETHX holders.
/// @notice ETHX is the protocol's junior/equity token. Holding ETHX gives you
///         NAV exposure to the protocol. Staking ETHX into this contract
///         additionally earns you a stream of WETH rewards funded by:
///           - Performance fees from Treasury harvests
///           - A configurable fraction of ATM premium income
///           - Anything else governance routes here via notifyRewardAmount()
///
///         Senior holders (sETHR) continue to earn the base Aave yield via
///         the YieldDistributor. ETHX yield is funded by protocol surplus
///         (perf fees, ATM income), so adding this does NOT dilute senior yield.
///
/// @dev    Standard "rewardPerTokenStored" accounting (Synthetix StakingRewards
///         pattern). Used by countless protocols, audit-friendly.
///
///         The staked token uses an internal ERC20 receipt called sETHX.
///         sETHX is NON-REBASING — you always get 1 sETHX per 1 ETHX. Yield
///         accrues as claimable WETH, not as appreciating sETHX. This keeps
///         the supply of ETHX-claims constant for NAV oracle correctness.
contract ETHXStaking is ERC20, Ownable2Step, ReentrancyGuard {
    using SafeERC20 for IERC20;

    // ---- Immutables --------------------------------------------------------
    IERC20 public immutable stakingToken; // ETHX
    IERC20 public immutable rewardToken;  // WETH

    // ---- Reward accounting -------------------------------------------------
    address public distributor;           // Allowed to call notifyRewardAmount
    uint256 public rewardsDuration;       // Length of a reward period (e.g. 7d)
    uint256 public periodFinish;          // Timestamp when current period ends
    uint256 public rewardRate;            // Tokens per second
    uint256 public lastUpdateTime;
    uint256 public rewardPerTokenStored;

    mapping(address => uint256) public userRewardPerTokenPaid;
    mapping(address => uint256) public rewards;

    // ---- Events ------------------------------------------------------------
    event Staked(address indexed user, uint256 amount);
    event Unstaked(address indexed user, uint256 amount);
    event RewardPaid(address indexed user, uint256 amount);
    event RewardAdded(uint256 amount, uint256 newPeriodFinish);
    event DistributorUpdated(address indexed oldD, address indexed newD);
    event RewardsDurationUpdated(uint256 oldD, uint256 newD);

    // ---- Errors ------------------------------------------------------------
    error ZeroAmount();
    error NotDistributor();
    error InsufficientBalance();
    error PeriodActive();
    error RewardTooHigh();
    error ZeroAddress();

    constructor(
        IERC20 _stakingToken,
        IERC20 _rewardToken,
        address _owner,
        address _distributor,
        uint256 _rewardsDuration
    ) ERC20("Staked ETHX", "sETHX") Ownable(_owner) {
        if (_distributor == address(0)) revert ZeroAddress();
        stakingToken = _stakingToken;
        rewardToken  = _rewardToken;
        distributor  = _distributor;
        rewardsDuration = _rewardsDuration == 0 ? 7 days : _rewardsDuration;
    }

    // ---- Modifiers ---------------------------------------------------------
    modifier updateReward(address account) {
        rewardPerTokenStored = rewardPerToken();
        lastUpdateTime = lastTimeRewardApplicable();
        if (account != address(0)) {
            rewards[account] = earned(account);
            userRewardPerTokenPaid[account] = rewardPerTokenStored;
        }
        _;
    }

    // =========================================================================
    //                               VIEWS
    // =========================================================================

    function lastTimeRewardApplicable() public view returns (uint256) {
        return block.timestamp < periodFinish ? block.timestamp : periodFinish;
    }

    function rewardPerToken() public view returns (uint256) {
        uint256 supply = totalSupply();
        if (supply == 0) return rewardPerTokenStored;
        return rewardPerTokenStored +
            ((lastTimeRewardApplicable() - lastUpdateTime) * rewardRate * 1e18) / supply;
    }

    function earned(address account) public view returns (uint256) {
        return (balanceOf(account) * (rewardPerToken() - userRewardPerTokenPaid[account])) / 1e18
               + rewards[account];
    }

    function getRewardForDuration() external view returns (uint256) {
        return rewardRate * rewardsDuration;
    }

    /// @notice Alias for `rewardToken`. The Synthetix StakingRewards
    ///         convention (and FeeSplitter's IRewardsDistributor sanity check
    ///         at construction) expects a `rewardsToken()` accessor. Exposed
    ///         so external integrations resolve the reward asset by either
    ///         name. View-only; changes no behaviour.
    function rewardsToken() external view returns (address) {
        return address(rewardToken);
    }

    // =========================================================================
    //                              USER ACTIONS
    // =========================================================================

    function stake(uint256 amount) external nonReentrant updateReward(msg.sender) {
        if (amount == 0) revert ZeroAmount();
        stakingToken.safeTransferFrom(msg.sender, address(this), amount);
        _mint(msg.sender, amount);
        emit Staked(msg.sender, amount);
    }

    /// @notice Mint sETHX on behalf of `receiver` while pulling ETHX from
    ///         msg.sender (typically a zapper that just bought ETHX).
    function stakeFor(address receiver, uint256 amount) external nonReentrant updateReward(receiver) {
        if (amount == 0) revert ZeroAmount();
        if (receiver == address(0)) revert ZeroAddress();
        stakingToken.safeTransferFrom(msg.sender, address(this), amount);
        _mint(receiver, amount);
        emit Staked(receiver, amount);
    }

    function unstake(uint256 amount) public nonReentrant updateReward(msg.sender) {
        if (amount == 0) revert ZeroAmount();
        if (balanceOf(msg.sender) < amount) revert InsufficientBalance();
        _burn(msg.sender, amount);
        stakingToken.safeTransfer(msg.sender, amount);
        emit Unstaked(msg.sender, amount);
    }

    function claim() public nonReentrant updateReward(msg.sender) returns (uint256 reward) {
        reward = rewards[msg.sender];
        if (reward > 0) {
            rewards[msg.sender] = 0;
            rewardToken.safeTransfer(msg.sender, reward);
            emit RewardPaid(msg.sender, reward);
        }
    }

    /// @notice Convenience: unstake all + claim in one call.
    function exit() external {
        unstake(balanceOf(msg.sender));
        claim();
    }

    // =========================================================================
    //                             DISTRIBUTOR
    // =========================================================================

    /// @notice Notify a new reward amount. The caller must have already
    ///         transferred `amount` of rewardToken to this contract.
    /// @dev    Either starts a new period or extends the existing one,
    ///         smoothing the rate.
    function notifyRewardAmount(uint256 amount) external updateReward(address(0)) {
        if (msg.sender != distributor && msg.sender != owner()) revert NotDistributor();

        if (block.timestamp >= periodFinish) {
            rewardRate = amount / rewardsDuration;
        } else {
            uint256 remaining = periodFinish - block.timestamp;
            uint256 leftover  = remaining * rewardRate;
            rewardRate = (amount + leftover) / rewardsDuration;
        }

        // Sanity: contract must hold enough rewardToken to cover the next period.
        // This prevents notifying a phantom amount.
        uint256 bal = rewardToken.balanceOf(address(this));
        if (rewardRate * rewardsDuration > bal) revert RewardTooHigh();

        lastUpdateTime = block.timestamp;
        periodFinish   = block.timestamp + rewardsDuration;
        emit RewardAdded(amount, periodFinish);
    }

    // =========================================================================
    //                              ADMIN
    // =========================================================================

    function setDistributor(address d) external onlyOwner {
        if (d == address(0)) revert ZeroAddress();
        emit DistributorUpdated(distributor, d);
        distributor = d;
    }

    function setRewardsDuration(uint256 d) external onlyOwner {
        // Can only change duration when no active reward stream.
        if (block.timestamp <= periodFinish) revert PeriodActive();
        if (d == 0) revert ZeroAmount();
        emit RewardsDurationUpdated(rewardsDuration, d);
        rewardsDuration = d;
    }

    /// @notice Rescue tokens accidentally sent — but never the staking or
    ///         in-period reward tokens.
    function rescue(IERC20 token, address to, uint256 amount) external onlyOwner {
        if (address(token) == address(stakingToken)) revert ZeroAmount();
        if (address(token) == address(rewardToken)) {
            // Only allow rescuing reward token *above* the committed reward stream.
            uint256 committed = block.timestamp < periodFinish
                ? (periodFinish - block.timestamp) * rewardRate
                : 0;
            uint256 bal = token.balanceOf(address(this));
            if (amount > bal - committed) revert RewardTooHigh();
        }
        token.safeTransfer(to, amount);
    }

    // ---- ERC20 hardening ---------------------------------------------------
    /// @notice sETHX is non-transferable to keep reward accounting simple
    ///         and prevent secondary markets from gaming reward streams.
    function _update(address from, address to, uint256 value) internal override {
        // Allow mint (from=0) and burn (to=0); block transfers.
        if (from != address(0) && to != address(0)) revert("sETHX non-transferable");
        super._update(from, to, value);
    }
}
