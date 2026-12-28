// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.24;

import {Treasury} from "../core/Treasury.sol";

contract TreasuryDeployer {
    function deployTreasury(address ethx, address weth, address perfFeeReceiver)
        external
        returns (address)
    {
        return address(new Treasury(ethx, weth, perfFeeReceiver));
    }
}
