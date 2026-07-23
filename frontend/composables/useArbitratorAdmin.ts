import { ZeroHash } from 'ethers'
import { parseWalletAddress, uniqueWalletAddresses } from '~/utils/arbitratorAdmin'

// On-chain ArbitratorRegistry admin helpers, with backend role sync after mutations.
export function useArbitratorAdmin() {
  const { registryReadContract, registryWriteContract } = useEscrowFactory()
  const { authenticatedFetch, ensureAuthenticated } = useAuth()

  async function isRegistryAdmin(account: string): Promise<boolean> {
    try {
      const registry = registryReadContract()
      const adminRole: string = await registry.DEFAULT_ADMIN_ROLE().catch(() => ZeroHash)
      return await registry.hasRole(adminRole, account)
    } catch {
      return false
    }
  }

  async function isArbitrator(account: string): Promise<boolean> {
    try {
      return await registryReadContract().isArbitrator(account)
    } catch {
      return false
    }
  }

  // Collects candidate addresses from the backend (source of truth for granted
  // arbitrators, kept in sync on grant/revoke), then keeps only those still
  // active on-chain. Avoids `eth_getLogs`, which hosted RPCs restrict to a tiny
  // block range on free tiers.
  async function listArbitrators(): Promise<string[]> {
    const registry = registryReadContract()
    const users = await authenticatedFetch<{ wallet_address: string }[]>('/api/admin/arbitrators/')
    const candidates = uniqueWalletAddresses(users.map((u) => u.wallet_address).filter(Boolean))

    const active: string[] = []
    for (const address of candidates) {
      if (await registry.isArbitrator(address)) active.push(address)
    }
    return active
  }

  async function syncBackendGrant(address: string): Promise<void> {
    await authenticatedFetch('/api/admin/arbitrators/', {
      method: 'POST',
      body: JSON.stringify({ wallet_address: address }),
    })
  }

  async function syncBackendRevoke(address: string): Promise<void> {
    await authenticatedFetch(`/api/admin/arbitrators/${encodeURIComponent(address)}/`, {
      method: 'DELETE',
    })
  }

  async function grantArbitrator(address: string): Promise<void> {
    const parsed = parseWalletAddress(address)
    if (!parsed) throw new Error('Enter a valid wallet address.')
    await ensureAuthenticated()
    const registry = await registryWriteContract()
    const tx = await registry.grantArbitrator(parsed)
    await tx.wait()
    await syncBackendGrant(parsed)
  }

  async function revokeArbitrator(address: string): Promise<void> {
    const parsed = parseWalletAddress(address)
    if (!parsed) throw new Error('Enter a valid wallet address.')
    await ensureAuthenticated()
    const registry = await registryWriteContract()
    const tx = await registry.revokeArbitrator(parsed)
    await tx.wait()
    await syncBackendRevoke(parsed)
  }

  return {
    isRegistryAdmin,
    isArbitrator,
    listArbitrators,
    grantArbitrator,
    revokeArbitrator,
    syncBackendGrant,
    syncBackendRevoke,
  }
}
