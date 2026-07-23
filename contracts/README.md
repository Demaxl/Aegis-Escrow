# Aegis Escrow — Smart Contracts

Foundry project for the Aegis Escrow protocol (Phase 1).

## Contracts

| Contract | Description |
|----------|-------------|
| `EscrowFactory.sol` | Single-registry escrow manager: lifecycle, funding (native + ERC20), fees, disputes, pull payments |
| `ArbitratorRegistry.sol` | AccessControl-based arbitrator role management |
| `libraries/EscrowTypes.sol` | Shared enums, struct, errors |
| `libraries/FeeLib.sol` | Fee calculation (BUYER_PAYS, SELLER_PAYS, SHARED) |

## Development

```bash
forge build
forge test -vvv
forge coverage --report summary

# Phase 5 security suite (reentrancy, access control, pause, fee snapshots, splits)
forge test --match-contract EscrowFactorySecurityTest -vvv
```

## Deployment

Set environment variables (see root `.env.example`), start a local node, then deploy:

```bash
anvil
# in another terminal
export DEPLOYER_ADDRESS=0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266
export TREASURY=0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266
export PROTOCOL_FEE_BPS=250
export DISPUTE_FEE=10000000000000000

forge script script/Deploy.s.sol:Deploy \
  --rpc-url http://127.0.0.1:8545 \
  --broadcast \
  --sender 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266 \
  --unlocked
```

Deploys `ArbitratorRegistry` then `EscrowFactory`, wiring the registry on the factory.

## Escrow Lifecycle

```
CREATED → FUNDED → ACCEPTED → DELIVERED → COMPLETED
                ↘ DISPUTED → RESOLVED
         CANCELLED (buyer cancel / seller reject)
```

## Security

- OpenZeppelin: `AccessControl`, `ReentrancyGuard`, `Pausable`, `SafeERC20`
- Pull-payment pattern for withdrawals
- CEI ordering on fund-moving functions
- Custom errors for gas-efficient reverts
- Phase 5 suite: `test/EscrowFactory.security.t.sol` (withdraw/withdrawFees reentrancy, access matrix, pause scope, fee snapshots, dispute splits)
- See [docs/SECURITY_CHECKLIST.md](../docs/SECURITY_CHECKLIST.md) for the full checklist
