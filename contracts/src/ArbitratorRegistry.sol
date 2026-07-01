// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {IArbitratorRegistry} from "./interfaces/IArbitratorRegistry.sol";
import {EscrowTypes} from "./libraries/EscrowTypes.sol";

/// @title ArbitratorRegistry
/// @notice Manages the set of accounts authorized to resolve escrow disputes using role-based
///         access control.
/// @dev The deployer-supplied admin holds `DEFAULT_ADMIN_ROLE` and manages the `ARBITRATOR_ROLE`.
contract ArbitratorRegistry is AccessControl, IArbitratorRegistry {
    /// @notice Role identifier for accounts permitted to resolve disputes.
    bytes32 public constant ARBITRATOR_ROLE = keccak256("ARBITRATOR_ROLE");

    /// @notice Deploys the registry and assigns the admin role.
    /// @param admin The account granted `DEFAULT_ADMIN_ROLE`; must be non-zero.
    constructor(address admin) {
        if (admin == address(0)) revert EscrowTypes.InvalidAddress();
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
    }

    /// @inheritdoc IArbitratorRegistry
    function grantArbitrator(address arbitrator) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (arbitrator == address(0)) revert EscrowTypes.InvalidAddress();
        _grantRole(ARBITRATOR_ROLE, arbitrator);
        emit ArbitratorGranted(arbitrator, msg.sender);
    }

    /// @inheritdoc IArbitratorRegistry
    function revokeArbitrator(address arbitrator) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (arbitrator == address(0)) revert EscrowTypes.InvalidAddress();
        _revokeRole(ARBITRATOR_ROLE, arbitrator);
        emit ArbitratorRevoked(arbitrator, msg.sender);
    }

    /// @inheritdoc IArbitratorRegistry
    function isArbitrator(address account) external view returns (bool) {
        return hasRole(ARBITRATOR_ROLE, account);
    }
}
