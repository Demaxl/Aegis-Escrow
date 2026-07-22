import { buildSiweMessage, type AuthUser, type NonceResponse } from '~/utils/auth'

export function useAuth() {
  const config = useRuntimeConfig()
  const auth = useAuthStore()
  const wallet = useWalletStore()

  const baseUrl = computed(() => config.public.backendUrl.replace(/\/$/, ''))

  async function authenticatedFetch<T>(path: string, options: RequestInit = {}): Promise<T> {
    if (!auth.accessToken) {
      throw new Error('Not authenticated. Sign in with your wallet first.')
    }
    const headers = new Headers(options.headers)
    headers.set('Authorization', `Bearer ${auth.accessToken}`)
    if (options.body && !headers.has('Content-Type')) {
      headers.set('Content-Type', 'application/json')
    }

    const response = await fetch(`${baseUrl.value}${path}`, { ...options, headers })
    if (response.status === 401 && auth.refreshToken) {
      const refreshed = await refreshAccessToken()
      if (refreshed) {
        headers.set('Authorization', `Bearer ${auth.accessToken}`)
        const retry = await fetch(`${baseUrl.value}${path}`, { ...options, headers })
        if (!retry.ok) {
          throw new Error(await readError(retry))
        }
        return retry.json() as Promise<T>
      }
    }
    if (!response.ok) {
      throw new Error(await readError(response))
    }
    if (response.status === 204) {
      return undefined as T
    }
    return response.json() as Promise<T>
  }

  async function readError(response: Response): Promise<string> {
    try {
      const body = await response.json()
      if (typeof body?.detail === 'string') return body.detail
      return JSON.stringify(body)
    } catch {
      return response.statusText || 'Request failed'
    }
  }

  async function refreshAccessToken(): Promise<boolean> {
    if (!auth.refreshToken) return false
    try {
      const response = await fetch(`${baseUrl.value}/api/auth/refresh/`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ refresh: auth.refreshToken }),
      })
      if (!response.ok) {
        auth.clearSession()
        return false
      }
      const body = await response.json()
      auth.accessToken = body.access
      if (auth.user) {
        auth.setSession(body.access, auth.refreshToken, auth.user)
      }
      return true
    } catch {
      auth.clearSession()
      return false
    }
  }

  async function signIn(): Promise<AuthUser> {
    auth.loading = true
    auth.error = null
    try {
      if (!wallet.account) {
        await wallet.connect()
      }
      if (!wallet.account) {
        throw new Error('Wallet not connected.')
      }

      const nonceResponse = await fetch(`${baseUrl.value}/api/auth/nonce/`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ wallet_address: wallet.account }),
      })
      if (!nonceResponse.ok) {
        throw new Error(await readError(nonceResponse))
      }
      const noncePayload = (await nonceResponse.json()) as NonceResponse

      const message = buildSiweMessage({
        domain: noncePayload.domain,
        address: wallet.account,
        statement: noncePayload.statement,
        uri: noncePayload.uri,
        version: noncePayload.version,
        chainId: noncePayload.chain_id,
        nonce: noncePayload.nonce,
        issuedAt: noncePayload.issued_at,
      })

      const signer = await wallet.getSigner()
      const signature = await signer.signMessage(message)
      const verifyResponse = await fetch(`${baseUrl.value}/api/auth/verify/`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ message, signature }),
      })
      if (!verifyResponse.ok) {
        throw new Error(await readError(verifyResponse))
      }
      const verifyPayload = await verifyResponse.json()
      auth.setSession(verifyPayload.access, verifyPayload.refresh, verifyPayload.user as AuthUser)
      return verifyPayload.user as AuthUser
    } catch (e) {
      auth.error = e instanceof Error ? e.message : 'Sign in failed.'
      throw e
    } finally {
      auth.loading = false
    }
  }

  async function ensureAuthenticated(): Promise<void> {
    if (auth.isAuthenticated) return
    await signIn()
  }

  function signOut() {
    auth.clearSession()
  }

  return {
    auth,
    signIn,
    signOut,
    ensureAuthenticated,
    authenticatedFetch,
    refreshAccessToken,
  }
}
