// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title EscrowTypes
/// @notice Shared enums, the escrow data structure, and custom errors used across the escrow system.
library EscrowTypes {
    /// @notice Sentinel token address representing the native currency.
    address public constant NATIVE_TOKEN = address(0);

    /// @notice Lifecycle states an escrow can occupy.
    /// @dev NONE is the default for non-existent escrows; the remaining states follow the
    ///      transaction lifecycle from creation through completion, dispute, or cancellation.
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

    /// @notice Determines which party bears the protocol fee.
    /// @dev BUYER_PAYS adds the fee on top of the amount; SELLER_PAYS deducts it from the seller's
    ///      proceeds; SHARED splits the fee between buyer and seller.
    enum FeeModel {
        BUYER_PAYS,
        SELLER_PAYS,
        SHARED
    }

    /// @notice Possible outcomes an arbitrator can apply to a disputed escrow.
    enum Resolution {
        REFUND_BUYER,
        PAY_SELLER,
        SPLIT
    }

    /// @notice Full on-chain record of an escrow agreement.
    /// @param id Unique escrow identifier.
    /// @param buyer Account that created and funds the escrow.
    /// @param seller Account that receives funds on successful completion.
    /// @param token Payment token address (zero address for native currency).
    /// @param amount Principal escrow amount, excluding fees.
    /// @param protocolFee Protocol fee computed at creation time.
    /// @param disputeFee Dispute fee snapshot at creation time.
    /// @param state Current lifecycle state.
    /// @param createdAt Timestamp the escrow was created.
    /// @param updatedAt Timestamp of the last state change.
    /// @param sellerAccepted Whether the seller has accepted the escrow.
    /// @param disputed Whether a dispute has been raised.
    /// @param feeModel Fee model governing fee distribution.
    /// @param descriptionHash Hash of the off-chain order description.
    /// @param expiry Timestamp after which funding is rejected (0 means no expiry).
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

    /// @notice Thrown when a provided address is invalid (e.g. zero or self).
    error InvalidAddress();
    /// @notice Thrown when an amount is zero or otherwise invalid.
    error InvalidAmount();
    /// @notice Thrown when an action is attempted from an invalid escrow state or for a missing escrow.
    error InvalidState();
    /// @notice Thrown when the caller is not authorized to perform the action.
    error Unauthorized();
    /// @notice Thrown when an unrecognized fee model is supplied.
    error InvalidFeeModel();
    /// @notice Thrown when an unrecognized resolution is supplied.
    error InvalidResolution();
    /// @notice Thrown when a split basis-points value exceeds the allowed range.
    error InvalidSplitBps();
    /// @notice Thrown when a protocol fee basis-points value exceeds the allowed maximum.
    error InvalidFeeBps();
    /// @notice Thrown when the supplied native value does not match the expected amount.
    error InvalidValue();
    /// @notice Thrown when a native currency transfer fails.
    error TransferFailed();
    /// @notice Thrown when funding is attempted after the escrow has expired.
    error EscrowExpired();
    /// @notice Thrown when an expiry-dependent action is attempted before the escrow has expired.
    error EscrowNotExpired();
    /// @notice Thrown when a withdrawal is attempted with a zero balance.
    error ZeroWithdrawal();
    /// @notice Thrown when a fee withdrawal exceeds the treasury's accrued pull-payment balance.
    error InsufficientFeeBalance();
}
