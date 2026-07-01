// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {EscrowTypes} from "./EscrowTypes.sol";

/// @title FeeLib
/// @notice Pure fee math for computing funding requirements, settlements, refunds, and dispute
///         splits across the supported fee models.
/// @dev All amounts are token base units. Basis-point math uses {BPS_DENOMINATOR}. For the SHARED
///      model, any rounding remainder is assigned to the seller's half so that buyer + seller +
///      protocol always reconciles to the funded amount.
library FeeLib {
    /// @notice Denominator for basis-point calculations (100% = 10000).
    uint256 public constant BPS_DENOMINATOR = 10_000;

    /// @notice Computes the protocol fee for an amount at a given basis-point rate.
    /// @param amount The principal amount.
    /// @param feeBps The fee rate in basis points.
    /// @return The protocol fee, rounded down.
    function computeProtocolFee(uint256 amount, uint256 feeBps) internal pure returns (uint256) {
        return (amount * feeBps) / BPS_DENOMINATOR;
    }

    /// @notice The buyer's portion of the protocol fee under the SHARED model (rounded down).
    /// @param protocolFee The total protocol fee.
    /// @return The buyer's fee share.
    function buyerFeeShare(uint256 protocolFee) internal pure returns (uint256) {
        return protocolFee / 2;
    }

    /// @notice The seller's portion of the protocol fee under the SHARED model (absorbs rounding).
    /// @param protocolFee The total protocol fee.
    /// @return The seller's fee share.
    function sellerFeeShare(uint256 protocolFee) internal pure returns (uint256) {
        return protocolFee - buyerFeeShare(protocolFee);
    }

    /// @notice Computes the total amount a buyer must deposit to fund an escrow.
    /// @param amount The principal escrow amount.
    /// @param protocolFee The protocol fee for the escrow.
    /// @param feeModel The fee model governing fee distribution.
    /// @return The required funding amount.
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

    /// @notice Computes payouts when an escrow completes successfully in favor of the seller.
    /// @param amount The principal escrow amount.
    /// @param protocolFee The protocol fee for the escrow.
    /// @param feeModel The fee model governing fee distribution.
    /// @return sellerAmount The amount payable to the seller.
    /// @return protocolAmount The amount payable to the treasury.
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

    /// @notice Computes the amount returned to a buyer when an escrow is refunded.
    /// @dev Equals {fundingRequired}, so the buyer recovers exactly what they deposited.
    /// @param amount The principal escrow amount.
    /// @param protocolFee The protocol fee for the escrow.
    /// @param feeModel The fee model governing fee distribution.
    /// @return The refund amount.
    function refundAmount(uint256 amount, uint256 protocolFee, EscrowTypes.FeeModel feeModel)
        internal
        pure
        returns (uint256)
    {
        return fundingRequired(amount, protocolFee, feeModel);
    }

    /// @notice Computes payouts for a SPLIT dispute resolution.
    /// @dev The principal is divided by `buyerShareBps`; the protocol fee is allocated according to
    ///      the fee model so that buyer + seller + protocol equals the funded amount.
    /// @param amount The principal escrow amount.
    /// @param protocolFee The protocol fee for the escrow.
    /// @param feeModel The fee model governing fee distribution.
    /// @param buyerShareBps The buyer's share of the principal in basis points.
    /// @return buyerAmount The amount payable to the buyer.
    /// @return sellerAmount The amount payable to the seller.
    /// @return protocolAmount The amount payable to the treasury.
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
