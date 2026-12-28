// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {SETHR}  from "../core/SETHR.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract SETHRDeployer {
    function deploySETHR(
        string calldata name_,
        string calldata symbol_,
        address ethx,
        address ethr,
        uint64 cooldown,
        uint64 vesting
    ) external returns (address) {
        return address(new SETHR(name_, symbol_, ethx, IERC20(ethr), cooldown, vesting));
    }
}
