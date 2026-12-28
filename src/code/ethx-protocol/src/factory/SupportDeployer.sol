// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {NAVOracle}     from "../support/NAVOracle.sol";
import {Buffer}        from "../support/Buffer.sol";
import {AaveV3Adapter} from "../support/adapters/AaveV3Adapter.sol";

contract SupportDeployer {
    struct SupportParams {
        address ethx;
        address weth;
        address ethUsdFeed;
        address aaveV3Pool;
        address bufferReserve;
        uint16  bufferTargetMonths;
    }

    function deploySupport(SupportParams calldata p)
        external
        returns (address navOracle, address buffer, address aaveAdapter)
    {
        navOracle   = address(new NAVOracle(p.ethx, p.ethUsdFeed));
        buffer      = address(new Buffer(p.ethx, p.bufferReserve, p.bufferTargetMonths));
        aaveAdapter = address(new AaveV3Adapter(p.ethx, p.aaveV3Pool, p.weth, "aave-v3"));
    }
}
