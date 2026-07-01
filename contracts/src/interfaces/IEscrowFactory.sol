// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {EscrowTypes} from "../libraries/EscrowTypes.sol";

/// @title IEscrowFactory
/// @notice Interface for the escrow registry that manages the lifecycle of escrow agreements,
///         including funding, acceptance, delivery, disputes, and pull-payment withdrawals.
interface IEscrowFactory {
    /// @notice Emitted when a new escrow agreement is created.
    /// @param id The unique identifier of the escrow.
    /// @param buyer The buyer who created the escrow.
    /// @param seller The designated seller.
    /// @param token The payment token address (zero address for native currency).
    /// @param amount The principal escrow amount, excluding fees.
    /// @param feeModel The fee model applied to the escrow.
    /// @param descriptionHash Hash of the off-chain order description.
    /// @param expiry Timestamp after which funding is no longer allowed (0 means no expiry).
    event EscrowCreated(
        uint256 indexed id,
        address indexed buyer,
        address indexed seller,
        address token,
        uint256 amount,
        EscrowTypes.FeeModel feeModel,
        bytes32 descriptionHash,
        uint256 expiry
    );

    /// @notice Emitted when a buyer funds an escrow.
    /// @param id The escrow identifier.
    /// @param buyer The buyer who funded the escrow.
    /// @param fundedAmount The total amount transferred in, including any buyer-side fees.
    event EscrowFunded(uint256 indexed id, address indexed buyer, uint256 fundedAmount);

    /// @notice Emitted when a seller accepts a funded escrow.
    /// @param id The escrow identifier.
    /// @param seller The seller who accepted.
    event EscrowAccepted(uint256 indexed id, address indexed seller);

    /// @notice Emitted when a seller rejects a funded escrow.
    /// @param id The escrow identifier.
    /// @param seller The seller who rejected.
    event EscrowRejected(uint256 indexed id, address indexed seller);

    /// @notice Emitted when a seller marks an escrow as delivered.
    /// @param id The escrow identifier.
    /// @param seller The seller who marked delivery.
    event EscrowDelivered(uint256 indexed id, address indexed seller);

    /// @notice Emitted when a buyer confirms receipt and the escrow completes.
    /// @param id The escrow identifier.
    /// @param buyer The buyer who confirmed receipt.
    event EscrowCompleted(uint256 indexed id, address indexed buyer);

    /// @notice Emitted when an escrow is cancelled (by buyer cancellation or seller rejection).
    /// @param id The escrow identifier.
    /// @param cancelledBy The account that triggered the cancellation.
    event EscrowCancelled(uint256 indexed id, address indexed cancelledBy);

    /// @notice Emitted when a dispute is raised on an escrow.
    /// @param id The escrow identifier.
    /// @param raisedBy The buyer or seller who raised the dispute.
    /// @param disputeFeePaid The dispute fee paid by the raiser.
    event DisputeRaised(uint256 indexed id, address indexed raisedBy, uint256 disputeFeePaid);

    /// @notice Emitted when an arbitrator resolves a dispute.
    /// @param id The escrow identifier.
    /// @param arbitrator The arbitrator who resolved the dispute.
    /// @param resolution The resolution outcome applied.
    /// @param splitBps The buyer's share in basis points (only relevant for SPLIT resolutions).
    event DisputeResolved(
        uint256 indexed id, address indexed arbitrator, EscrowTypes.Resolution resolution, uint256 splitBps
    );

    /// @notice Emitted when a user withdraws their pending balance for a token.
    /// @param user The account that withdrew.
    /// @param token The token withdrawn (zero address for native currency).
    /// @param amount The amount withdrawn.
    event Withdrawal(address indexed user, address indexed token, uint256 amount);

    /// @notice Emitted when the protocol fee rate is updated.
    /// @param oldFeeBps The previous fee rate in basis points.
    /// @param newFeeBps The new fee rate in basis points.
    event ProtocolFeeUpdated(uint256 oldFeeBps, uint256 newFeeBps);

    /// @notice Emitted when the dispute fee is updated.
    /// @param oldFee The previous dispute fee.
    /// @param newFee The new dispute fee.
    event DisputeFeeUpdated(uint256 oldFee, uint256 newFee);

    /// @notice Emitted when the treasury address is updated.
    /// @param oldTreasury The previous treasury address.
    /// @param newTreasury The new treasury address.
    event TreasuryUpdated(address indexed oldTreasury, address indexed newTreasury);

    /// @notice Emitted when the arbitrator registry address is updated.
    /// @param oldRegistry The previous registry address.
    /// @param newRegistry The new registry address.
    event ArbitratorRegistryUpdated(address indexed oldRegistry, address indexed newRegistry);

    /// @notice Emitted when the admin withdraws accrued protocol fees from the treasury balance.
    /// @param token The token withdrawn (zero address for native currency).
    /// @param to The recipient of the fees.
    /// @param amount The amount withdrawn.
    event FeesWithdrawn(address indexed token, address indexed to, uint256 amount);

    /// @notice Creates a new escrow agreement in the CREATED state.
    /// @dev Callable by the buyer (msg.sender). Reverts when the contract is paused.
    /// @param seller The seller's address; must be non-zero and different from the buyer.
    /// @param token The payment token address (zero address for native currency).
    /// @param amount The principal escrow amount, excluding fees; must be greater than zero.
    /// @param descriptionHash Hash of the off-chain order description.
    /// @param feeModel The fee model to apply.
    /// @param expiry Timestamp after which funding is rejected (0 disables expiry).
    /// @return id The identifier of the newly created escrow.
    function createEscrow(
        address seller,
        address token,
        uint256 amount,
        bytes32 descriptionHash,
        EscrowTypes.FeeModel feeModel,
        uint256 expiry
    ) external returns (uint256 id);

    /// @notice Funds an escrow, transitioning it from CREATED to FUNDED.
    /// @dev Callable only by the buyer. For native escrows, `msg.value` must equal the required
    ///      funding amount; for ERC20 escrows, `msg.value` must be zero and tokens are pulled via
    ///      transferFrom. Reverts when paused or past the escrow expiry.
    /// @param id The escrow identifier.
    function fundEscrow(uint256 id) external payable;

    /// @notice Seller accepts a funded escrow, transitioning it from FUNDED to ACCEPTED.
    /// @param id The escrow identifier.
    function acceptEscrow(uint256 id) external;

    /// @notice Seller rejects a funded escrow, refunding the buyer and cancelling the escrow.
    /// @param id The escrow identifier.
    function rejectEscrow(uint256 id) external;

    /// @notice Seller marks an accepted escrow as delivered, transitioning it to DELIVERED.
    /// @param id The escrow identifier.
    function markDelivered(uint256 id) external;

    /// @notice Buyer confirms receipt of a delivered escrow, releasing funds to the seller and
    ///         protocol fees to the treasury, then completing the escrow.
    /// @param id The escrow identifier.
    function confirmReceipt(uint256 id) external;

    /// @notice Buyer cancels an escrow that is still CREATED or FUNDED, refunding any deposited funds.
    /// @param id The escrow identifier.
    function cancelEscrow(uint256 id) external;

    /// @notice Raises a dispute on an active escrow, payable with the configured dispute fee.
    /// @dev Callable by the buyer or seller while the escrow is FUNDED, ACCEPTED, or DELIVERED.
    ///      `msg.value` must equal the escrow's dispute fee.
    /// @param id The escrow identifier.
    function raiseDispute(uint256 id) external payable;

    /// @notice Resolves a disputed escrow according to the chosen resolution.
    /// @dev Callable only by a registered arbitrator while the escrow is DISPUTED.
    /// @param id The escrow identifier.
    /// @param resolution The resolution outcome to apply.
    /// @param splitBps The buyer's share in basis points; only used when `resolution` is SPLIT and
    ///        must not exceed 10000.
    function resolveDispute(uint256 id, EscrowTypes.Resolution resolution, uint256 splitBps) external;

    /// @notice Withdraws the caller's accumulated balance for a given token (pull-payment pattern).
    /// @param token The token to withdraw (zero address for native currency).
    function withdraw(address token) external;

    /// @notice Returns the full escrow record for a given identifier.
    /// @param id The escrow identifier.
    /// @return The escrow struct.
    function getEscrow(uint256 id) external view returns (EscrowTypes.Escrow memory);
}
