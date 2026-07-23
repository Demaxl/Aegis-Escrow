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

function mockGlobals(messages = ref([] as Array<{
  id: number
  dispute_id: number
  sender_wallet: string
  body: string
  created_at: string
}>)) {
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
      messages,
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
}

describe('DisputeChat', () => {
  it('prompts for wallet sign-in when unauthenticated', async () => {
    mockGlobals()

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
    expect(wrapper.text()).toContain('Buyer')
    expect(wrapper.text()).toContain('Seller')
    expect(wrapper.text()).toContain('Arbitrator')
  })

  it('labels messages by dispute role', async () => {
    mockGlobals(ref([
      {
        id: 1,
        dispute_id: 1,
        sender_wallet: dispute.buyer_address,
        body: 'Buyer says hello',
        created_at: '2026-01-01T00:00:00Z',
      },
      {
        id: 2,
        dispute_id: 1,
        sender_wallet: dispute.seller_address,
        body: 'Seller replies',
        created_at: '2026-01-01T00:01:00Z',
      },
    ]))

    vi.resetModules()
    const { default: DisputeChat } = await import('../components/DisputeChat.vue')
    const wrapper = mount(DisputeChat, {
      props: { dispute },
      global: {
        stubs: {
          NuxtLink: true,
        },
      },
    })

    expect(wrapper.text()).toContain('Buyer')
    expect(wrapper.text()).toContain('Seller')
    expect(wrapper.text()).toContain('Buyer says hello')
    expect(wrapper.text()).toContain('Seller replies')
  })

  it('renders HTML payloads as text (no v-html XSS)', async () => {
    const xssBody = '<img src=x onerror="alert(1)"> <script>alert(2)</script>'
    mockGlobals(ref([
      {
        id: 1,
        dispute_id: 1,
        sender_wallet: dispute.buyer_address,
        body: xssBody,
        created_at: '2026-01-01T00:00:00Z',
      },
    ]))

    vi.resetModules()
    const { default: DisputeChat } = await import('../components/DisputeChat.vue')
    const wrapper = mount(DisputeChat, {
      props: { dispute },
      global: {
        stubs: {
          NuxtLink: true,
        },
      },
    })

    expect(wrapper.html()).not.toContain('<img src=x')
    expect(wrapper.html()).not.toContain('<script>')
    expect(wrapper.text()).toContain(xssBody)
  })
})
