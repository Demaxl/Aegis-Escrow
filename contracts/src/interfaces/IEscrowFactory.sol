// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {EscrowTypes} from "../libraries/EscrowTypes.sol";

interface IEscrowFactory {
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
    event EscrowFunded(uint256 indexed id, address indexed buyer, uint256 fundedAmount);
    event EscrowAccepted(uint256 indexed id, address indexed seller);
    event EscrowRejected(uint256 indexed id, address indexed seller);
    event EscrowDelivered(uint256 indexed id, address indexed seller);
    event EscrowCompleted(uint256 indexed id, address indexed buyer);
    event EscrowCancelled(uint256 indexed id, address indexed cancelledBy);
    event DisputeRaised(uint256 indexed id, address indexed raisedBy, uint256 disputeFeePaid);
    event DisputeResolved(
        uint256 indexed id, address indexed arbitrator, EscrowTypes.Resolution resolution, uint256 splitBps
    );
    event Withdrawal(address indexed user, address indexed token, uint256 amount);
    event ProtocolFeeUpdated(uint256 oldFeeBps, uint256 newFeeBps);
    event DisputeFeeUpdated(uint256 oldFee, uint256 newFee);
    event TreasuryUpdated(address indexed oldTreasury, address indexed newTreasury);
    event ArbitratorRegistryUpdated(address indexed oldRegistry, address indexed newRegistry);
    event FeesWithdrawn(address indexed token, address indexed to, uint256 amount);

    function createEscrow(
        address seller,
        address token,
        uint256 amount,
        bytes32 descriptionHash,
        EscrowTypes.FeeModel feeModel,
        uint256 expiry
    ) external returns (uint256 id);

    function fundEscrow(uint256 id) external payable;
    function acceptEscrow(uint256 id) external;
    function rejectEscrow(uint256 id) external;
    function markDelivered(uint256 id) external;
    function confirmReceipt(uint256 id) external;
    function cancelEscrow(uint256 id) external;
    function raiseDispute(uint256 id) external payable;
    function resolveDispute(uint256 id, EscrowTypes.Resolution resolution, uint256 splitBps) external;
    function withdraw(address token) external;
    function getEscrow(uint256 id) external view returns (EscrowTypes.Escrow memory);
}
