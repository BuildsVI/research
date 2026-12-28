// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {ETHR} from "../core/ETHR.sol";

contract ETHRDeployer {
    function deployETHR(string calldata name_, string calldata symbol_, address ethx, address weth)
        external
        returns (address)
    {
        return address(new ETHR(name_, symbol_, ethx, weth));
    }
}
