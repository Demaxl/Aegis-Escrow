// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script} from "forge-std/Script.sol";
import {ArbitratorRegistry} from "../src/ArbitratorRegistry.sol";
import {EscrowFactory} from "../src/EscrowFactory.sol";

/// @title Deploy
/// @notice Foundry script that deploys the escrow system and wires the factory to the registry.
/// @dev Reads configuration from the environment: `DEPLOYER_ADDRESS` (admin), `TREASURY`,
///      `PROTOCOL_FEE_BPS`, and `DISPUTE_FEE`.
contract Deploy is Script {
    /// @notice Deploys {ArbitratorRegistry} and {EscrowFactory}, then links the registry on the factory.
    function run() external {
        address admin = vm.envAddress("DEPLOYER_ADDRESS");
        address treasury = vm.envAddress("TREASURY");
        uint256 protocolFeeBps = vm.envUint("PROTOCOL_FEE_BPS");
        uint256 disputeFee = vm.envUint("DISPUTE_FEE");

        vm.startBroadcast();

        ArbitratorRegistry registry = new ArbitratorRegistry(admin);
        EscrowFactory factory = new EscrowFactory(admin, treasury, protocolFeeBps, disputeFee);
        factory.setArbitratorRegistry(address(registry));

        vm.stopBroadcast();
    }
}
