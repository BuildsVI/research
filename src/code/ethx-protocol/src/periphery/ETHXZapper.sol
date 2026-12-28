// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {IERC20}    from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";

import {IWETH}       from "../interfaces/external/IWETH.sol";

/// @notice Uniswap V3 SwapRouter exact-input-single (subset).
interface IUniV3SwapRouter {
    struct ExactInputSingleParams {
        address tokenIn;
        address tokenOut;
        uint24  fee;
        address recipient;
        uint256 deadline;
        uint256 amountIn;
        uint256 amountOutMinimum;
        uint160 sqrtPriceLimitX96;
    }
    function exactInputSingle(ExactInputSingleParams calldata) external payable returns (uint256 amountOut);
}

interface IETHXStakingMin {
    function stakeFor(address receiver, uint256 amount) external;
}

/// @title ETHXZapper
/// @notice One-tx "buy ETHX + stake to earn yield" for retail UX.
///         The zapper:
///           1. Pulls WETH from the user (or wraps native ETH).
///           2. Swaps WETH → ETHX on Uniswap V3 (exact-input single-hop).
///           3. Stakes resulting ETHX into ETHXStaking on behalf of the user.
///
/// @dev    The protocol's primary issuance pathway for *new* ETHX is the
///         JuniorATM (when there's a NAV premium). Secondary issuance is
///         Uniswap V3 liquidity. This zapper interacts with secondary; if
///         depth is thin at launch, prices will move quickly. Users are
///         protected by `minEthxOut` slippage parameter.
contract ETHXZapper is Ownable2Step, ReentrancyGuard, Pausable {
    using SafeERC20 for IERC20;

    IWETH          public immutable weth;
    IERC20         public immutable ethx;
    IUniV3SwapRouter    public immutable swapRouter;
    IETHXStakingMin public immutable staking;
    uint24         public immutable poolFee;       // V3 fee tier for ETHX/WETH

    event Zapped(address indexed user, uint256 wethIn, uint256 ethxOut);
    event UnstakedAndSold(address indexed user, uint256 ethxIn, uint256 wethOut, bool asEth);

    error ZeroAmount();
    error SlippageEthx(uint256 got, uint256 min);
    error EthTransferFailed();

    constructor(
        IWETH _weth,
        IERC20 _ethx,
        IUniV3SwapRouter _router,
        IETHXStakingMin _staking,
        uint24 _poolFee,
        address _owner
    ) Ownable(_owner) {
        weth       = _weth;
        ethx       = _ethx;
        swapRouter = _router;
        staking    = _staking;
        poolFee    = _poolFee;

        // Approvals once.
        IERC20(address(_weth)).forceApprove(address(_router), type(uint256).max);
        IERC20(_ethx).forceApprove(address(_staking), type(uint256).max);
    }

    receive() external payable {
        require(msg.sender == address(weth), "EOA send not allowed");
    }

    /// @notice Pull WETH, swap → ETHX, stake to receiver.
    function buyAndStakeWETH(uint256 wethIn, uint256 minEthxOut, address receiver)
        external
        nonReentrant
        whenNotPaused
        returns (uint256 ethxOut)
    {
        if (wethIn == 0) revert ZeroAmount();
        IERC20(address(weth)).safeTransferFrom(msg.sender, address(this), wethIn);
        ethxOut = _swapAndStake(wethIn, minEthxOut, receiver);
        emit Zapped(receiver, wethIn, ethxOut);
    }

    /// @notice Native ETH variant: wraps then swaps.
    function buyAndStakeETH(uint256 minEthxOut, address receiver)
        external
        payable
        nonReentrant
        whenNotPaused
        returns (uint256 ethxOut)
    {
        if (msg.value == 0) revert ZeroAmount();
        weth.deposit{value: msg.value}();
        ethxOut = _swapAndStake(msg.value, minEthxOut, receiver);
        emit Zapped(receiver, msg.value, ethxOut);
    }

    function _swapAndStake(uint256 wethIn, uint256 minEthxOut, address receiver) internal returns (uint256 ethxOut) {
        IUniV3SwapRouter.ExactInputSingleParams memory p = IUniV3SwapRouter.ExactInputSingleParams({
            tokenIn:           address(weth),
            tokenOut:          address(ethx),
            fee:               poolFee,
            recipient:         address(this),
            deadline:          block.timestamp + 600,
            amountIn:          wethIn,
            amountOutMinimum:  minEthxOut,
            sqrtPriceLimitX96: 0
        });
        ethxOut = swapRouter.exactInputSingle(p);
        if (ethxOut < minEthxOut) revert SlippageEthx(ethxOut, minEthxOut);

        // Stake on behalf of the user. The ETHX is already approved to staking.
        staking.stakeFor(receiver, ethxOut);
    }

    // ---- Admin -------------------------------------------------------------
    function pause()   external onlyOwner { _pause(); }
    function unpause() external onlyOwner { _unpause(); }

    function rescue(IERC20 token, address to, uint256 amount) external onlyOwner {
        token.safeTransfer(to, amount);
    }
}
