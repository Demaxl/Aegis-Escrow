// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {EscrowTypes} from "../src/libraries/EscrowTypes.sol";
import {FeeLib} from "../src/libraries/FeeLib.sol";

contract EscrowFactoryFuzzTest is Test {
    function testFuzz_computeProtocolFee(uint256 amount, uint16 feeBps) public pure {
        feeBps = uint16(bound(feeBps, 0, FeeLib.BPS_DENOMINATOR));
        amount = bound(amount, 1, type(uint128).max);

        uint256 fee = FeeLib.computeProtocolFee(amount, feeBps);
        assertLe(fee, amount);
        assertEq(fee, (amount * feeBps) / FeeLib.BPS_DENOMINATOR);
    }

    function testFuzz_fundingSettlementConservation(uint256 amount, uint16 feeBps, uint8 feeModelRaw) public pure {
        amount = bound(amount, 1 ether, type(uint96).max);
        feeBps = uint16(bound(feeBps, 1, 1_000));
        EscrowTypes.FeeModel feeModel = EscrowTypes.FeeModel(bound(feeModelRaw, 0, 2));

        uint256 protocolFee = FeeLib.computeProtocolFee(amount, feeBps);
        uint256 funded = FeeLib.fundingRequired(amount, protocolFee, feeModel);
        (uint256 sellerAmount, uint256 protocolAmount) = FeeLib.settlement(amount, protocolFee, feeModel);

        if (feeModel == EscrowTypes.FeeModel.BUYER_PAYS) {
            assertEq(funded, amount + protocolFee);
            assertEq(sellerAmount + protocolAmount, funded);
        } else if (feeModel == EscrowTypes.FeeModel.SELLER_PAYS) {
            assertEq(funded, amount);
            assertEq(sellerAmount + protocolAmount, funded);
        } else {
            assertEq(funded, amount + FeeLib.buyerFeeShare(protocolFee));
            assertEq(sellerAmount + protocolAmount, funded);
        }
    }

    function testFuzz_splitConservation(uint256 amount, uint16 feeBps, uint8 feeModelRaw, uint16 splitBps) public pure {
        amount = bound(amount, 1 ether, type(uint96).max);
        feeBps = uint16(bound(feeBps, 1, 1_000));
        feeModelRaw = uint8(bound(feeModelRaw, 0, 2));
        splitBps = uint16(bound(splitBps, 0, FeeLib.BPS_DENOMINATOR));
        EscrowTypes.FeeModel feeModel = EscrowTypes.FeeModel(feeModelRaw);

        uint256 protocolFee = FeeLib.computeProtocolFee(amount, feeBps);
        (uint256 buyerAmount, uint256 sellerAmount, uint256 protocolAmount) =
            FeeLib.splitSettlement(amount, protocolFee, feeModel, splitBps);

        uint256 funded = FeeLib.fundingRequired(amount, protocolFee, feeModel);
        assertEq(buyerAmount + sellerAmount + protocolAmount, funded);
    }

    function testFuzz_refundMatchesFunding(uint256 amount, uint16 feeBps, uint8 feeModelRaw) public pure {
        amount = bound(amount, 1 ether, type(uint96).max);
        feeBps = uint16(bound(feeBps, 1, 1_000));
        EscrowTypes.FeeModel feeModel = EscrowTypes.FeeModel(bound(feeModelRaw, 0, 2));

        uint256 protocolFee = FeeLib.computeProtocolFee(amount, feeBps);
        assertEq(
            FeeLib.refundAmount(amount, protocolFee, feeModel), FeeLib.fundingRequired(amount, protocolFee, feeModel)
        );
    }
}
