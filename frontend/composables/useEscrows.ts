import { NATIVE_TOKEN, type EscrowData } from '~/utils/escrow'

// Read helpers around escrow state: listing the connected user's escrows,
// fetching a single escrow, and reading pull-payment balances.
export function useEscrows() {
  const { readContract, registryReadContract, normalizeEscrow } = useEscrowFactory()

  async function fetchEscrow(id: bigint | number): Promise<EscrowData> {
    const raw = await readContract().getEscrow(id)
    return normalizeEscrow(raw)
  }

  // Lists escrows where `account` is buyer or seller by scanning EscrowCreated logs.
  async function fetchMyEscrows(account: string): Promise<EscrowData[]> {
    const contract = readContract()
    const asBuyer = await contract.queryFilter(contract.filters.EscrowCreated(null, account))
    const asSeller = await contract.queryFilter(contract.filters.EscrowCreated(null, null, account))

    const ids = new Set<string>()
    for (const log of [...asBuyer, ...asSeller]) {
      const id = (log as unknown as { args: { id: bigint } }).args?.id
      if (id !== undefined) ids.add(id.toString())
    }

    const escrows = await Promise.all([...ids].map((id) => fetchEscrow(BigInt(id))))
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
