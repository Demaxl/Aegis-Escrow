// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

library EscrowTypes {
    address public constant NATIVE_TOKEN = address(0);

    enum EscrowState {
        NONE,
        CREATED,
        FUNDED,
        ACCEPTED,
        DELIVERED,
        COMPLETED,
        DISPUTED,
        RESOLVED,
        CANCELLED
    }

    enum FeeModel {
        BUYER_PAYS,
        SELLER_PAYS,
        SHARED
    }

    enum Resolution {
        REFUND_BUYER,
        PAY_SELLER,
        SPLIT
    }

    struct Escrow {
        uint256 id;
        address buyer;
        address seller;
        address token;
        uint256 amount;
        uint256 protocolFee;
        uint256 disputeFee;
        EscrowState state;
        uint256 createdAt;
        uint256 updatedAt;
        bool sellerAccepted;
        bool disputed;
        FeeModel feeModel;
        bytes32 descriptionHash;
        uint256 expiry;
    }

    error InvalidAddress();
    error InvalidAmount();
    error InvalidState();
    error Unauthorized();
    error InvalidFeeModel();
    error InvalidResolution();
    error InvalidSplitBps();
    error InvalidFeeBps();
    error InvalidValue();
    error TransferFailed();
    error EscrowExpired();
    error EscrowNotExpired();
    error ZeroWithdrawal();
}
