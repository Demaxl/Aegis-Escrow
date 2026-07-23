# Aegis Escrow — Production Deployment (Phase 6)

This guide deploys the full suite to the public internet for **$0** using a managed
PaaS split on free tiers:

| Layer                     | Platform             | Free tier notes                                   |
| ------------------------- | -------------------- | ------------------------------------------------- |
| Smart contracts           | **Ethereum Sepolia** | Test ETH from faucets; RPC from Alchemy free tier |
| Frontend (Nuxt 4)         | **Vercel**           | `*.vercel.app` subdomain, HTTPS included          |
| Backend (Django + Daphne) | **Render**           | `*.onrender.com` subdomain, Docker web service    |
| Database (Postgres)       | **Neon**             | Serverless free tier, no 30-day expiry            |
| WebSocket channel layer   | **in-memory**        | Single instance, no Redis service needed          |

```mermaid
flowchart TD
  User([Browser + MetaMask]) -->|HTTPS| FE["Nuxt frontend<br/>Vercel"]
  User -->|"wallet writes (JSON-RPC)"| Chain["Ethereum Sepolia<br/>Alchemy RPC"]
  FE -->|"REST + WSS"| BE["Django + Daphne<br/>Render"]
  FE -->|"reads via ethers"| Chain
  BE -->|"SSL"| DB["Postgres<br/>Neon"]
```

> **Free-tier caveat:** the Render free web service sleeps after ~15 min of
> inactivity. The first request afterwards is slow (cold start ~30s) and open
> WebSockets drop; the frontend's dispute socket auto-reconnects. For an
> always-on free alternative, see [Always-on option](#always-on-alternative).

Follow the steps **in order** — later steps depend on URLs produced earlier.

---

## Prerequisites (free accounts)

- [Alchemy](https://alchemy.com) — Sepolia RPC URL
- [Etherscan](https://etherscan.io/apis) — API key (contract verification)
- A dedicated **deployer wallet** with a little Sepolia ETH from a faucet
  (e.g. [Google Cloud faucet](https://cloud.google.com/application/web3/faucet/ethereum/sepolia),
  [Alchemy faucet](https://sepoliafaucet.com))
- [Neon](https://neon.tech), [Render](https://render.com), [Vercel](https://vercel.com) accounts
- `foundry` (`forge`) installed locally
- The repo pushed to GitHub (Render + Vercel deploy from the repo)

---

## Step 1 — Deploy contracts to Sepolia

The deployer wallet becomes the on-chain admin/treasury, so set `DEPLOYER_ADDRESS`
and `TREASURY` to **your** deployer address (not the demo Anvil account).

```bash
cd contracts

export SEPOLIA_RPC_URL="https://eth-sepolia.g.alchemy.com/v2/<ALCHEMY_KEY>"
export ETHERSCAN_API_KEY="<etherscan_api_key>"
export DEPLOYER_ADDRESS="0xYourDeployer"
export TREASURY="0xYourTreasury"
export PROTOCOL_FEE_BPS=250
export DISPUTE_FEE=10000000000000000

forge script script/Deploy.s.sol:Deploy \
  --rpc-url sepolia \
  --private-key "$DEPLOYER_PRIVATE_KEY" \
  --broadcast \
  --verify
```

`sepolia` resolves via `[rpc_endpoints]` / `[etherscan]` in
[contracts/foundry.toml](contracts/foundry.toml).

**Record the two deployed addresses** (from the console output or
`contracts/broadcast/Deploy.s.sol/11155111/run-latest.json`):

- `ArbitratorRegistry` → used for `NUXT_PUBLIC_ARBITRATOR_REGISTRY_ADDRESS`
- `EscrowFactory` → used for `NUXT_PUBLIC_ESCROW_FACTORY_ADDRESS`

---

## Step 2 — Provision Postgres on Neon

1. Create a Neon project + database named `aegis`.
2. Copy the **pooled connection string**. It looks like:

```
 postgresql://user:pass@ep-xxx-pooler.region.aws.neon.tech/aegis?sslmode=require
```

3. Keep it for `DATABASE_URL` in Step 3. `sslmode=require` is mandatory for Neon.

---

## Step 3 — Deploy the backend on Render

The repo ships a [render.yaml](render.yaml) Blueprint. It builds
[docker/backend.Dockerfile](docker/backend.Dockerfile), runs migrations on boot,
then starts Daphne on `$PORT`.

1. Render Dashboard → **New → Blueprint** → select this repo. It creates the
   `aegis-backend` free web service.
2. Set the `sync: false` env vars (Dashboard → the service → Environment). Use a
   placeholder for the frontend URL for now — you'll finalize it in Step 5:

| Var                      | Value                                           |
| ------------------------ | ----------------------------------------------- |
| `DATABASE_URL`           | Neon string from Step 2                         |
| `DJANGO_ALLOWED_HOSTS`   | `aegis-backend.onrender.com` (your Render host) |
| `ADMIN_WALLET_ADDRESSES` | your admin wallet(s), comma-separated           |
| `CORS_ALLOWED_ORIGINS`   | temporary: leave blank / set after Step 4       |
| `CSRF_TRUSTED_ORIGINS`   | temporary: leave blank / set after Step 4       |
| `SIWE_DOMAIN`            | temporary: set after Step 4                     |
| `SIWE_URI`               | temporary: set after Step 4                     |

`DJANGO_SECRET_KEY` is auto-generated, `DJANGO_DEBUG=false`,
`SIWE_CHAIN_ID=11155111` are preset in the Blueprint. `REDIS_URL` is left unset
on purpose so the in-memory channel layer is used. 3. Deploy. Verify health once live:

```bash
 curl https://aegis-backend.onrender.com/api/health/   # -> {"status":"ok"}
```

> With `DJANGO_DEBUG=false`, the backend enforces HTTPS redirect, HSTS, secure
> cookies, and trusts Render's `X-Forwarded-Proto` — no extra config needed.

---

## Step 4 — Deploy the frontend on Vercel

1. Vercel → **Add New → Project** → import this repo.
2. Set **Root Directory** = `frontend` (Nuxt/Nitro is auto-detected; no
   `vercel.json` needed).
3. Add Environment Variables (Production):

| Var                                       | Value                                |
| ----------------------------------------- | ------------------------------------ |
| `NUXT_PUBLIC_APP_NAME`                    | `Aegis Escrow`                       |
| `NUXT_PUBLIC_BACKEND_URL`                 | `https://aegis-backend.onrender.com` |
| `NUXT_PUBLIC_RPC_URL`                     | your Alchemy Sepolia URL             |
| `NUXT_PUBLIC_CHAIN_ID`                    | `11155111`                           |
| `NUXT_PUBLIC_ESCROW_FACTORY_ADDRESS`      | from Step 1                          |
| `NUXT_PUBLIC_ARBITRATOR_REGISTRY_ADDRESS` | from Step 1                          |

4. Deploy and note the URL, e.g. `https://aegis-escrow.vercel.app`.

> The WebSocket URL is derived automatically by swapping `http`→`ws` on
> `NUXT_PUBLIC_BACKEND_URL` (see `frontend/utils/auth.ts`), so an `https://`
> backend yields `wss://` with no extra config.

---

## Step 5 — Wire CORS / CSRF / SIWE to the real frontend URL

Back on Render, set these to the exact Vercel URL from Step 4, then redeploy:

| Var                    | Value                                            |
| ---------------------- | ------------------------------------------------ |
| `CORS_ALLOWED_ORIGINS` | `https://aegis-escrow.vercel.app`                |
| `CSRF_TRUSTED_ORIGINS` | `https://aegis-escrow.vercel.app`                |
| `SIWE_DOMAIN`          | `aegis-escrow.vercel.app` (host only, no scheme) |
| `SIWE_URI`             | `https://aegis-escrow.vercel.app`                |

`SIWE_DOMAIN` / `SIWE_URI` **must** match the browser origin or Sign-In With
Ethereum verification fails.

---

## Step 6 — Grant an arbitrator and smoke-test

1. Open the deployed frontend, connect the **admin wallet** (one of
   `ADMIN_WALLET_ADDRESSES`, and the on-chain admin from Step 1).
2. Go to `/admin` and grant the **arbitrator** role to a wallet (on-chain tx via
   `ArbitratorRegistry`).
3. Run the full lifecycle end-to-end on Sepolia:

- Buyer: create escrow → fund → (seller) accept → (seller) mark delivered →
  buyer confirm → payment released.
- Dispute path: raise dispute → open dispute chat (real-time over **WSS**) with
  buyer/seller/arbitrator → arbitrator resolves (refund / pay / split).

If the chat socket fails to connect, re-check `CORS_ALLOWED_ORIGINS`,
`SIWE_DOMAIN`, and that `NUXT_PUBLIC_BACKEND_URL` uses `https://`.

---

## Monitoring & logging

- **Backend:** Render → service → **Logs** (live) and **Metrics** (CPU/mem).
  Health check `GET /api/health/` is polled by Render.
- **Frontend:** Vercel → project → **Deployments / Logs** and Analytics.
- **Contracts:** verified source + all transactions on
  [Sepolia Etherscan](https://sepolia.etherscan.io).

---
