export interface AuthUser {
  wallet_address: string
  role: 'user' | 'arbitrator' | 'admin'
  created_at: string
}

export interface NonceResponse {
  nonce: string
  issued_at: string
  expires_at: string
  domain: string
  uri: string
  statement: string
  version: string
  chain_id: number
}

export function buildSiweMessage(fields: {
  domain: string
  address: string
  statement: string
  uri: string
  version: string
  chainId: number
  nonce: string
  issuedAt: string
}): string {
    return `${fields.domain} wants you to sign in with your Ethereum account:\n${fields.address}\n\n${fields.statement}\n\nURI: ${fields.uri}\nVersion: 1\nChain ID: ${fields.chainId}\nNonce: ${fields.nonce}\nIssued At: ${fields.issuedAt}`

}

export function backendWsUrl(httpBase: string, path: string, token: string): string {
  const url = new URL(path, httpBase.replace(/^http/, 'ws'))
  url.searchParams.set('token', token)
  return url.toString()
}
