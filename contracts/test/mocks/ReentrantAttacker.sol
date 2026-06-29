// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {EscrowFactory} from "../../src/EscrowFactory.sol";
import {EscrowTypes} from "../../src/libraries/EscrowTypes.sol";

contract ReentrantAttacker {
    EscrowFactory public factory;
    uint256 public targetId;
    bool public attacking;

    constructor(EscrowFactory factory_) {
        factory = factory_;
    }

    function attackWithdraw(address token) external {
        attacking = true;
        factory.withdraw(token);
    }

    receive() external payable {
        if (attacking) {
            attacking = false;
            factory.withdraw(EscrowTypes.NATIVE_TOKEN);
        }
    }
}
