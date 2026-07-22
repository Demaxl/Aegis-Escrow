// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {
    ReentrancyGuard
} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {
    SafeERC20
} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {IArbitratorRegistry} from "./interfaces/IArbitratorRegistry.sol";
import {IEscrowFactory} from "./interfaces/IEscrowFactory.sol";
import {EscrowTypes} from "./libraries/EscrowTypes.sol";
import {FeeLib} from "./libraries/FeeLib.sol";

/// @title EscrowFactory
/// @notice Single-registry escrow manager that custodies funds and drives the full escrow
///         lifecycle for native and ERC20 payments, including fees, disputes, and withdrawals.
/// @dev Funds are released using a pull-payment pattern via {pendingWithdrawals} and {withdraw}.
///      State-changing fund movements follow checks-effects-interactions and are guarded by
///      {ReentrancyGuard}. Creation and funding can be halted with {Pausable}.
contract EscrowFactory is
    AccessControl,
    ReentrancyGuard,
    Pausable,
    IEscrowFactory
{
    using SafeERC20 for IERC20;

    /// @notice Sentinel token address representing the native currency.
    address public constant NATIVE_TOKEN = EscrowTypes.NATIVE_TOKEN;

    /// @notice Maximum allowed protocol fee, expressed in basis points (10%).
    uint256 public constant MAX_PROTOCOL_FEE_BPS = 1_000;

    /// @notice Identifier assigned to the next escrow created.
    uint256 public nextId;

    /// @notice Current protocol fee rate in basis points.
    uint256 public protocolFeeBps;

    /// @notice Flat fee required to raise a dispute, paid in native currency.
    uint256 public disputeFee;

    /// @notice Address that accrues protocol and dispute fees.
    address public treasury;

    /// @notice Registry consulted to verify arbitrator permissions when resolving disputes.
    IArbitratorRegistry public arbitratorRegistry;

    /// @dev Escrow records keyed by identifier.
    mapping(uint256 => EscrowTypes.Escrow) private _escrows;

    /// @notice Withdrawable balances keyed by account then token (pull-payment ledger).
    mapping(address => mapping(address => uint256)) public pendingWithdrawals;

    /// @notice Deploys the factory with initial fee and treasury configuration.
    /// @param admin The account granted `DEFAULT_ADMIN_ROLE`; must be non-zero.
    /// @param treasury_ The treasury address that accrues fees; must be non-zero.
    /// @param protocolFeeBps_ The initial protocol fee in basis points; must not exceed {MAX_PROTOCOL_FEE_BPS}.
    /// @param disputeFee_ The initial flat dispute fee in native currency.
    constructor(
        address admin,
        address treasury_,
        uint256 protocolFeeBps_,
        uint256 disputeFee_
    ) {
        if (admin == address(0) || treasury_ == address(0)) {
            revert EscrowTypes.InvalidAddress();
        }
        if (protocolFeeBps_ > MAX_PROTOCOL_FEE_BPS) {
            revert EscrowTypes.InvalidFeeBps();
        }

        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        treasury = treasury_;
        protocolFeeBps = protocolFeeBps_;
        disputeFee = disputeFee_;
    }

    /// @inheritdoc IEscrowFactory
    function createEscrow(
        address seller,
        address token,
        uint256 amount,
        bytes32 descriptionHash,
        EscrowTypes.FeeModel feeModel,
        uint256 expiry
    ) external whenNotPaused returns (uint256 id) {
        if (seller == address(0) || seller == msg.sender) {
            revert EscrowTypes.InvalidAddress();
        }
        if (amount == 0) revert EscrowTypes.InvalidAmount();
        if (uint8(feeModel) > uint8(EscrowTypes.FeeModel.SHARED)) {
            revert EscrowTypes.InvalidFeeModel();
        }

        id = ++nextId;
        uint256 protocolFee = FeeLib.computeProtocolFee(amount, protocolFeeBps);

        _escrows[id] = EscrowTypes.Escrow({
            id: id,
            buyer: msg.sender,
            seller: seller,
            token: token,
            amount: amount,
            protocolFee: protocolFee,
            disputeFee: disputeFee,
            state: EscrowTypes.EscrowState.CREATED,
            createdAt: block.timestamp,
            updatedAt: block.timestamp,
            sellerAccepted: false,
            disputed: false,
            feeModel: feeModel,
            descriptionHash: descriptionHash,
            expiry: expiry
        });

        emit EscrowCreated(
            id,
            msg.sender,
            seller,
            token,
            amount,
            feeModel,
            descriptionHash,
            expiry
        );
    }

    /// @inheritdoc IEscrowFactory
    function fundEscrow(
        uint256 id
    ) external payable nonReentrant whenNotPaused {
        EscrowTypes.Escrow storage escrow = _requireEscrow(id);
        if (escrow.buyer != msg.sender) revert EscrowTypes.Unauthorized();
        if (escrow.state != EscrowTypes.EscrowState.CREATED) {
            revert EscrowTypes.InvalidState();
        }
        if (escrow.expiry != 0 && block.timestamp > escrow.expiry) {
            revert EscrowTypes.EscrowExpired();
        }

        EscrowTypes.FeeModel feeModel = escrow.feeModel;
        uint256 required = FeeLib.fundingRequired(
            escrow.amount,
            escrow.protocolFee,
            feeModel
        );

        if (escrow.token == NATIVE_TOKEN) {
            if (msg.value != required) revert EscrowTypes.InvalidValue();
        } else {
            if (msg.value != 0) revert EscrowTypes.InvalidValue();
            IERC20(escrow.token).safeTransferFrom(
                msg.sender,
                address(this),
                required
            );
        }

        escrow.state = EscrowTypes.EscrowState.FUNDED;
        escrow.updatedAt = block.timestamp;

        emit EscrowFunded(id, msg.sender, required);
    }

    /// @inheritdoc IEscrowFactory
    function acceptEscrow(uint256 id) external {
        EscrowTypes.Escrow storage escrow = _requireEscrow(id);
        if (escrow.seller != msg.sender) revert EscrowTypes.Unauthorized();
        if (escrow.state != EscrowTypes.EscrowState.FUNDED) {
            revert EscrowTypes.InvalidState();
        }

        escrow.state = EscrowTypes.EscrowState.ACCEPTED;
        escrow.sellerAccepted = true;
        escrow.updatedAt = block.timestamp;

        emit EscrowAccepted(id, msg.sender);
    }

    /// @inheritdoc IEscrowFactory
    function rejectEscrow(uint256 id) external nonReentrant {
        EscrowTypes.Escrow storage escrow = _requireEscrow(id);
        if (escrow.seller != msg.sender) revert EscrowTypes.Unauthorized();
        if (escrow.state != EscrowTypes.EscrowState.FUNDED) {
            revert EscrowTypes.InvalidState();
        }

        _refundBuyer(escrow);
        escrow.state = EscrowTypes.EscrowState.CANCELLED;
        escrow.updatedAt = block.timestamp;

        emit EscrowRejected(id, msg.sender);
        emit EscrowCancelled(id, msg.sender);
    }

    /// @inheritdoc IEscrowFactory
    function markDelivered(uint256 id) external {
        EscrowTypes.Escrow storage escrow = _requireEscrow(id);
        if (escrow.seller != msg.sender) revert EscrowTypes.Unauthorized();
        if (escrow.state != EscrowTypes.EscrowState.ACCEPTED) {
            revert EscrowTypes.InvalidState();
        }

        escrow.state = EscrowTypes.EscrowState.DELIVERED;
        escrow.updatedAt = block.timestamp;

        emit EscrowDelivered(id, msg.sender);
    }

    /// @inheritdoc IEscrowFactory
    function confirmReceipt(uint256 id) external nonReentrant {
        EscrowTypes.Escrow storage escrow = _requireEscrow(id);
        if (escrow.buyer != msg.sender) revert EscrowTypes.Unauthorized();
        if (escrow.state != EscrowTypes.EscrowState.DELIVERED) {
            revert EscrowTypes.InvalidState();
        }

        _settleToSeller(escrow);
        escrow.state = EscrowTypes.EscrowState.COMPLETED;
        escrow.updatedAt = block.timestamp;

        emit EscrowCompleted(id, msg.sender);
    }

    /// @inheritdoc IEscrowFactory
    function cancelEscrow(uint256 id) external nonReentrant {
        EscrowTypes.Escrow storage escrow = _requireEscrow(id);
        if (escrow.buyer != msg.sender) revert EscrowTypes.Unauthorized();
        if (
            escrow.state != EscrowTypes.EscrowState.CREATED &&
            escrow.state != EscrowTypes.EscrowState.FUNDED
        ) {
            revert EscrowTypes.InvalidState();
        }

        if (escrow.state == EscrowTypes.EscrowState.FUNDED) {
            _refundBuyer(escrow);
        }

        escrow.state = EscrowTypes.EscrowState.CANCELLED;
        escrow.updatedAt = block.timestamp;

        emit EscrowCancelled(id, msg.sender);
    }

    /// @inheritdoc IEscrowFactory
    function raiseDispute(uint256 id) external payable nonReentrant {
        EscrowTypes.Escrow storage escrow = _requireEscrow(id);
        if (msg.sender != escrow.buyer && msg.sender != escrow.seller) {
            revert EscrowTypes.Unauthorized();
        }
        if (
            escrow.state != EscrowTypes.EscrowState.FUNDED &&
            escrow.state != EscrowTypes.EscrowState.ACCEPTED &&
            escrow.state != EscrowTypes.EscrowState.DELIVERED
        ) revert EscrowTypes.InvalidState();
        if (msg.value != escrow.disputeFee) revert EscrowTypes.InvalidValue();

        _creditWithdrawal(treasury, NATIVE_TOKEN, escrow.disputeFee);

        escrow.state = EscrowTypes.EscrowState.DISPUTED;
        escrow.disputed = true;
        escrow.updatedAt = block.timestamp;

        emit DisputeRaised(id, msg.sender, escrow.disputeFee);
    }

    /// @inheritdoc IEscrowFactory
    function resolveDispute(
        uint256 id,
        EscrowTypes.Resolution resolution,
        uint256 splitBps
    ) external nonReentrant {
        EscrowTypes.Escrow storage escrow = _requireEscrow(id);
        if (!arbitratorRegistry.isArbitrator(msg.sender)) {
            revert EscrowTypes.Unauthorized();
        }
        if (escrow.state != EscrowTypes.EscrowState.DISPUTED) {
            revert EscrowTypes.InvalidState();
        }
        if (uint8(resolution) > uint8(EscrowTypes.Resolution.SPLIT)) {
            revert EscrowTypes.InvalidResolution();
        }
        if (
            resolution == EscrowTypes.Resolution.SPLIT &&
            splitBps > FeeLib.BPS_DENOMINATOR
        ) {
            revert EscrowTypes.InvalidSplitBps();
        }

        EscrowTypes.FeeModel feeModel = escrow.feeModel;

        if (resolution == EscrowTypes.Resolution.REFUND_BUYER) {
            _refundBuyer(escrow);
        } else if (resolution == EscrowTypes.Resolution.PAY_SELLER) {
            _settleToSeller(escrow);
        } else {
            (
                uint256 buyerAmount,
                uint256 sellerAmount,
                uint256 protocolAmount
            ) = FeeLib.splitSettlement(
                    escrow.amount,
                    escrow.protocolFee,
                    feeModel,
                    splitBps
                );
            _creditWithdrawal(escrow.buyer, escrow.token, buyerAmount);
            _creditWithdrawal(escrow.seller, escrow.token, sellerAmount);
            _creditWithdrawal(treasury, escrow.token, protocolAmount);
        }

        escrow.state = EscrowTypes.EscrowState.RESOLVED;
        escrow.updatedAt = block.timestamp;

        emit DisputeResolved(id, msg.sender, resolution, splitBps);
    }

    /// @inheritdoc IEscrowFactory
    function withdraw(address token) external nonReentrant {
        uint256 amount = pendingWithdrawals[msg.sender][token];
        if (amount == 0) revert EscrowTypes.ZeroWithdrawal();

        pendingWithdrawals[msg.sender][token] = 0;

        if (token == NATIVE_TOKEN) {
            (bool success, ) = msg.sender.call{value: amount}("");
            if (!success) revert EscrowTypes.TransferFailed();
        } else {
            IERC20(token).safeTransfer(msg.sender, amount);
        }

        emit Withdrawal(msg.sender, token, amount);
    }

    /// @notice Updates the protocol fee rate. Existing escrows retain the fee set at creation.
    /// @dev Restricted to admins. Reverts if `newFeeBps` exceeds {MAX_PROTOCOL_FEE_BPS}.
    /// @param newFeeBps The new protocol fee in basis points.
    function setProtocolFeeBps(
        uint256 newFeeBps
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (newFeeBps > MAX_PROTOCOL_FEE_BPS) {
            revert EscrowTypes.InvalidFeeBps();
        }
        uint256 oldFeeBps = protocolFeeBps;
        protocolFeeBps = newFeeBps;
        emit ProtocolFeeUpdated(oldFeeBps, newFeeBps);
    }

    /// @notice Updates the flat dispute fee applied to newly created escrows.
    /// @dev Restricted to admins. Existing escrows retain the dispute fee set at creation.
    /// @param newFee The new dispute fee in native currency.
    function setDisputeFee(
        uint256 newFee
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        uint256 oldFee = disputeFee;
        disputeFee = newFee;
        emit DisputeFeeUpdated(oldFee, newFee);
    }

    /// @notice Updates the treasury address that accrues fees.
    /// @dev Restricted to admins. Reverts if `newTreasury` is the zero address.
    /// @param newTreasury The new treasury address.
    function setTreasury(
        address newTreasury
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (newTreasury == address(0)) revert EscrowTypes.InvalidAddress();
        address oldTreasury = treasury;
        treasury = newTreasury;
        emit TreasuryUpdated(oldTreasury, newTreasury);
    }

    /// @notice Sets the arbitrator registry used to authorize dispute resolution.
    /// @dev Restricted to admins. Reverts if `registry` is the zero address.
    /// @param registry The new arbitrator registry address.
    function setArbitratorRegistry(
        address registry
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (registry == address(0)) revert EscrowTypes.InvalidAddress();
        address oldRegistry = address(arbitratorRegistry);
        arbitratorRegistry = IArbitratorRegistry(registry);
        emit ArbitratorRegistryUpdated(oldRegistry, registry);
    }

    /// @notice Sweeps accrued protocol/dispute fees from the treasury's pull-payment balance.
    /// @dev Restricted to admins. Decrements `pendingWithdrawals[treasury][token]` so the sweep can
    ///      only ever move funds the treasury has actually accrued, never principal owed to buyers or
    ///      sellers. Reverts if `to`
    ///      is the zero address, `amount` is zero, or `amount` exceeds the treasury's accrued balance.
    /// @param token The token to withdraw (zero address for native currency).
    /// @param to The recipient of the withdrawn fees.
    /// @param amount The amount to withdraw.
    function withdrawFees(
        address token,
        address to,
        uint256 amount
    ) external onlyRole(DEFAULT_ADMIN_ROLE) nonReentrant {
        if (to == address(0)) revert EscrowTypes.InvalidAddress();
        if (amount == 0) revert EscrowTypes.InvalidAmount();

        uint256 accrued = pendingWithdrawals[treasury][token];
        if (amount > accrued) revert EscrowTypes.InsufficientFeeBalance();
        pendingWithdrawals[treasury][token] = accrued - amount;

        if (token == NATIVE_TOKEN) {
            (bool success, ) = to.call{value: amount}("");
            if (!success) revert EscrowTypes.TransferFailed();
        } else {
            IERC20(token).safeTransfer(to, amount);
        }

        emit FeesWithdrawn(token, to, amount);
    }

    /// @notice Pauses escrow creation and funding as an emergency stop.
    /// @dev Restricted to admins.
    function pause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _pause();
    }

    /// @notice Resumes escrow creation and funding.
    /// @dev Restricted to admins.
    function unpause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _unpause();
    }

    /// @inheritdoc IEscrowFactory
    function getEscrow(
        uint256 id
    ) external view returns (EscrowTypes.Escrow memory) {
        return _escrows[id];
    }

    /// @dev Loads an escrow by id and reverts with {EscrowTypes.InvalidState} if it does not exist.
    /// @param id The escrow identifier.
    /// @return escrow Storage reference to the escrow record.
    function _requireEscrow(
        uint256 id
    ) internal view returns (EscrowTypes.Escrow storage escrow) {
        escrow = _escrows[id];
        if (escrow.buyer == address(0)) revert EscrowTypes.InvalidState();
    }

    /// @dev Credits the buyer's pull-payment balance with the full refund amount for the escrow.
    /// @param escrow Storage reference to the escrow being refunded.
    function _refundBuyer(EscrowTypes.Escrow storage escrow) internal {
        EscrowTypes.FeeModel feeModel = escrow.feeModel;
        uint256 refund = FeeLib.refundAmount(
            escrow.amount,
            escrow.protocolFee,
            feeModel
        );
        _creditWithdrawal(escrow.buyer, escrow.token, refund);
    }

    /// @dev Credits the seller and treasury pull-payment balances with the settlement amounts.
    /// @param escrow Storage reference to the escrow being settled.
    function _settleToSeller(EscrowTypes.Escrow storage escrow) internal {
        EscrowTypes.FeeModel feeModel = escrow.feeModel;
        (uint256 sellerAmount, uint256 protocolAmount) = FeeLib.settlement(
            escrow.amount,
            escrow.protocolFee,
            feeModel
        );
        _creditWithdrawal(escrow.seller, escrow.token, sellerAmount);
        _creditWithdrawal(treasury, escrow.token, protocolAmount);
    }

    /// @dev Adds `amount` to a user's withdrawable balance for `token`; no-op when `amount` is zero.
    /// @param user The account to credit.
    /// @param token The token to credit (zero address for native currency).
    /// @param amount The amount to credit.
    function _creditWithdrawal(
        address user,
        address token,
        uint256 amount
    ) internal {
        if (amount == 0) return;
        pendingWithdrawals[user][token] += amount;
    }

    /// @notice Accepts native currency transfers (e.g. funding inflows held by the contract).
    receive() external payable {}
}
