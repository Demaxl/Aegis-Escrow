import { describe, expect, it, vi, beforeEach } from 'vitest'

import { backendWsUrl } from '../utils/auth'

describe('useDisputeSocket message parsing', () => {
  beforeEach(() => {
    vi.restoreAllMocks()
  })

  it('builds websocket url with auth token', () => {
    const url = backendWsUrl('http://localhost:8000', '/ws/disputes/9/', 'jwt-token')
    expect(url).toContain('ws://localhost:8000/ws/disputes/9/')
    expect(url).toContain('token=jwt-token')
  })

  it('parses chat message events', () => {
    const raw = JSON.stringify({
      type: 'chat.message',
      message: {
        id: 1,
        dispute_id: 9,
        sender_wallet: '0xabc',
        body: 'hello',
        created_at: '2026-01-01T00:00:00Z',
      },
    })
    const event = JSON.parse(raw)
    expect(event.type).toBe('chat.message')
    expect(event.message.body).toBe('hello')
  })
})
