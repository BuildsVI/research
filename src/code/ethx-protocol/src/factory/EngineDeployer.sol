// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {YieldDistributor} from "../engine/YieldDistributor.sol";
import {PegController}    from "../engine/PegController.sol";
import {JuniorATM}        from "../engine/JuniorATM.sol";

contract EngineDeployer {
    struct EngineParams {
        address ethx;
        address weth;
        address swapRouter;
        uint64  pegEpochLength;
        uint16  initialDividendBps;
        uint64  atmEpochLength;
        uint256 atmEpochIssueCap;
    }

    function deployEngine(EngineParams calldata p)
        external
        returns (address yieldDistributor, address pegController, address juniorATM)
    {
        yieldDistributor = address(new YieldDistributor(p.ethx, p.weth));
        pegController    = address(new PegController(p.ethx, p.pegEpochLength, p.initialDividendBps));
        juniorATM        = address(new JuniorATM(p.ethx, p.weth, p.swapRouter, p.atmEpochLength, p.atmEpochIssueCap));
    }
}
