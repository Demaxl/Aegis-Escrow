# Aegis Escrow — Security Checklist (Phase 5)

Internal hardening checklist mapped to SPECS §11. External paid audits are out of scope.

## 11.1 Smart Contract Security

| Requirement | Status | Evidence |
|-------------|--------|----------|
| Reentrancy protection | Done | `nonReentrant` on fund-moving entrypoints in `EscrowFactory.sol`; tests in `EscrowFactory.unit.t.sol` + `EscrowFactory.security.t.sol` |
| Pull payment pattern | Done | `pendingWithdrawals` + `withdraw` / `withdrawFees` |
| CEI pattern | Partial | Withdraw paths zero-then-transfer; `fundEscrow` transfers ERC20 before state under `nonReentrant` (documented residual) |
| Access control | Done | OZ `AccessControl`; stranger/arbitrator/admin matrix in security suite |
| Pausable emergency stop | Done | `pause`/`unpause` block create/fund; post-fund lifecycle continues (asserted in security suite) |
| Safe ERC20 transfers | Done | OZ `SafeERC20` |
| Input validation | Done | Custom errors for amounts, fees, state, addresses |
| State transition validation | Done | Unit + security tests |
| Reentrancy testing | Done | Fund (`ReentrantERC20`), withdraw + withdrawFees (`ReentrantAttacker`) |

**Run:** `cd contracts && forge test --match-contract EscrowFactorySecurityTest -vvv`

### Residual risks (contracts)

- No ERC20 allowlist — fee-on-transfer / rebasing tokens can underfund custody
- Single `DEFAULT_ADMIN_ROLE` key (no `AccessControlDefaultAdminRules`)
- Unbounded native `receive()` vs accounting (pull ledger is authoritative)

## 11.2 Backend Security

| Requirement | Status | Evidence |
|-------------|--------|----------|
| JWT authentication | Done | SimpleJWT + SIWE exchange |
| Wallet signature verification | Done | EIP-4361 SIWE (`users/siwe_auth.py`) |
| Rate limiting | Done | DRF anon/user defaults; scoped `siwe` + `dispute_write` throttles |
| WebSocket authentication | Done | JWT via query `?token=`; reject 4401/4403/4404 |
| Message authorization | Done | `Dispute.can_access` on connect **and** each `receive_json` |
| CSRF protection | Done | Django CSRF middleware; `CSRF_TRUSTED_ORIGINS` from env |
| Secure headers | Done | When `DEBUG=False`: HSTS, SSL redirect, nosniff, secure cookies, `X_FRAME_OPTIONS=DENY` |
| Role validation | Done | `IsArbitrator` / `IsAdmin` / `IsDisputeParticipant`; demotion re-checked on WS send |
| Prod fail-closed | Done | `DEBUG=False` rejects default `SECRET_KEY` and `ALLOWED_HOSTS=*` |

**Run:** `cd backend && pytest disputes/tests/test_security_hardening.py -q`

### Residual risks (backend)

- WS JWT in query string can leak via access logs / proxies (prefer `Sec-WebSocket-Protocol` in Phase 6)
- Dispute create trusts client-supplied buyer/seller addresses (no on-chain party verification yet)
- No refresh-token blacklist on logout

## 11.3 Frontend Security

| Requirement | Status | Evidence |
|-------------|--------|----------|
| Wallet verification | Done | SIWE + account mismatch clears session (`wallet.client.ts`) |
| XSS sanitization | Done | Dispute chat uses text interpolation (`{{ message.body }}`), not `v-html`; Vitest asserts HTML payloads render as text |
| Secure session handling | Done | JWT in `sessionStorage` (XSS-readable; expected for wallet SPA) |
| Protected routes | Done | `middleware/require-role.ts` on `/admin` and `/arbitrator` (wrong-role redirect; backend still enforces) |

**Run:** `cd frontend && npm run test -- test/DisputeChat.test.ts`

## Phase 5 completion

- [x] Smart contract security suite
- [x] Backend rate limiting + prod settings
- [x] WS role re-validation
- [x] Automated pen-test pytest suite
- [x] Frontend role middleware + XSS test
- [x] This checklist
