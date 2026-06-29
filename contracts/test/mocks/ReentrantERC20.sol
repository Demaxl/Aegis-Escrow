// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {EscrowFactory} from "../../src/EscrowFactory.sol";

contract ReentrantERC20 is ERC20 {
    EscrowFactory public factory;
    uint256 public targetId;
    bool public reentering;

    constructor(EscrowFactory factory_) ERC20("Reentrant", "RENT") {
        factory = factory_;
    }

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }

    function setTarget(uint256 id) external {
        targetId = id;
        reentering = true;
    }

    function transferFrom(address from, address to, uint256 amount) public override returns (bool) {
        if (reentering) {
            reentering = false;
            factory.fundEscrow(targetId);
        }
        return super.transferFrom(from, to, amount);
    }
}
