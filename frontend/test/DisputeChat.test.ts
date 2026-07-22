import { mount } from '@vue/test-utils'
import { describe, expect, it, vi } from 'vitest'
import { ref } from 'vue'

import type { DisputeRecord } from '../utils/dispute'

const dispute: DisputeRecord = {
  id: 1,
  escrow_id: 42,
  buyer_address: '0xBuyer0000000000000000000000000000000001',
  seller_address: '0xSeller0000000000000000000000000000000001',
  raised_by: '0xBuyer0000000000000000000000000000000001',
  assigned_arbitrator: null,
  status: 'open',
  resolution: null,
  split_bps: null,
  tx_hash: '0xabc',
  created_at: '2026-01-01T00:00:00Z',
  updated_at: '2026-01-01T00:00:00Z',
}

vi.mock('~/stores/auth', () => ({
  useAuthStore: () => ({
    isAuthenticated: false,
    accessToken: null,
  }),
}))

vi.mock('~/composables/useAuth', () => ({
  useAuth: () => ({
    signIn: vi.fn(),
    ensureAuthenticated: vi.fn(),
  }),
}))

vi.mock('~/composables/useDispute', () => ({
  useDispute: () => ({
    listMessages: vi.fn().mockResolvedValue([]),
  }),
}))

vi.mock('~/composables/useDisputeSocket', () => ({
  useDisputeSocket: () => ({
    messages: ref([]),
    lastDispute: ref(null),
    connected: ref(false),
    error: ref(null),
    connect: vi.fn(),
    disconnect: vi.fn(),
    sendMessage: vi.fn(),
    setHistory: vi.fn(),
    reset: vi.fn(),
  }),
}))

describe('DisputeChat', () => {
  it('prompts for wallet sign-in when unauthenticated', async () => {
    Object.assign(globalThis, {
      useAuthStore: () => ({
        isAuthenticated: false,
        accessToken: null,
      }),
      useAuth: () => ({
        signIn: vi.fn(),
        ensureAuthenticated: vi.fn(),
      }),
      useDispute: () => ({
        listMessages: vi.fn().mockResolvedValue([]),
      }),
      useDisputeSocket: () => ({
        messages: ref([]),
        lastDispute: ref(null),
        connected: ref(false),
        error: ref(null),
        connect: vi.fn(),
        disconnect: vi.fn(),
        sendMessage: vi.fn(),
        setHistory: vi.fn(),
        reset: vi.fn(),
      }),
    })

    const { default: DisputeChat } = await import('../components/DisputeChat.vue')
    const wrapper = mount(DisputeChat, {
      props: { dispute },
      global: {
        stubs: {
          NuxtLink: true,
        },
      },
    })
    expect(wrapper.text()).toContain('Sign in to chat')
    expect(wrapper.text()).toContain('Dispute chat')
  })
})
