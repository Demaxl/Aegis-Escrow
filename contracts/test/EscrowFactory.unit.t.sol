// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {ArbitratorRegistry} from "../src/ArbitratorRegistry.sol";
import {EscrowFactory} from "../src/EscrowFactory.sol";
import {EscrowTypes} from "../src/libraries/EscrowTypes.sol";
import {FeeLib} from "../src/libraries/FeeLib.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {ReentrantERC20} from "./mocks/ReentrantERC20.sol";

contract EscrowFactoryUnitTest is Test {
    EscrowFactory internal factory;
    ArbitratorRegistry internal registry;
    MockERC20 internal token;

    address internal admin = makeAddr("admin");
    address internal treasury = makeAddr("treasury");
    address internal buyer = makeAddr("buyer");
    address internal seller = makeAddr("seller");
    address internal arbitrator = makeAddr("arbitrator");
    address internal stranger = makeAddr("stranger");

    uint256 internal constant AMOUNT = 1 ether;
    uint256 internal constant PROTOCOL_FEE_BPS = 250;
    uint256 internal constant DISPUTE_FEE = 0.01 ether;

    function setUp() public {
        registry = new ArbitratorRegistry(admin);
        factory = new EscrowFactory(admin, treasury, PROTOCOL_FEE_BPS, DISPUTE_FEE);
        token = new MockERC20("Mock", "MOCK");

        vm.startPrank(admin);
        factory.setArbitratorRegistry(address(registry));
        registry.grantArbitrator(arbitrator);
        vm.stopPrank();

        token.mint(buyer, 100 ether);
        vm.deal(buyer, 100 ether);
        vm.deal(seller, 1 ether);
        vm.deal(arbitrator, 1 ether);
        vm.deal(stranger, 10 ether);
    }

    function _protocolFee() internal view returns (uint256) {
        return FeeLib.computeProtocolFee(AMOUNT, PROTOCOL_FEE_BPS);
    }

    function _createNativeEscrow(EscrowTypes.FeeModel feeModel) internal returns (uint256 id) {
        vm.prank(buyer);
        id = factory.createEscrow(seller, EscrowTypes.NATIVE_TOKEN, AMOUNT, bytes32("desc"), feeModel, 0);
    }

    function _createErc20Escrow(EscrowTypes.FeeModel feeModel) internal returns (uint256 id) {
        vm.prank(buyer);
        id = factory.createEscrow(seller, address(token), AMOUNT, bytes32("desc"), feeModel, 0);
    }

    function _fundNative(uint256 id, EscrowTypes.FeeModel feeModel) internal {
        uint256 required = FeeLib.fundingRequired(AMOUNT, _protocolFee(), feeModel);
        vm.prank(buyer);
        factory.fundEscrow{value: required}(id);
    }

    function _fundErc20(uint256 id, EscrowTypes.FeeModel feeModel) internal {
        uint256 required = FeeLib.fundingRequired(AMOUNT, _protocolFee(), feeModel);
        vm.startPrank(buyer);
        token.approve(address(factory), required);
        factory.fundEscrow(id);
        vm.stopPrank();
    }

    function _completeNativeHappyPath(EscrowTypes.FeeModel feeModel) internal returns (uint256 id) {
        id = _createNativeEscrow(feeModel);
        _fundNative(id, feeModel);
        vm.prank(seller);
        factory.acceptEscrow(id);
        vm.prank(seller);
        factory.markDelivered(id);
        vm.prank(buyer);
        factory.confirmReceipt(id);
    }

    function test_nativeBuyerPaysHappyPath() public {
        uint256 id = _completeNativeHappyPath(EscrowTypes.FeeModel.BUYER_PAYS);
        EscrowTypes.Escrow memory escrow = factory.getEscrow(id);
        assertEq(uint8(escrow.state), uint8(EscrowTypes.EscrowState.COMPLETED));

        (uint256 sellerAmount, uint256 protocolAmount) =
            FeeLib.settlement(AMOUNT, _protocolFee(), EscrowTypes.FeeModel.BUYER_PAYS);
        assertEq(factory.pendingWithdrawals(seller, EscrowTypes.NATIVE_TOKEN), sellerAmount);
        assertEq(factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN), protocolAmount);

        uint256 sellerBefore = seller.balance;
        vm.prank(seller);
        factory.withdraw(EscrowTypes.NATIVE_TOKEN);
        assertEq(seller.balance, sellerBefore + sellerAmount);
    }

    function test_nativeSellerPaysHappyPath() public {
        _completeNativeHappyPath(EscrowTypes.FeeModel.SELLER_PAYS);
        (uint256 sellerAmount, uint256 protocolAmount) =
            FeeLib.settlement(AMOUNT, _protocolFee(), EscrowTypes.FeeModel.SELLER_PAYS);
        assertEq(factory.pendingWithdrawals(seller, EscrowTypes.NATIVE_TOKEN), sellerAmount);
        assertEq(factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN), protocolAmount);
    }

    function test_nativeSharedHappyPath() public {
        _completeNativeHappyPath(EscrowTypes.FeeModel.SHARED);
        (uint256 sellerAmount, uint256 protocolAmount) =
            FeeLib.settlement(AMOUNT, _protocolFee(), EscrowTypes.FeeModel.SHARED);
        assertEq(factory.pendingWithdrawals(seller, EscrowTypes.NATIVE_TOKEN), sellerAmount);
        assertEq(factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN), protocolAmount);
    }

    function test_erc20BuyerPaysHappyPath() public {
        uint256 id = _createErc20Escrow(EscrowTypes.FeeModel.BUYER_PAYS);
        _fundErc20(id, EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(seller);
        factory.acceptEscrow(id);
        vm.prank(seller);
        factory.markDelivered(id);
        vm.prank(buyer);
        factory.confirmReceipt(id);

        (uint256 sellerAmount,) = FeeLib.settlement(AMOUNT, _protocolFee(), EscrowTypes.FeeModel.BUYER_PAYS);
        assertEq(factory.pendingWithdrawals(seller, address(token)), sellerAmount);

        uint256 sellerBefore = token.balanceOf(seller);
        vm.prank(seller);
        factory.withdraw(address(token));
        assertEq(token.balanceOf(seller), sellerBefore + sellerAmount);
    }

    function test_rejectRefundsBuyer() public {
        uint256 id = _createNativeEscrow(EscrowTypes.FeeModel.BUYER_PAYS);
        _fundNative(id, EscrowTypes.FeeModel.BUYER_PAYS);

        uint256 refund = FeeLib.refundAmount(AMOUNT, _protocolFee(), EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(seller);
        factory.rejectEscrow(id);

        assertEq(factory.pendingWithdrawals(buyer, EscrowTypes.NATIVE_TOKEN), refund);
        assertEq(uint8(factory.getEscrow(id).state), uint8(EscrowTypes.EscrowState.CANCELLED));
    }

    function test_cancelCreatedEscrow() public {
        uint256 id = _createNativeEscrow(EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(buyer);
        factory.cancelEscrow(id);
        assertEq(uint8(factory.getEscrow(id).state), uint8(EscrowTypes.EscrowState.CANCELLED));
    }

    function test_cancelFundedEscrowRefundsBuyer() public {
        uint256 id = _createNativeEscrow(EscrowTypes.FeeModel.SELLER_PAYS);
        _fundNative(id, EscrowTypes.FeeModel.SELLER_PAYS);

        uint256 refund = FeeLib.refundAmount(AMOUNT, _protocolFee(), EscrowTypes.FeeModel.SELLER_PAYS);
        vm.prank(buyer);
        factory.cancelEscrow(id);

        assertEq(factory.pendingWithdrawals(buyer, EscrowTypes.NATIVE_TOKEN), refund);
    }

    function test_disputeRefundBuyer() public {
        uint256 id = _createNativeEscrow(EscrowTypes.FeeModel.BUYER_PAYS);
        _fundNative(id, EscrowTypes.FeeModel.BUYER_PAYS);

        vm.prank(buyer);
        factory.raiseDispute{value: DISPUTE_FEE}(id);

        uint256 refund = FeeLib.refundAmount(AMOUNT, _protocolFee(), EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(arbitrator);
        factory.resolveDispute(id, EscrowTypes.Resolution.REFUND_BUYER, 0);

        assertEq(factory.pendingWithdrawals(buyer, EscrowTypes.NATIVE_TOKEN), refund);
        assertEq(factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN), DISPUTE_FEE);
    }

    function test_disputePaySeller() public {
        uint256 id = _createNativeEscrow(EscrowTypes.FeeModel.BUYER_PAYS);
        _fundNative(id, EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(seller);
        factory.acceptEscrow(id);

        vm.prank(seller);
        factory.raiseDispute{value: DISPUTE_FEE}(id);

        vm.prank(arbitrator);
        factory.resolveDispute(id, EscrowTypes.Resolution.PAY_SELLER, 0);

        (uint256 sellerAmount, uint256 protocolAmount) =
            FeeLib.settlement(AMOUNT, _protocolFee(), EscrowTypes.FeeModel.BUYER_PAYS);
        assertEq(factory.pendingWithdrawals(seller, EscrowTypes.NATIVE_TOKEN), sellerAmount);
        assertEq(factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN), protocolAmount + DISPUTE_FEE);
    }

    function test_disputeSplit() public {
        uint256 id = _createNativeEscrow(EscrowTypes.FeeModel.BUYER_PAYS);
        _fundNative(id, EscrowTypes.FeeModel.BUYER_PAYS);

        vm.prank(buyer);
        factory.raiseDispute{value: DISPUTE_FEE}(id);

        uint256 splitBps = 4000;
        vm.prank(arbitrator);
        factory.resolveDispute(id, EscrowTypes.Resolution.SPLIT, splitBps);

        (uint256 buyerAmount, uint256 sellerAmount, uint256 protocolAmount) =
            FeeLib.splitSettlement(AMOUNT, _protocolFee(), EscrowTypes.FeeModel.BUYER_PAYS, splitBps);

        assertEq(factory.pendingWithdrawals(buyer, EscrowTypes.NATIVE_TOKEN), buyerAmount);
        assertEq(factory.pendingWithdrawals(seller, EscrowTypes.NATIVE_TOKEN), sellerAmount);
        assertEq(factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN), protocolAmount + DISPUTE_FEE);
    }

    function test_pauseBlocksCreateAndFund() public {
        vm.prank(admin);
        factory.pause();

        vm.prank(buyer);
        vm.expectRevert();
        factory.createEscrow(
            seller, EscrowTypes.NATIVE_TOKEN, AMOUNT, bytes32("desc"), EscrowTypes.FeeModel.BUYER_PAYS, 0
        );

        vm.prank(admin);
        factory.unpause();

        uint256 id = _createNativeEscrow(EscrowTypes.FeeModel.BUYER_PAYS);

        vm.prank(admin);
        factory.pause();

        uint256 required = FeeLib.fundingRequired(AMOUNT, _protocolFee(), EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(buyer);
        vm.expectRevert();
        factory.fundEscrow{value: required}(id);
    }

    function test_adminConfig() public {
        address newTreasury = makeAddr("newTreasury");
        address newRegistry = address(new ArbitratorRegistry(admin));

        vm.startPrank(admin);
        factory.setTreasury(newTreasury);
        factory.setProtocolFeeBps(500);
        factory.setDisputeFee(0.02 ether);
        factory.setArbitratorRegistry(newRegistry);
        vm.stopPrank();

        assertEq(factory.treasury(), newTreasury);
        assertEq(factory.protocolFeeBps(), 500);
        assertEq(factory.disputeFee(), 0.02 ether);
        assertEq(address(factory.arbitratorRegistry()), newRegistry);
    }

    function test_withdrawFees() public {
        _completeNativeHappyPath(EscrowTypes.FeeModel.BUYER_PAYS);
        uint256 accrued = factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN);
        assertEq(accrued, _protocolFee());

        address feeRecipient = makeAddr("feeRecipient");
        uint256 recipientBefore = feeRecipient.balance;

        vm.prank(admin);
        factory.withdrawFees(EscrowTypes.NATIVE_TOKEN, feeRecipient, accrued);

        assertEq(feeRecipient.balance, recipientBefore + accrued);
        assertEq(factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN), 0);
    }

    function test_withdrawFeesPartialDecrementsLedger() public {
        _completeNativeHappyPath(EscrowTypes.FeeModel.BUYER_PAYS);
        uint256 accrued = factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN);
        uint256 sweep = accrued / 2;

        vm.prank(admin);
        factory.withdrawFees(EscrowTypes.NATIVE_TOKEN, treasury, sweep);

        assertEq(factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN), accrued - sweep);
    }

    function test_revert_withdrawFeesExceedsAccrued() public {
        // Seller funds remain in the contract balance after completion; the admin must not be able
        // to sweep more than the treasury has actually accrued.
        _completeNativeHappyPath(EscrowTypes.FeeModel.BUYER_PAYS);
        uint256 accrued = factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN);

        vm.prank(admin);
        vm.expectRevert(EscrowTypes.InsufficientFeeBalance.selector);
        factory.withdrawFees(EscrowTypes.NATIVE_TOKEN, treasury, accrued + 1);
    }

    function test_revert_withdrawFeesKeepsUserWithdrawalsSolvent() public {
        // After sweeping all accrued fees, the seller's pull-payment balance must still be honored.
        uint256 id = _completeNativeHappyPath(EscrowTypes.FeeModel.BUYER_PAYS);
        EscrowTypes.Escrow memory escrow = factory.getEscrow(id);
        assertEq(uint8(escrow.state), uint8(EscrowTypes.EscrowState.COMPLETED));

        uint256 accrued = factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN);
        (uint256 sellerAmount,) = FeeLib.settlement(AMOUNT, _protocolFee(), EscrowTypes.FeeModel.BUYER_PAYS);

        vm.prank(admin);
        factory.withdrawFees(EscrowTypes.NATIVE_TOKEN, treasury, accrued);

        uint256 sellerBefore = seller.balance;
        vm.prank(seller);
        factory.withdraw(EscrowTypes.NATIVE_TOKEN);
        assertEq(seller.balance, sellerBefore + sellerAmount);
    }

    function test_revert_withdrawFeesInvalidParams() public {
        _completeNativeHappyPath(EscrowTypes.FeeModel.BUYER_PAYS);

        vm.startPrank(admin);
        vm.expectRevert(EscrowTypes.InvalidAddress.selector);
        factory.withdrawFees(EscrowTypes.NATIVE_TOKEN, address(0), 1);

        vm.expectRevert(EscrowTypes.InvalidAmount.selector);
        factory.withdrawFees(EscrowTypes.NATIVE_TOKEN, treasury, 0);
        vm.stopPrank();
    }

    function test_revert_strangerCannotWithdrawFees() public {
        _completeNativeHappyPath(EscrowTypes.FeeModel.BUYER_PAYS);
        uint256 accrued = factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN);

        vm.prank(stranger);
        vm.expectRevert();
        factory.withdrawFees(EscrowTypes.NATIVE_TOKEN, stranger, accrued);
    }

    function test_reentrancyFundBlocked() public {
        ReentrantERC20 reentrantToken = new ReentrantERC20(factory);
        reentrantToken.mint(buyer, 100 ether);

        vm.prank(buyer);
        uint256 id = factory.createEscrow(
            seller, address(reentrantToken), AMOUNT, bytes32("desc"), EscrowTypes.FeeModel.BUYER_PAYS, 0
        );

        uint256 required = FeeLib.fundingRequired(AMOUNT, _protocolFee(), EscrowTypes.FeeModel.BUYER_PAYS);
        reentrantToken.setTarget(id);

        vm.startPrank(buyer);
        reentrantToken.approve(address(factory), required);
        vm.expectRevert();
        factory.fundEscrow(id);
        vm.stopPrank();
    }

    function test_revert_strangerCannotFund() public {
        uint256 id = _createNativeEscrow(EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(stranger);
        vm.expectRevert(EscrowTypes.Unauthorized.selector);
        factory.fundEscrow{value: 1 ether}(id);
    }

    function test_revert_strangerCannotAccept() public {
        uint256 id = _createNativeEscrow(EscrowTypes.FeeModel.BUYER_PAYS);
        _fundNative(id, EscrowTypes.FeeModel.BUYER_PAYS);

        vm.prank(stranger);
        vm.expectRevert(EscrowTypes.Unauthorized.selector);
        factory.acceptEscrow(id);
    }

    function test_revert_strangerCannotResolveDispute() public {
        uint256 id = _createNativeEscrow(EscrowTypes.FeeModel.BUYER_PAYS);
        _fundNative(id, EscrowTypes.FeeModel.BUYER_PAYS);

        vm.prank(buyer);
        factory.raiseDispute{value: DISPUTE_FEE}(id);

        vm.prank(stranger);
        vm.expectRevert(EscrowTypes.Unauthorized.selector);
        factory.resolveDispute(id, EscrowTypes.Resolution.REFUND_BUYER, 0);
    }

    function test_revert_invalidFundingValue() public {
        uint256 id = _createNativeEscrow(EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(buyer);
        vm.expectRevert(EscrowTypes.InvalidValue.selector);
        factory.fundEscrow{value: 1 wei}(id);
    }

    function test_revert_expiredEscrowFunding() public {
        vm.prank(buyer);
        uint256 id = factory.createEscrow(
            seller,
            EscrowTypes.NATIVE_TOKEN,
            AMOUNT,
            bytes32("desc"),
            EscrowTypes.FeeModel.BUYER_PAYS,
            block.timestamp + 1
        );

        vm.warp(block.timestamp + 2);
        vm.prank(buyer);
        vm.expectRevert(EscrowTypes.EscrowExpired.selector);
        factory.fundEscrow{value: 1 ether}(id);
    }

    function test_revert_invalidCreateParams() public {
        vm.startPrank(buyer);
        vm.expectRevert(EscrowTypes.InvalidAddress.selector);
        factory.createEscrow(
            address(0), EscrowTypes.NATIVE_TOKEN, AMOUNT, bytes32("desc"), EscrowTypes.FeeModel.BUYER_PAYS, 0
        );

        vm.expectRevert(EscrowTypes.InvalidAddress.selector);
        factory.createEscrow(
            buyer, EscrowTypes.NATIVE_TOKEN, AMOUNT, bytes32("desc"), EscrowTypes.FeeModel.BUYER_PAYS, 0
        );

        vm.expectRevert(EscrowTypes.InvalidAmount.selector);
        factory.createEscrow(seller, EscrowTypes.NATIVE_TOKEN, 0, bytes32("desc"), EscrowTypes.FeeModel.BUYER_PAYS, 0);
        vm.stopPrank();
    }
}
