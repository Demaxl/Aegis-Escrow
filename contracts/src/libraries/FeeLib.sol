// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {EscrowTypes} from "./EscrowTypes.sol";

library FeeLib {
    uint256 public constant BPS_DENOMINATOR = 10_000;

    function computeProtocolFee(uint256 amount, uint256 feeBps) internal pure returns (uint256) {
        return (amount * feeBps) / BPS_DENOMINATOR;
    }

    function buyerFeeShare(uint256 protocolFee) internal pure returns (uint256) {
        return protocolFee / 2;
    }

    function sellerFeeShare(uint256 protocolFee) internal pure returns (uint256) {
        return protocolFee - buyerFeeShare(protocolFee);
    }

    function fundingRequired(uint256 amount, uint256 protocolFee, EscrowTypes.FeeModel feeModel)
        internal
        pure
        returns (uint256)
    {
        if (feeModel == EscrowTypes.FeeModel.BUYER_PAYS) {
            return amount + protocolFee;
        }
        if (feeModel == EscrowTypes.FeeModel.SELLER_PAYS) {
            return amount;
        }
        if (feeModel == EscrowTypes.FeeModel.SHARED) {
            return amount + buyerFeeShare(protocolFee);
        }
        revert EscrowTypes.InvalidFeeModel();
    }

    function settlement(uint256 amount, uint256 protocolFee, EscrowTypes.FeeModel feeModel)
        internal
        pure
        returns (uint256 sellerAmount, uint256 protocolAmount)
    {
        if (feeModel == EscrowTypes.FeeModel.BUYER_PAYS) {
            return (amount, protocolFee);
        }
        if (feeModel == EscrowTypes.FeeModel.SELLER_PAYS) {
            return (amount - protocolFee, protocolFee);
        }
        if (feeModel == EscrowTypes.FeeModel.SHARED) {
            return (amount - sellerFeeShare(protocolFee), protocolFee);
        }
        revert EscrowTypes.InvalidFeeModel();
    }

    function refundAmount(uint256 amount, uint256 protocolFee, EscrowTypes.FeeModel feeModel)
        internal
        pure
        returns (uint256)
    {
        return fundingRequired(amount, protocolFee, feeModel);
    }

    function splitSettlement(uint256 amount, uint256 protocolFee, EscrowTypes.FeeModel feeModel, uint256 buyerShareBps)
        internal
        pure
        returns (uint256 buyerAmount, uint256 sellerAmount, uint256 protocolAmount)
    {
        uint256 buyerPrincipal = (amount * buyerShareBps) / BPS_DENOMINATOR;
        uint256 sellerPrincipal = amount - buyerPrincipal;

        if (feeModel == EscrowTypes.FeeModel.BUYER_PAYS) {
            return (buyerPrincipal, sellerPrincipal, protocolFee);
        }

        if (feeModel == EscrowTypes.FeeModel.SELLER_PAYS) {
            protocolAmount = (protocolFee * sellerPrincipal) / amount;
            return (buyerPrincipal, sellerPrincipal - protocolAmount, protocolAmount);
        }

        if (feeModel == EscrowTypes.FeeModel.SHARED) {
            uint256 sellerFee = sellerFeeShare(protocolFee);
            uint256 sellerFeePortion = (sellerFee * sellerPrincipal) / amount;
            buyerAmount = buyerPrincipal;
            sellerAmount = sellerPrincipal - sellerFeePortion;
            protocolAmount = buyerFeeShare(protocolFee) + sellerFeePortion;
            return (buyerAmount, sellerAmount, protocolAmount);
        }

        revert EscrowTypes.InvalidFeeModel();
    }
}
