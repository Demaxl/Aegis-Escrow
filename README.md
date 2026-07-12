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

## Frontend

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

## Backend

The Django backend provides wallet-based authentication and will host off-chain
dispute communication (WebSockets via Django Channels). It is non-custodial:
funds live entirely in the smart contracts; escrow state is read on-chain by the
frontend.

### Authentication (Sign-In With Ethereum + JWT)

Login uses the EIP-4361 (SIWE) challenge/response flow, exchanging a signed
message for a JWT pair:

1. `POST /api/auth/nonce/` with `{ "wallet_address": "0x..." }` -> returns a
   single-use `nonce` (5 min TTL) plus the fields needed to build the SIWE message.
2. The client builds an EIP-4361 message with that nonce and signs it with the wallet.
3. `POST /api/auth/verify/` with `{ "message", "signature" }` -> verifies the
   signature and nonce, upserts the user, and returns `{ access, refresh, user }`.
4. `POST /api/auth/refresh/` with `{ "refresh" }` -> returns a new access token.
5. `GET /api/auth/me/` (Bearer access token) -> returns the current user.

### Running the backend locally

```bash
docker compose up -d postgres redis          # dependencies
cd backend
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
# point at the host-mapped postgres (compose maps 5432 -> 5433)
export DATABASE_URL=postgresql://aegis:aegis_dev_password@localhost:5433/aegis
python manage.py migrate
python manage.py runserver
# tests
pytest
```

See `.env.example` for backend configuration (`SIWE_*`, `JWT_*`,
`CORS_ALLOWED_ORIGINS`).

## Reference

- Product specification: `SPECS.md`
