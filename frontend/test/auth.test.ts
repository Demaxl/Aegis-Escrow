import { describe, expect, it } from 'vitest'

import { backendWsUrl, buildSiweMessage } from '../utils/auth'

describe('buildSiweMessage', () => {
  it('builds an EIP-4361 formatted message', () => {
    const message = buildSiweMessage({
      domain: 'localhost:3000',
      address: '0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48',
      statement: 'Sign in to Aegis Escrow.',
      uri: 'http://localhost:3000',
      version: '1',
      chainId: 31337,
      nonce: 'abc123',
      issuedAt: '2026-01-01T00:00:00.000Z',
    })

    expect(message).toContain('localhost:3000 wants you to sign in with your Ethereum account:')
    expect(message).toContain('Nonce: abc123')
    expect(message).toContain('Chain ID: 31337')
  })
})

describe('backendWsUrl', () => {
  it('converts http base url to ws and appends token', () => {
    const url = backendWsUrl('http://127.0.0.1:8000', '/ws/disputes/1/', 'token123')
    expect(url).toBe('ws://127.0.0.1:8000/ws/disputes/1/?token=token123')
  })
})
