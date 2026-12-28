// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {ETHX} from "../core/ETHX.sol";

/// @notice Deploys ETHX and owns the registration / finalize privilege on it
///         (since the contract that deploys ETHX is recorded as its `factory`).
///         The orchestrator (ProtocolFactory) is the only address allowed to
///         direct this deployer.
contract ETHXDeployer {
    address public orchestrator;

    function deployETHX(
        string calldata name_,
        string calldata symbol_,
        address governor,
        address guardian
    ) external returns (address ethx) {
        if (orchestrator == address(0)) {
            orchestrator = msg.sender;
        } else {
            require(msg.sender == orchestrator, "ETHXDeployer: not orchestrator");
        }
        ETHX e = new ETHX(name_, symbol_, governor, guardian);
        ethx = address(e);
    }

    function registerAndFinalize(
        address ethx,
        bytes32[] calldata ids,
        address[] calldata addrs,
        address[] calldata initialHolders,
        uint256[] calldata initialAmounts
    ) external {
        require(msg.sender == orchestrator, "ETHXDeployer: not orchestrator");
        require(ids.length == addrs.length, "ETHXDeployer: length mismatch");
        ETHX e = ETHX(ethx);
        for (uint256 i; i < ids.length; ++i) {
            e.registerModule(ids[i], addrs[i]);
        }
        if (initialHolders.length > 0) {
            e.seedInitialSupply(initialHolders, initialAmounts);
        }
        e.finalize();
    }
}
