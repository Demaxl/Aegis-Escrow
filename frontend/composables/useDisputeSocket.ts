import { useWebSocket } from '@vueuse/core'

import { backendWsUrl } from '~/utils/auth'
import type { DisputeMessage, DisputeRecord } from '~/utils/dispute'

export type DisputeSocketEvent =
  | { type: 'chat.message'; message: DisputeMessage }
  | { type: 'dispute.opened' | 'dispute.assigned' | 'dispute.resolved'; dispute: DisputeRecord }

export function useDisputeSocket(disputeId: Ref<number | null>) {
  const config = useRuntimeConfig()
  const auth = useAuthStore()

  const messages = ref<DisputeMessage[]>([])
  const lastDispute = ref<DisputeRecord | null>(null)
  const connected = ref(false)
  const error = ref<string | null>(null)

  const wsUrl = computed(() => {
    if (!disputeId.value || !auth.accessToken) return undefined
    return backendWsUrl(
      config.public.backendUrl,
      `/ws/disputes/${disputeId.value}/`,
      auth.accessToken,
    )
  })

  const { data, status, open, close, send } = useWebSocket(wsUrl, {
    autoReconnect: {
      retries: 5,
      delay: 1000,
      onFailed() {
        error.value = 'Unable to connect to dispute chat.'
      },
    },
    immediate: false,
    onConnected() {
      connected.value = true
      error.value = null
    },
    onDisconnected() {
      connected.value = false
    },
    onError() {
      error.value = 'WebSocket connection error.'
    },
  })

  watch(data, (raw) => {
    if (!raw) return
    try {
      const event = JSON.parse(raw) as DisputeSocketEvent
      if (event.type === 'chat.message') {
        if (!messages.value.some((m) => m.id === event.message.id)) {
          messages.value.push(event.message)
        }
      } else if ('dispute' in event) {
        lastDispute.value = event.dispute
      }
    } catch {
      // ignore malformed payloads
    }
  })

  watch(status, (next) => {
    connected.value = next === 'OPEN'
  })

  function connect() {
    if (wsUrl.value) open()
  }

  function disconnect() {
    close()
  }

  function sendMessage(body: string) {
    send(JSON.stringify({ body }))
  }

  function setHistory(items: DisputeMessage[]) {
    messages.value = [...items]
  }

  function reset() {
    messages.value = []
    lastDispute.value = null
    error.value = null
    disconnect()
  }

  return {
    messages,
    lastDispute,
    connected,
    error,
    connect,
    disconnect,
    sendMessage,
    setHistory,
    reset,
  }
}
