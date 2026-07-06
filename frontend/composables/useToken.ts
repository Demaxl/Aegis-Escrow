import { Contract } from 'ethers'
import { erc20Abi } from '~/abis/erc20'
import { isNativeToken } from '~/utils/escrow'

export interface TokenMeta {
  symbol: string
  decimals: number
}

const NATIVE_META: TokenMeta = { symbol: 'ETH', decimals: 18 }

// Resolves and caches ERC20 metadata; native token short-circuits to ETH/18.
export function useToken() {
  const { readProvider } = useEscrowFactory()
  const cache = useState<Record<string, TokenMeta>>('token-meta', () => ({}))

  async function getMeta(token: string): Promise<TokenMeta> {
    if (isNativeToken(token)) return NATIVE_META
    const key = token.toLowerCase()
    if (cache.value[key]) return cache.value[key]

    try {
      const erc20 = new Contract(token, erc20Abi, readProvider)
      const [symbol, decimals] = await Promise.all([erc20.symbol(), erc20.decimals()])
      const meta: TokenMeta = { symbol, decimals: Number(decimals) }
      cache.value = { ...cache.value, [key]: meta }
      return meta
    } catch {
      return { symbol: 'TOKEN', decimals: 18 }
    }
  }

  return { getMeta }
}
