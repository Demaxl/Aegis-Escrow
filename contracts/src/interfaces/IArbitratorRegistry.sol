// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title IArbitratorRegistry
/// @notice Interface for managing the set of accounts authorized to resolve escrow disputes.
interface IArbitratorRegistry {
    /// @notice Emitted when an account is granted the arbitrator role.
    /// @param arbitrator The account that received the arbitrator role.
    /// @param admin The admin account that granted the role.
    event ArbitratorGranted(address indexed arbitrator, address indexed admin);

    /// @notice Emitted when an account has the arbitrator role revoked.
    /// @param arbitrator The account that lost the arbitrator role.
    /// @param admin The admin account that revoked the role.
    event ArbitratorRevoked(address indexed arbitrator, address indexed admin);

    /// @notice Grants the arbitrator role to an account.
    /// @dev Restricted to admins. Reverts if `arbitrator` is the zero address.
    /// @param arbitrator The account to grant the arbitrator role to.
    function grantArbitrator(address arbitrator) external;

    /// @notice Revokes the arbitrator role from an account.
    /// @dev Restricted to admins. Reverts if `arbitrator` is the zero address.
    /// @param arbitrator The account to revoke the arbitrator role from.
    function revokeArbitrator(address arbitrator) external;

    /// @notice Checks whether an account currently holds the arbitrator role.
    /// @param account The account to check.
    /// @return True if `account` is an arbitrator, false otherwise.
    function isArbitrator(address account) external view returns (bool);
}
