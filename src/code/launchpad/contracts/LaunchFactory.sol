// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {LaunchToken} from "./LaunchToken.sol";
import {LpLocker} from "./LpLocker.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IUniswapV2Factory, IUniswapV2Router02} from "./interfaces/IUniswapV2.sol";

/// @notice Creates a token and its Uniswap V2 pool in ONE transaction, so nobody can trade
/// (or pre-create the pair) between token creation and the first liquidity. Optionally burns
/// and/or locks part of the LP in the same transaction. Everything else goes to the caller.
/// Stateless and ownerless: it never keeps tokens, ETH or LP after the call.
contract LaunchFactory {
    address public constant DEAD = 0x000000000000000000000000000000000000dEaD;

    IUniswapV2Router02 public immutable router;
    IUniswapV2Factory public immutable v2Factory;
    address public immutable weth;
    LpLocker public immutable locker;

    struct Allocation {
        address to;
        uint256 amount;
    }

    struct Params {
        string name;
        string symbol;
        uint256 supply;
        Allocation[] allocations;
        address feeWallet;
        uint16 buyTaxBps;
        uint16 sellTaxBps;
        uint16 maxWalletBps;
        uint16 lockBps;
        uint64 unlockAt;
        uint16 burnBps;
    }

    event Launched(
        address indexed token,
        address indexed pair,
        address indexed owner,
        uint256 supply,
        uint256 poolTokens,
        uint256 poolEth,
        uint256 liquidity,
        uint256 lpLocked,
        uint256 lpBurned
    );

    error NoEth();
    error BadAllocation();
    error BadLp();

    constructor(IUniswapV2Router02 router_, LpLocker locker_) {
        router = router_;
        v2Factory = IUniswapV2Factory(router_.factory());
        weth = router_.WETH();
        locker = locker_;
    }

    function launch(Params calldata p) external payable returns (address token, address pair, uint256 liquidity) {
        if (msg.value == 0) revert NoEth();
        if (uint256(p.lockBps) + p.burnBps > 10_000) revert BadLp();
        if (p.lockBps > 0 && p.unlockAt <= block.timestamp) revert BadLp();

        LaunchToken t = new LaunchToken(
            LaunchToken.Config({
                name: p.name,
                symbol: p.symbol,
                supply: p.supply,
                owner: msg.sender,
                feeWallet: p.feeWallet,
                buyTaxBps: p.buyTaxBps,
                sellTaxBps: p.sellTaxBps,
                maxWalletBps: p.maxWalletBps,
                router: address(router)
            })
        );
        token = address(t);
        pair = v2Factory.createPair(token, weth);
        t.setPair(pair);

        uint256 allocated;
        for (uint256 i; i < p.allocations.length; ++i) {
            if (p.allocations[i].to == address(0) || p.allocations[i].amount == 0) revert BadAllocation();
            allocated += p.allocations[i].amount;
            t.transfer(p.allocations[i].to, p.allocations[i].amount);
        }
        if (allocated >= p.supply) revert BadAllocation();
        uint256 poolTokens = p.supply - allocated;

        t.approve(address(router), poolTokens);
        (,, liquidity) = router.addLiquidityETH{value: msg.value}(token, poolTokens, poolTokens, msg.value, address(this), block.timestamp);

        uint256 burned = (liquidity * p.burnBps) / 10_000;
        uint256 locked = (liquidity * p.lockBps) / 10_000;
        if (burned > 0) IERC20(pair).transfer(DEAD, burned);
        if (locked > 0) {
            IERC20(pair).approve(address(locker), locked);
            locker.lock(pair, locked, p.unlockAt, msg.sender);
        }
        IERC20(pair).transfer(msg.sender, liquidity - burned - locked);

        emit Launched(token, pair, msg.sender, p.supply, poolTokens, msg.value, liquidity, locked, burned);
    }
}
