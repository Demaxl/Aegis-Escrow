// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {ArbitratorRegistry} from "../src/ArbitratorRegistry.sol";
import {IArbitratorRegistry} from "../src/interfaces/IArbitratorRegistry.sol";
import {EscrowTypes} from "../src/libraries/EscrowTypes.sol";

contract ArbitratorRegistryTest is Test {
    ArbitratorRegistry internal registry;
    address internal admin = makeAddr("admin");
    address internal arbitrator = makeAddr("arbitrator");
    address internal stranger = makeAddr("stranger");

    function setUp() public {
        registry = new ArbitratorRegistry(admin);
    }

    function test_grantAndCheckArbitrator() public {
        vm.prank(admin);
        registry.grantArbitrator(arbitrator);

        assertTrue(registry.isArbitrator(arbitrator));
        assertFalse(registry.isArbitrator(stranger));
    }

    function test_revokeArbitrator() public {
        vm.startPrank(admin);
        registry.grantArbitrator(arbitrator);
        registry.revokeArbitrator(arbitrator);
        vm.stopPrank();

        assertFalse(registry.isArbitrator(arbitrator));
    }

    function test_revert_grantByNonAdmin() public {
        vm.prank(stranger);
        vm.expectRevert();
        registry.grantArbitrator(arbitrator);
    }

    function test_revert_grantZeroAddress() public {
        vm.prank(admin);
        vm.expectRevert(EscrowTypes.InvalidAddress.selector);
        registry.grantArbitrator(address(0));
    }

    function test_revert_constructorZeroAdmin() public {
        vm.expectRevert(EscrowTypes.InvalidAddress.selector);
        new ArbitratorRegistry(address(0));
    }

    function test_events() public {
        vm.expectEmit(true, true, false, false);
        emit IArbitratorRegistry.ArbitratorGranted(arbitrator, admin);
        vm.prank(admin);
        registry.grantArbitrator(arbitrator);

        vm.expectEmit(true, true, false, false);
        emit IArbitratorRegistry.ArbitratorRevoked(arbitrator, admin);
        vm.prank(admin);
        registry.revokeArbitrator(arbitrator);
    }
}
