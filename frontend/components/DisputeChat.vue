<template>
  <div class="rounded-lg border border-slate-700 bg-slate-900/60 p-4">
    <div class="mb-3 flex items-center justify-between gap-3">
      <h3 class="text-sm font-semibold text-slate-200">Dispute chat</h3>
      <span class="text-xs" :class="connected ? 'text-emerald-400' : 'text-slate-500'">
        {{ connected ? 'Live' : 'Connecting...' }}
      </span>
    </div>

    <div class="mb-3 flex flex-wrap gap-3 text-xs text-slate-400">
      <span class="inline-flex items-center gap-1.5">
        <span class="h-2 w-2 rounded-full bg-sky-400" />
        Buyer
      </span>
      <span class="inline-flex items-center gap-1.5">
        <span class="h-2 w-2 rounded-full bg-amber-400" />
        Seller
      </span>
      <span class="inline-flex items-center gap-1.5">
        <span class="h-2 w-2 rounded-full bg-rose-400" />
        Arbitrator
      </span>
    </div>

    <p v-if="authError" class="mb-3 text-sm text-rose-400">{{ authError }}</p>
    <p v-else-if="socketError" class="mb-3 text-sm text-rose-400">{{ socketError }}</p>

    <div v-if="!auth.isAuthenticated" class="mb-3">
      <button
        type="button"
        class="rounded-lg bg-emerald-600 px-3 py-2 text-sm font-medium hover:bg-emerald-500"
        :disabled="signingIn"
        @click="signInToChat"
      >
        {{ signingIn ? 'Signing in...' : 'Sign in to chat' }}
      </button>
    </div>

    <div
      ref="listEl"
      class="mb-3 max-h-64 space-y-2 overflow-y-auto rounded-lg border border-slate-800 bg-slate-950/50 p-3"
    >
      <p v-if="!messages.length" class="text-sm text-slate-500">No messages yet.</p>
      <div
        v-for="message in messages"
        :key="message.id"
        class="rounded-lg border-l-4 px-3 py-2 text-sm"
        :class="bubbleClass(message.sender_wallet)"
      >
        <div class="mb-1 flex flex-wrap items-center justify-between gap-2 text-xs">
          <div class="flex min-w-0 items-center gap-2">
            <span
              class="shrink-0 rounded px-1.5 py-0.5 text-[11px] font-semibold uppercase tracking-wide"
              :class="roleBadgeClass(message.sender_wallet)"
            >
              {{ senderLabel(message.sender_wallet) }}
            </span>
            <span class="truncate font-mono text-slate-500">{{ shortAddress(message.sender_wallet) }}</span>
          </div>
          <span class="shrink-0 text-slate-500">{{ formatIsoTimestamp(message.created_at) }}</span>
        </div>
        <p class="whitespace-pre-wrap text-slate-100">{{ message.body }}</p>
      </div>
    </div>

    <form v-if="auth.isAuthenticated" class="flex gap-2" @submit.prevent="submit">
      <input
        v-model="draft"
        type="text"
        maxlength="4000"
        placeholder="Write a message..."
        class="min-w-0 flex-1 rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm"
      >
      <button
        type="submit"
        class="rounded-lg bg-emerald-600 px-4 py-2 text-sm font-medium hover:bg-emerald-500 disabled:opacity-50"
        :disabled="!draft.trim() || !connected"
      >
        Send
      </button>
    </form>
  </div>
</template>

<script setup lang="ts">
import { shortAddress } from '~/utils/escrow'
import {
  DISPUTE_SENDER_LABELS,
  disputeSenderRole,
  formatIsoTimestamp,
  type DisputeRecord,
  type DisputeSenderRole,
} from '~/utils/dispute'

const props = defineProps<{
  dispute: DisputeRecord
}>()

const emit = defineEmits<{
  disputeUpdated: [dispute: DisputeRecord]
}>()

const auth = useAuthStore()
const { ensureAuthenticated, signIn } = useAuth()
const { listMessages } = useDispute()

const disputeId = computed(() => props.dispute.id)
const {
  messages,
  lastDispute,
  connected,
  error: socketError,
  connect,
  disconnect,
  sendMessage,
  setHistory,
  reset,
} = useDisputeSocket(disputeId)

const draft = ref('')
const signingIn = ref(false)
const authError = ref<string | null>(null)
const listEl = ref<HTMLElement | null>(null)

const BUBBLE_CLASSES: Record<DisputeSenderRole, string> = {
  buyer: 'border-sky-400 bg-sky-500/10',
  seller: 'border-amber-400 bg-amber-500/10',
  arbitrator: 'border-rose-400 bg-rose-500/10',
  unknown: 'border-slate-600 bg-slate-900/80',
}

const BADGE_CLASSES: Record<DisputeSenderRole, string> = {
  buyer: 'bg-sky-500/20 text-sky-300',
  seller: 'bg-amber-500/20 text-amber-300',
  arbitrator: 'bg-rose-500/20 text-rose-300',
  unknown: 'bg-slate-700 text-slate-300',
}

function roleFor(senderWallet: string): DisputeSenderRole {
  return disputeSenderRole(props.dispute, senderWallet)
}

function senderLabel(senderWallet: string): string {
  return DISPUTE_SENDER_LABELS[roleFor(senderWallet)]
}

function bubbleClass(senderWallet: string): string {
  return BUBBLE_CLASSES[roleFor(senderWallet)]
}

function roleBadgeClass(senderWallet: string): string {
  return BADGE_CLASSES[roleFor(senderWallet)]
}

async function loadHistory() {
  const history = await listMessages(props.dispute.id)
  setHistory(history)
  await nextTick()
  if (listEl.value) listEl.value.scrollTop = listEl.value.scrollHeight
}

async function signInToChat() {
  signingIn.value = true
  authError.value = null
  try {
    await signIn()
    await bootstrap()
  } catch (e) {
    authError.value = e instanceof Error ? e.message : 'Sign in failed.'
  } finally {
    signingIn.value = false
  }
}

async function bootstrap() {
  await loadHistory()
  connect()
}

async function submit() {
  const body = draft.value.trim()
  if (!body) return
  sendMessage(body)
  draft.value = ''
}

watch(lastDispute, (value) => {
  if (value) emit('disputeUpdated', value)
})

watch(
  () => messages.value.length,
  async () => {
    await nextTick()
    if (listEl.value) listEl.value.scrollTop = listEl.value.scrollHeight
  },
)

onMounted(async () => {
  if (!auth.isAuthenticated) return
  try {
    await bootstrap()
  } catch (e) {
    authError.value = e instanceof Error ? e.message : 'Failed to load chat.'
  }
})

onBeforeUnmount(() => {
  reset()
})

defineExpose({
  ensureAuthenticated,
})
</script>
