# Aegis Escrow

Decentralized escrow platform for secure peer-to-peer transactions with on-chain custody and off-chain dispute workflows.

## Architecture

```
┌──────────────────────────────┐
│          Frontend            │
│            Nuxt.js           │
│ Wallet Integration + UI/UX   │
└──────────────┬───────────────┘
               │ ethers.js
┌──────────────▼───────────────┐
│       Smart Contracts        │
│            Solidity          │
│            Foundry           │
│ Escrow + Roles + Payments    │
└──────────────┬───────────────┘
               │ WebSocket + REST API
┌──────────────▼───────────────┐
│         Django Backend       │
│ Disputes + Messaging + Auth  │
│ Django Channels + Postgres   │
└──────────────┬───────────────┘
               │
┌──────────────▼───────────────┐
│          PostgreSQL          │
│   Messages + Dispute Logs    │
└──────────────────────────────┘
```

## Quickstart

1. Copy environment variables:
   - `cp .env.example .env`
2. Start all services:
   - `docker compose up --build`

## Development

- Contracts:
  - `cd contracts && forge build && forge test`
  - See [contracts/README.md](contracts/README.md) for deployment and architecture details
- Frontend (Phase 2 MVP):
  - `cd frontend && npm install && npm run dev`
  - Lint / typecheck / test: `npm run lint`, `npm run typecheck`, `npm run test`
- Backend:
  - `cd backend && python -m venv .venv && source .venv/bin/activate && pip install -r requirements.txt && python manage.py runserver`

## Frontend MVP (Phase 2)

The Nuxt frontend provides wallet connection, escrow creation, a dashboard of
your escrows, and per-escrow status tracking with lifecycle actions.

### Configuration

The frontend reads these public env vars (see `.env.example`):

- `NUXT_PUBLIC_RPC_URL` - JSON-RPC endpoint (browser access to anvil is `http://127.0.0.1:8545`)
- `NUXT_PUBLIC_CHAIN_ID` - expected chain id (`31337` for anvil)
- `NUXT_PUBLIC_ESCROW_FACTORY_ADDRESS` / `NUXT_PUBLIC_ARBITRATOR_REGISTRY_ADDRESS` - deployed contract addresses (defaults match the deterministic local deployment)

### Local end-to-end flow

1. Start a local chain and deploy the contracts:
   - `anvil` (chain id `31337`)
   - `cd contracts && forge script script/Deploy.s.sol --rpc-url http://127.0.0.1:8545 --broadcast --private-key <anvil_key>`
2. Run the frontend: `cd frontend && npm run dev`
3. Connect MetaMask (injected wallet) to the local network and import anvil test keys for buyer, seller, and arbitrator accounts.
4. Exercise the lifecycle: create -> fund -> accept -> mark delivered -> confirm receipt -> withdraw. Disputes can be raised and resolved by an account granted the arbitrator role.

## Reference

- Product specification: `SPECS.md`
