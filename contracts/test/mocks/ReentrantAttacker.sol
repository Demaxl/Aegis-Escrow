// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {EscrowFactory} from "../../src/EscrowFactory.sol";
import {EscrowTypes} from "../../src/libraries/EscrowTypes.sol";

/// @notice Receives native ETH and immediately reenters EscrowFactory fund-moving entrypoints.
contract ReentrantAttacker {
    enum AttackMode {
        NONE,
        WITHDRAW,
        WITHDRAW_FEES
    }

    EscrowFactory public factory;
    AttackMode public mode;
    address public feeToken;
    address public feeTo;
    uint256 public feeAmount;

    constructor(EscrowFactory factory_) {
        factory = factory_;
    }

    function attackWithdraw(address token) external {
        mode = AttackMode.WITHDRAW;
        factory.withdraw(token);
        mode = AttackMode.NONE;
    }

    function attackWithdrawFees(address token, address to, uint256 amount) external {
        mode = AttackMode.WITHDRAW_FEES;
        feeToken = token;
        feeTo = to;
        feeAmount = amount;
        factory.withdrawFees(token, to, amount);
        mode = AttackMode.NONE;
    }

    receive() external payable {
        if (mode == AttackMode.WITHDRAW) {
            mode = AttackMode.NONE;
            factory.withdraw(EscrowTypes.NATIVE_TOKEN);
        } else if (mode == AttackMode.WITHDRAW_FEES) {
            mode = AttackMode.NONE;
            factory.withdrawFees(feeToken, feeTo, feeAmount);
        }
    }
}
