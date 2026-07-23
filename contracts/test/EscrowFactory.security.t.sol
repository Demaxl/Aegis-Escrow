// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {ArbitratorRegistry} from "../src/ArbitratorRegistry.sol";
import {EscrowFactory} from "../src/EscrowFactory.sol";
import {EscrowTypes} from "../src/libraries/EscrowTypes.sol";
import {FeeLib} from "../src/libraries/FeeLib.sol";
import {ReentrantAttacker} from "./mocks/ReentrantAttacker.sol";

/// @notice Phase 5 security-focused coverage: reentrancy, access control, pause scope,
///         fee snapshots, and dispute split edge cases.
contract EscrowFactorySecurityTest is Test {
    EscrowFactory internal factory;
    ArbitratorRegistry internal registry;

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

        vm.startPrank(admin);
        factory.setArbitratorRegistry(address(registry));
        registry.grantArbitrator(arbitrator);
        vm.stopPrank();

        vm.deal(buyer, 100 ether);
        vm.deal(seller, 1 ether);
        vm.deal(arbitrator, 1 ether);
        vm.deal(stranger, 10 ether);
    }

    function _protocolFee() internal pure returns (uint256) {
        return FeeLib.computeProtocolFee(AMOUNT, PROTOCOL_FEE_BPS);
    }

    function _createAndFund(EscrowTypes.FeeModel feeModel) internal returns (uint256 id) {
        vm.prank(buyer);
        id = factory.createEscrow(seller, EscrowTypes.NATIVE_TOKEN, AMOUNT, bytes32("desc"), feeModel, 0);
        uint256 required = FeeLib.fundingRequired(AMOUNT, _protocolFee(), feeModel);
        vm.prank(buyer);
        factory.fundEscrow{value: required}(id);
    }

    function _completeHappyPath(EscrowTypes.FeeModel feeModel) internal returns (uint256 id) {
        id = _createAndFund(feeModel);
        vm.prank(seller);
        factory.acceptEscrow(id);
        vm.prank(seller);
        factory.markDelivered(id);
        vm.prank(buyer);
        factory.confirmReceipt(id);
    }

    // --- Reentrancy ---

    function test_reentrancyWithdrawBlocked() public {
        ReentrantAttacker attacker = new ReentrantAttacker(factory);

        vm.prank(buyer);
        uint256 id = factory.createEscrow(
            address(attacker), EscrowTypes.NATIVE_TOKEN, AMOUNT, bytes32("atk"), EscrowTypes.FeeModel.BUYER_PAYS, 0
        );
        uint256 required = FeeLib.fundingRequired(AMOUNT, _protocolFee(), EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(buyer);
        factory.fundEscrow{value: required}(id);
        vm.prank(address(attacker));
        factory.acceptEscrow(id);
        vm.prank(address(attacker));
        factory.markDelivered(id);
        vm.prank(buyer);
        factory.confirmReceipt(id);

        assertGt(factory.pendingWithdrawals(address(attacker), EscrowTypes.NATIVE_TOKEN), 0);

        vm.expectRevert();
        attacker.attackWithdraw(EscrowTypes.NATIVE_TOKEN);
    }

    function test_reentrancyWithdrawFeesBlocked() public {
        _completeHappyPath(EscrowTypes.FeeModel.BUYER_PAYS);
        uint256 accrued = factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN);
        assertGt(accrued, 0);

        ReentrantAttacker attacker = new ReentrantAttacker(factory);
        bytes32 adminRole = factory.DEFAULT_ADMIN_ROLE();
        vm.prank(admin);
        factory.grantRole(adminRole, address(attacker));

        vm.expectRevert();
        attacker.attackWithdrawFees(EscrowTypes.NATIVE_TOKEN, address(attacker), accrued);
    }

    // --- Access control ---

    function test_revert_strangerCannotReject() public {
        uint256 id = _createAndFund(EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(stranger);
        vm.expectRevert(EscrowTypes.Unauthorized.selector);
        factory.rejectEscrow(id);
    }

    function test_revert_strangerCannotCancel() public {
        uint256 id = _createAndFund(EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(stranger);
        vm.expectRevert(EscrowTypes.Unauthorized.selector);
        factory.cancelEscrow(id);
    }

    function test_revert_strangerCannotMarkDelivered() public {
        uint256 id = _createAndFund(EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(seller);
        factory.acceptEscrow(id);

        vm.prank(stranger);
        vm.expectRevert(EscrowTypes.Unauthorized.selector);
        factory.markDelivered(id);
    }

    function test_revert_strangerCannotConfirmReceipt() public {
        uint256 id = _createAndFund(EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(seller);
        factory.acceptEscrow(id);
        vm.prank(seller);
        factory.markDelivered(id);

        vm.prank(stranger);
        vm.expectRevert(EscrowTypes.Unauthorized.selector);
        factory.confirmReceipt(id);
    }

    function test_revert_strangerCannotRaiseDispute() public {
        uint256 id = _createAndFund(EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(stranger);
        vm.expectRevert(EscrowTypes.Unauthorized.selector);
        factory.raiseDispute{value: DISPUTE_FEE}(id);
    }

    function test_revert_strangerCannotPause() public {
        vm.prank(stranger);
        vm.expectRevert();
        factory.pause();
    }

    function test_revert_strangerCannotUnpause() public {
        vm.prank(admin);
        factory.pause();

        vm.prank(stranger);
        vm.expectRevert();
        factory.unpause();
    }

    function test_revert_strangerCannotSetConfig() public {
        vm.startPrank(stranger);
        vm.expectRevert();
        factory.setProtocolFeeBps(100);
        vm.expectRevert();
        factory.setDisputeFee(1);
        vm.expectRevert();
        factory.setTreasury(stranger);
        vm.expectRevert();
        factory.setArbitratorRegistry(address(registry));
        vm.stopPrank();
    }

    function test_revert_revokedArbitratorCannotResolve() public {
        uint256 id = _createAndFund(EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(buyer);
        factory.raiseDispute{value: DISPUTE_FEE}(id);

        vm.prank(admin);
        registry.revokeArbitrator(arbitrator);

        vm.prank(arbitrator);
        vm.expectRevert(EscrowTypes.Unauthorized.selector);
        factory.resolveDispute(id, EscrowTypes.Resolution.REFUND_BUYER, 0);
    }

    function test_revert_nonAdminCannotRevokeArbitrator() public {
        vm.prank(stranger);
        vm.expectRevert();
        registry.revokeArbitrator(arbitrator);
    }

    // --- Pause scope ---

    function test_pauseAllowsPostFundLifecycle() public {
        uint256 id = _createAndFund(EscrowTypes.FeeModel.BUYER_PAYS);

        vm.prank(admin);
        factory.pause();

        vm.prank(seller);
        factory.acceptEscrow(id);
        vm.prank(seller);
        factory.markDelivered(id);
        vm.prank(buyer);
        factory.confirmReceipt(id);

        (uint256 sellerAmount,) = FeeLib.settlement(AMOUNT, _protocolFee(), EscrowTypes.FeeModel.BUYER_PAYS);
        assertEq(factory.pendingWithdrawals(seller, EscrowTypes.NATIVE_TOKEN), sellerAmount);

        uint256 sellerBefore = seller.balance;
        vm.prank(seller);
        factory.withdraw(EscrowTypes.NATIVE_TOKEN);
        assertEq(seller.balance, sellerBefore + sellerAmount);
    }

    function test_pauseAllowsDisputeAndResolve() public {
        uint256 id = _createAndFund(EscrowTypes.FeeModel.BUYER_PAYS);

        vm.prank(admin);
        factory.pause();

        vm.prank(buyer);
        factory.raiseDispute{value: DISPUTE_FEE}(id);
        vm.prank(arbitrator);
        factory.resolveDispute(id, EscrowTypes.Resolution.REFUND_BUYER, 0);

        assertEq(uint8(factory.getEscrow(id).state), uint8(EscrowTypes.EscrowState.RESOLVED));
    }

    // --- Fee snapshots ---

    function test_feeSnapshotIgnoresLaterConfigChanges() public {
        uint256 id = _createAndFund(EscrowTypes.FeeModel.BUYER_PAYS);
        EscrowTypes.Escrow memory before = factory.getEscrow(id);

        vm.startPrank(admin);
        factory.setProtocolFeeBps(500);
        factory.setDisputeFee(0.05 ether);
        vm.stopPrank();

        EscrowTypes.Escrow memory afterCfg = factory.getEscrow(id);
        assertEq(afterCfg.protocolFee, before.protocolFee);
        assertEq(afterCfg.disputeFee, before.disputeFee);

        // Dispute still uses creation-time dispute fee.
        vm.prank(buyer);
        factory.raiseDispute{value: before.disputeFee}(id);
        assertEq(uint8(factory.getEscrow(id).state), uint8(EscrowTypes.EscrowState.DISPUTED));
    }

    function test_setTreasuryKeepsOldTreasuryAccruedBalance() public {
        _completeHappyPath(EscrowTypes.FeeModel.BUYER_PAYS);
        uint256 accrued = factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN);
        assertGt(accrued, 0);

        address newTreasury = makeAddr("newTreasury");
        vm.prank(admin);
        factory.setTreasury(newTreasury);

        assertEq(factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN), accrued);
        assertEq(factory.pendingWithdrawals(newTreasury, EscrowTypes.NATIVE_TOKEN), 0);

        // withdrawFees reads current treasury — old balance is stranded until treasury is switched back
        // or withdrawn via the old treasury EOA's withdraw().
        vm.prank(treasury);
        uint256 before = treasury.balance;
        factory.withdraw(EscrowTypes.NATIVE_TOKEN);
        assertEq(treasury.balance, before + accrued);
    }

    function test_revert_setProtocolFeeBpsAboveMax() public {
        uint256 aboveMax = 1_001;
        vm.prank(admin);
        vm.expectRevert(EscrowTypes.InvalidFeeBps.selector);
        factory.setProtocolFeeBps(aboveMax);
    }

    // --- Dispute splits ---

    function test_disputeSplitSellerPays() public {
        uint256 id = _createAndFund(EscrowTypes.FeeModel.SELLER_PAYS);
        vm.prank(buyer);
        factory.raiseDispute{value: DISPUTE_FEE}(id);

        uint256 splitBps = 3000;
        vm.prank(arbitrator);
        factory.resolveDispute(id, EscrowTypes.Resolution.SPLIT, splitBps);

        (uint256 buyerAmount, uint256 sellerAmount, uint256 protocolAmount) =
            FeeLib.splitSettlement(AMOUNT, _protocolFee(), EscrowTypes.FeeModel.SELLER_PAYS, splitBps);

        assertEq(factory.pendingWithdrawals(buyer, EscrowTypes.NATIVE_TOKEN), buyerAmount);
        assertEq(factory.pendingWithdrawals(seller, EscrowTypes.NATIVE_TOKEN), sellerAmount);
        assertEq(factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN), protocolAmount + DISPUTE_FEE);
    }

    function test_disputeSplitShared() public {
        uint256 id = _createAndFund(EscrowTypes.FeeModel.SHARED);
        vm.prank(buyer);
        factory.raiseDispute{value: DISPUTE_FEE}(id);

        uint256 splitBps = 5500;
        vm.prank(arbitrator);
        factory.resolveDispute(id, EscrowTypes.Resolution.SPLIT, splitBps);

        (uint256 buyerAmount, uint256 sellerAmount, uint256 protocolAmount) =
            FeeLib.splitSettlement(AMOUNT, _protocolFee(), EscrowTypes.FeeModel.SHARED, splitBps);

        assertEq(factory.pendingWithdrawals(buyer, EscrowTypes.NATIVE_TOKEN), buyerAmount);
        assertEq(factory.pendingWithdrawals(seller, EscrowTypes.NATIVE_TOKEN), sellerAmount);
        assertEq(factory.pendingWithdrawals(treasury, EscrowTypes.NATIVE_TOKEN), protocolAmount + DISPUTE_FEE);
    }

    function test_revert_invalidSplitBps() public {
        uint256 id = _createAndFund(EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(buyer);
        factory.raiseDispute{value: DISPUTE_FEE}(id);

        vm.prank(arbitrator);
        vm.expectRevert(EscrowTypes.InvalidSplitBps.selector);
        factory.resolveDispute(id, EscrowTypes.Resolution.SPLIT, FeeLib.BPS_DENOMINATOR + 1);
    }

    function test_splitEdgeBpsZeroAndFull() public {
        uint256 idZero = _createAndFund(EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(buyer);
        factory.raiseDispute{value: DISPUTE_FEE}(idZero);
        vm.prank(arbitrator);
        factory.resolveDispute(idZero, EscrowTypes.Resolution.SPLIT, 0);

        (uint256 buyer0, uint256 seller0,) =
            FeeLib.splitSettlement(AMOUNT, _protocolFee(), EscrowTypes.FeeModel.BUYER_PAYS, 0);
        assertEq(factory.pendingWithdrawals(buyer, EscrowTypes.NATIVE_TOKEN), buyer0);
        assertEq(factory.pendingWithdrawals(seller, EscrowTypes.NATIVE_TOKEN), seller0);
        assertEq(buyer0, 0);

        // Reset buyer/seller pending by withdrawing so the next escrow assertions stay clean.
        vm.prank(seller);
        factory.withdraw(EscrowTypes.NATIVE_TOKEN);

        uint256 idFull = _createAndFund(EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(buyer);
        factory.raiseDispute{value: DISPUTE_FEE}(idFull);
        vm.prank(arbitrator);
        factory.resolveDispute(idFull, EscrowTypes.Resolution.SPLIT, FeeLib.BPS_DENOMINATOR);

        (uint256 buyerFull, uint256 sellerFull,) =
            FeeLib.splitSettlement(AMOUNT, _protocolFee(), EscrowTypes.FeeModel.BUYER_PAYS, FeeLib.BPS_DENOMINATOR);
        assertEq(factory.pendingWithdrawals(buyer, EscrowTypes.NATIVE_TOKEN), buyerFull);
        assertEq(factory.pendingWithdrawals(seller, EscrowTypes.NATIVE_TOKEN), sellerFull);
        assertEq(sellerFull, 0);
    }

    function test_revert_doubleRaiseDispute() public {
        uint256 id = _createAndFund(EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(buyer);
        factory.raiseDispute{value: DISPUTE_FEE}(id);

        vm.prank(seller);
        vm.expectRevert(EscrowTypes.InvalidState.selector);
        factory.raiseDispute{value: DISPUTE_FEE}(id);
    }

    function test_revert_resolveWhenNotDisputed() public {
        uint256 id = _createAndFund(EscrowTypes.FeeModel.BUYER_PAYS);
        vm.prank(arbitrator);
        vm.expectRevert(EscrowTypes.InvalidState.selector);
        factory.resolveDispute(id, EscrowTypes.Resolution.REFUND_BUYER, 0);
    }

    function test_revert_zeroWithdrawal() public {
        vm.prank(stranger);
        vm.expectRevert(EscrowTypes.ZeroWithdrawal.selector);
        factory.withdraw(EscrowTypes.NATIVE_TOKEN);
    }
}
