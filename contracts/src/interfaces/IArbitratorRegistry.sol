// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IArbitratorRegistry {
    event ArbitratorGranted(address indexed arbitrator, address indexed admin);
    event ArbitratorRevoked(address indexed arbitrator, address indexed admin);

    function grantArbitrator(address arbitrator) external;
    function revokeArbitrator(address arbitrator) external;
    function isArbitrator(address account) external view returns (bool);
}
