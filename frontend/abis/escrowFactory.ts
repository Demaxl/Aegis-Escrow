// Human-readable ABI for the EscrowFactory contract (ethers v6 compatible).
// Covers only the surface consumed by the frontend MVP.
export const escrowFactoryAbi = [
  // Views
  'function nextId() view returns (uint256)',
  'function protocolFeeBps() view returns (uint256)',
  'function disputeFee() view returns (uint256)',
  'function treasury() view returns (address)',
  'function arbitratorRegistry() view returns (address)',
  'function pendingWithdrawals(address account, address token) view returns (uint256)',
  'function getEscrow(uint256 id) view returns (tuple(uint256 id, address buyer, address seller, address token, uint256 amount, uint256 protocolFee, uint256 disputeFee, uint8 state, uint256 createdAt, uint256 updatedAt, bool sellerAccepted, bool disputed, uint8 feeModel, bytes32 descriptionHash, uint256 expiry))',

  // Lifecycle
  'function createEscrow(address seller, address token, uint256 amount, bytes32 descriptionHash, uint8 feeModel, uint256 expiry) returns (uint256 id)',
  'function fundEscrow(uint256 id) payable',
  'function acceptEscrow(uint256 id)',
  'function rejectEscrow(uint256 id)',
  'function markDelivered(uint256 id)',
  'function confirmReceipt(uint256 id)',
  'function cancelEscrow(uint256 id)',
  'function raiseDispute(uint256 id) payable',
  'function resolveDispute(uint256 id, uint8 resolution, uint256 splitBps)',
  'function withdraw(address token)',

  // Events
  'event EscrowCreated(uint256 indexed id, address indexed buyer, address indexed seller, address token, uint256 amount, uint8 feeModel, bytes32 descriptionHash, uint256 expiry)',
  'event EscrowFunded(uint256 indexed id, address indexed buyer, uint256 fundedAmount)',
  'event EscrowAccepted(uint256 indexed id, address indexed seller)',
  'event EscrowRejected(uint256 indexed id, address indexed seller)',
  'event EscrowDelivered(uint256 indexed id, address indexed seller)',
  'event EscrowCompleted(uint256 indexed id, address indexed buyer)',
  'event EscrowCancelled(uint256 indexed id, address indexed cancelledBy)',
  'event DisputeRaised(uint256 indexed id, address indexed raisedBy, uint256 disputeFeePaid)',
  'event DisputeResolved(uint256 indexed id, address indexed arbitrator, uint8 resolution, uint256 splitBps)',
  'event Withdrawal(address indexed user, address indexed token, uint256 amount)',

  // Custom errors (so ethers can decode reverts)
  'error InvalidAddress()',
  'error InvalidAmount()',
  'error InvalidState()',
  'error Unauthorized()',
  'error InvalidFeeModel()',
  'error InvalidResolution()',
  'error InvalidSplitBps()',
  'error InvalidFeeBps()',
  'error InvalidValue()',
  'error TransferFailed()',
  'error EscrowExpired()',
  'error EscrowNotExpired()',
  'error ZeroWithdrawal()',
  'error InsufficientFeeBalance()',
] as const
