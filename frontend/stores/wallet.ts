import { BrowserProvider, getAddress, type Eip1193Provider, type Signer } from 'ethers'
import { defineStore } from 'pinia'

interface InjectedProvider extends Eip1193Provider {
  on?: (event: string, handler: (...args: unknown[]) => void) => void
  removeListener?: (event: string, handler: (...args: unknown[]) => void) => void
}

/**
 * Wallets return lowercase addresses, but the SIWE backend requires an EIP-55
 * checksummed address. Normalize once here so every consumer stays consistent.
 */
function toChecksum(address: string | null | undefined): string | null {
  if (!address) return null
  try {
    return getAddress(address)
  } catch {
    return null
  }
}

function getInjected(): InjectedProvider | null {
  if (!import.meta.client) return null
  return (window as unknown as { ethereum?: InjectedProvider }).ethereum ?? null
}

export const useWalletStore = defineStore('wallet', () => {
  const config = useRuntimeConfig()
  const expectedChainId = config.public.chainId

  const account = ref<string | null>(null)
  const chainId = ref<number | null>(null)
  const connecting = ref(false)
  const error = ref<string | null>(null)

  let provider: BrowserProvider | null = null
  let accountsHandler: ((...args: unknown[]) => void) | null = null
  let chainHandler: ((...args: unknown[]) => void) | null = null

  const isConnected = computed(() => account.value !== null)
  const hasInjected = computed(() => getInjected() !== null)
  const isCorrectNetwork = computed(() => chainId.value === expectedChainId)

  function ensureProvider(): BrowserProvider {
    const injected = getInjected()
    if (!injected) throw new Error('No injected wallet found. Please install MetaMask.')
    if (!provider) provider = new BrowserProvider(injected)
    return provider
  }

  async function refreshChainId() {
    try {
      const net = await ensureProvider().getNetwork()
      chainId.value = Number(net.chainId)
    } catch {
      chainId.value = null
    }
  }

  async function connect() {
    console.log("Connecting");
    
    error.value = null
    const injected = getInjected()
    if (!injected) {
      error.value = 'No injected wallet found. Please install MetaMask.'
      return
    }
    connecting.value = true
    try {
      const accounts = (await injected.request({ method: 'eth_requestAccounts' })) as string[]
      account.value = toChecksum(accounts[0])
      await refreshChainId()
    } catch (e) {
      error.value = e instanceof Error ? e.message : 'Failed to connect wallet.'
    } finally {
      connecting.value = false
    }
  }

  function disconnect() {
    account.value = null
  }

  async function switchNetwork() {
    const injected = getInjected()
    if (!injected) return
    const hexChainId = '0x' + expectedChainId.toString(16)
    try {
      await injected.request({ method: 'wallet_switchEthereumChain', params: [{ chainId: hexChainId }] })
    } catch (e) {
      const err = e as { code?: number }
      if (err.code === 4902) {
        await injected.request({
          method: 'wallet_addEthereumChain',
          params: [
            {
              chainId: hexChainId,
              chainName: 'Aegis Local (Anvil)',
              nativeCurrency: { name: 'Ether', symbol: 'ETH', decimals: 18 },
              rpcUrls: [config.public.rpcUrl],
            },
          ],
        })
      }
    }
    await refreshChainId()
  }

  async function getSigner(): Promise<Signer> {
    if (!account.value) throw new Error('Wallet not connected.')
    return ensureProvider().getSigner()
  }

  function init() {
    const injected = getInjected()
    if (!injected?.on) return

    accountsHandler = (...args: unknown[]) => {
      const accounts = args[0] as string[]
      account.value = toChecksum(accounts?.[0])
    }
    chainHandler = () => {
      provider = null
      void refreshChainId()
    }
    injected.on('accountsChanged', accountsHandler)
    injected.on('chainChanged', chainHandler)

    // Eagerly reconnect if the wallet already authorized this site.
    injected
      .request({ method: 'eth_accounts' })
      .then((accounts) => {
        const list = accounts as string[]
        if (list.length > 0) {
          account.value = toChecksum(list[0])
          return refreshChainId()
        }
      })
      .catch(() => {})
  }

  function dispose() {
    const injected = getInjected()
    if (!injected?.removeListener) return
    if (accountsHandler) injected.removeListener('accountsChanged', accountsHandler)
    if (chainHandler) injected.removeListener('chainChanged', chainHandler)
  }

  return {
    account,
    chainId,
    connecting,
    error,
    isConnected,
    hasInjected,
    isCorrectNetwork,
    expectedChainId,
    connect,
    disconnect,
    switchNetwork,
    getSigner,
    init,
    dispose,
  }
})
