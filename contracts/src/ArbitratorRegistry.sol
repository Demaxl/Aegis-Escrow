// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {IArbitratorRegistry} from "./interfaces/IArbitratorRegistry.sol";
import {EscrowTypes} from "./libraries/EscrowTypes.sol";

contract ArbitratorRegistry is AccessControl, IArbitratorRegistry {
    bytes32 public constant ARBITRATOR_ROLE = keccak256("ARBITRATOR_ROLE");

    constructor(address admin) {
        if (admin == address(0)) revert EscrowTypes.InvalidAddress();
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
    }

    function grantArbitrator(address arbitrator) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (arbitrator == address(0)) revert EscrowTypes.InvalidAddress();
        _grantRole(ARBITRATOR_ROLE, arbitrator);
        emit ArbitratorGranted(arbitrator, msg.sender);
    }

    function revokeArbitrator(address arbitrator) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (arbitrator == address(0)) revert EscrowTypes.InvalidAddress();
        _revokeRole(ARBITRATOR_ROLE, arbitrator);
        emit ArbitratorRevoked(arbitrator, msg.sender);
    }

    function isArbitrator(address account) external view returns (bool) {
        return hasRole(ARBITRATOR_ROLE, account);
    }
}
