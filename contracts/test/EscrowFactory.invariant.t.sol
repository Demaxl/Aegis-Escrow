// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {StdInvariant} from "forge-std/StdInvariant.sol";
import {ArbitratorRegistry} from "../src/ArbitratorRegistry.sol";
import {EscrowFactory} from "../src/EscrowFactory.sol";
import {EscrowTypes} from "../src/libraries/EscrowTypes.sol";
import {FeeLib} from "../src/libraries/FeeLib.sol";
import {MockERC20} from "./mocks/MockERC20.sol";

contract EscrowFactoryHandler is Test {
    EscrowFactory public factory;
    ArbitratorRegistry public registry;
    MockERC20 public token;

    address public admin;
    address public treasury;
    address public buyer;
    address public seller;
    address public arbitrator;

    uint256 public ghost_pendingNative;
    uint256 public ghost_pendingErc20;

    constructor(
        EscrowFactory factory_,
        ArbitratorRegistry registry_,
        MockERC20 token_,
        address admin_,
        address treasury_,
        address buyer_,
        address seller_,
        address arbitrator_
    ) {
        factory = factory_;
        registry = registry_;
        token = token_;
        admin = admin_;
        treasury = treasury_;
        buyer = buyer_;
        seller = seller_;
        arbitrator = arbitrator_;
    }

    function createAndCompleteNative(uint256 amount, uint8 feeModelRaw) external {
        amount = bound(amount, 0.01 ether, 5 ether);
        EscrowTypes.FeeModel feeModel = EscrowTypes.FeeModel(bound(feeModelRaw, 0, 2));

        vm.startPrank(buyer);
        uint256 id = factory.createEscrow(seller, EscrowTypes.NATIVE_TOKEN, amount, bytes32("inv"), feeModel, 0);
        uint256 protocolFee = FeeLib.computeProtocolFee(amount, factory.protocolFeeBps());
        uint256 required = FeeLib.fundingRequired(amount, protocolFee, feeModel);
        factory.fundEscrow{value: required}(id);
        vm.stopPrank();

        vm.prank(seller);
        factory.acceptEscrow(id);
        vm.prank(seller);
        factory.markDelivered(id);
        vm.prank(buyer);
        factory.confirmReceipt(id);

        ghost_pendingNative += factory.pendingWithdrawals(seller, EscrowTypes.NATIVE_TOKEN);
        ghost_pendingNative += factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN);
    }

    function createAndCompleteErc20(uint256 amount, uint8 feeModelRaw) external {
        amount = bound(amount, 0.01 ether, 5 ether);
        EscrowTypes.FeeModel feeModel = EscrowTypes.FeeModel(bound(feeModelRaw, 0, 2));

        token.mint(buyer, amount * 2);
        uint256 protocolFee = FeeLib.computeProtocolFee(amount, factory.protocolFeeBps());
        uint256 required = FeeLib.fundingRequired(amount, protocolFee, feeModel);

        vm.startPrank(buyer);
        uint256 id = factory.createEscrow(seller, address(token), amount, bytes32("inv"), feeModel, 0);
        token.approve(address(factory), required);
        factory.fundEscrow(id);
        vm.stopPrank();

        vm.prank(seller);
        factory.acceptEscrow(id);
        vm.prank(seller);
        factory.markDelivered(id);
        vm.prank(buyer);
        factory.confirmReceipt(id);

        ghost_pendingErc20 += factory.pendingWithdrawals(seller, address(token));
        ghost_pendingErc20 += factory.pendingWithdrawals(treasury, address(token));
    }
}

contract EscrowFactoryInvariantTest is StdInvariant, Test {
    EscrowFactory internal factory;
    ArbitratorRegistry internal registry;
    MockERC20 internal token;
    EscrowFactoryHandler internal handler;

    address internal admin = makeAddr("admin");
    address internal treasury = makeAddr("treasury");
    address internal buyer = makeAddr("buyer");
    address internal seller = makeAddr("seller");
    address internal arbitrator = makeAddr("arbitrator");

    function setUp() public {
        registry = new ArbitratorRegistry(admin);
        factory = new EscrowFactory(admin, treasury, 250, 0.01 ether);
        token = new MockERC20("Mock", "MOCK");

        vm.startPrank(admin);
        factory.setArbitratorRegistry(address(registry));
        registry.grantArbitrator(arbitrator);
        vm.stopPrank();

        vm.deal(buyer, 1_000 ether);

        handler = new EscrowFactoryHandler(factory, registry, token, admin, treasury, buyer, seller, arbitrator);

        targetContract(address(handler));

        vm.deal(address(factory), 1_000 ether);
    }

    function invariant_balancesCoverPendingNative() public view {
        uint256 pending = factory.pendingWithdrawals(seller, EscrowTypes.NATIVE_TOKEN)
            + factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN)
            + factory.pendingWithdrawals(buyer, EscrowTypes.NATIVE_TOKEN);
        assertGe(address(factory).balance, pending);
    }

    function invariant_balancesCoverPendingErc20() public view {
        uint256 pending = factory.pendingWithdrawals(seller, address(token))
            + factory.pendingWithdrawals(treasury, address(token)) + factory.pendingWithdrawals(buyer, address(token));
        assertGe(token.balanceOf(address(factory)), pending);
    }
}
