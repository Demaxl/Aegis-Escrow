import { NATIVE_TOKEN, type EscrowData } from '~/utils/escrow'

// Read helpers around escrow state: listing the connected user's escrows,
// fetching a single escrow, and reading pull-payment balances.
export function useEscrows() {
  const { readContract, registryReadContract, normalizeEscrow } = useEscrowFactory()

  async function fetchEscrow(id: bigint | number): Promise<EscrowData> {
    const raw = await readContract().getEscrow(id)
    return normalizeEscrow(raw)
  }

  // Lists escrows where `account` is buyer or seller.
  //
  // Enumerates records via `nextId` + `getEscrow` (plain eth_call) rather than
  // scanning `EscrowCreated` logs: hosted RPCs like Alchemy's free tier cap
  // `eth_getLogs` to a tiny block range (e.g. 10 blocks), which makes a
  // full-history log query fail outright.
  async function fetchMyEscrows(account: string): Promise<EscrowData[]> {
    const contract = readContract()
    const total = Number(await contract.nextId())
    if (total === 0) return []

    const target = account.toLowerCase()
    const ids = Array.from({ length: total }, (_, i) => BigInt(i + 1))

    // Fetch in batches to avoid overwhelming rate-limited RPC endpoints.
    const BATCH_SIZE = 10
    const escrows: EscrowData[] = []
    for (let i = 0; i < ids.length; i += BATCH_SIZE) {
      const batch = await Promise.all(ids.slice(i, i + BATCH_SIZE).map((id) => fetchEscrow(id)))
      for (const escrow of batch) {
        if (escrow.buyer.toLowerCase() === target || escrow.seller.toLowerCase() === target) {
          escrows.push(escrow)
        }
      }
    }

    return escrows.sort((a, b) => Number(b.id - a.id))
  }

  async function fetchPending(account: string, token: string): Promise<bigint> {
    return readContract().pendingWithdrawals(account, token)
  }

  // Returns [native, ...tokens] pending balances that are greater than zero.
  async function fetchPendingBalances(account: string, tokens: string[]): Promise<{ token: string; amount: bigint }[]> {
    const unique = new Set<string>([NATIVE_TOKEN, ...tokens.map((t) => t.toLowerCase())])
    const results = await Promise.all(
      [...unique].map(async (token) => ({ token, amount: await fetchPending(account, token) })),
    )
    return results.filter((r) => r.amount > 0n)
  }

  async function isArbitrator(account: string): Promise<boolean> {
    try {
      return await registryReadContract().isArbitrator(account)
    } catch {
      return false
    }
  }

  return { fetchEscrow, fetchMyEscrows, fetchPending, fetchPendingBalances, isArbitrator }
}
