<template>
  <div class="space-y-6">
    <NuxtLink to="/" class="text-sm text-slate-400 hover:text-slate-200">&larr; Back to dashboard</NuxtLink>

    <div v-if="loading" class="text-sm text-slate-400">Loading escrow...</div>
    <div v-else-if="error" class="text-sm text-rose-400">{{ error }}</div>

    <template v-else-if="escrow">
      <div class="flex items-center justify-between">
        <h1 class="text-2xl font-bold">Escrow #{{ escrow.id.toString() }}</h1>
        <EscrowStatusBadge :state="escrow.state" />
      </div>

      <!-- Lifecycle stepper -->
      <ol class="flex flex-wrap items-center gap-2 text-xs">
        <li
          v-for="step in LIFECYCLE_STEPS"
          :key="step"
          class="rounded-full px-3 py-1"
          :class="step <= escrow.state && !isTerminalOffPath ? 'bg-emerald-500/15 text-emerald-300' : 'bg-slate-800 text-slate-500'"
        >
          {{ STATE_LABELS[step] }}
        </li>
        <li v-if="isTerminalOffPath" class="rounded-full bg-rose-500/15 px-3 py-1 text-rose-300">
          {{ STATE_LABELS[escrow.state] }}
        </li>
      </ol>

      <div class="grid gap-6 md:grid-cols-2">
        <dl class="space-y-2 rounded-xl border border-slate-800 bg-slate-900/60 p-4 text-sm">
          <div class="flex justify-between gap-4"><dt class="text-slate-400">Buyer</dt><dd class="font-mono">{{ shortAddress(escrow.buyer) }}</dd></div>
          <div class="flex justify-between gap-4"><dt class="text-slate-400">Seller</dt><dd class="font-mono">{{ shortAddress(escrow.seller) }}</dd></div>
          <div class="flex justify-between gap-4"><dt class="text-slate-400">Token</dt><dd class="font-mono">{{ isNativeToken(escrow.token) ? 'Native (ETH)' : shortAddress(escrow.token) }}</dd></div>
          <div class="flex justify-between gap-4"><dt class="text-slate-400">Amount</dt><dd>{{ fmt(escrow.amount) }}</dd></div>
          <div class="flex justify-between gap-4"><dt class="text-slate-400">Protocol fee</dt><dd>{{ fmt(escrow.protocolFee) }}</dd></div>
          <div class="flex justify-between gap-4"><dt class="text-slate-400">Fee model</dt><dd>{{ FEE_MODEL_LABELS[escrow.feeModel] }}</dd></div>
          <div class="flex justify-between gap-4"><dt class="text-slate-400">Dispute fee</dt><dd>{{ formatAmount(escrow.disputeFee, 18, 'ETH') }}</dd></div>
        </dl>

        <dl class="space-y-2 rounded-xl border border-slate-800 bg-slate-900/60 p-4 text-sm">
          <div class="flex justify-between gap-4"><dt class="text-slate-400">Created</dt><dd>{{ formatTimestamp(escrow.createdAt) }}</dd></div>
          <div class="flex justify-between gap-4"><dt class="text-slate-400">Updated</dt><dd>{{ formatTimestamp(escrow.updatedAt) }}</dd></div>
          <div class="flex justify-between gap-4"><dt class="text-slate-400">Expiry</dt><dd>{{ escrow.expiry > 0n ? formatTimestamp(escrow.expiry) : 'None' }}</dd></div>
          <div class="flex justify-between gap-4"><dt class="text-slate-400">Description hash</dt><dd class="font-mono">{{ shortAddress(escrow.descriptionHash) }}</dd></div>
        </dl>
      </div>

      <section class="rounded-xl border border-slate-800 bg-slate-900/60 p-4">
        <h2 class="mb-3 text-sm font-semibold text-slate-200">Actions</h2>
        <div v-if="!wallet.isConnected" class="text-sm text-slate-400">Connect your wallet to act on this escrow.</div>
        <EscrowActions
          v-else
          :escrow="escrow"
          :account="wallet.account"
          :is-arbitrator="isArbitratorAccount"
          :pending="pending"
          :token-decimals="meta.decimals"
          :token-symbol="meta.symbol"
          @refresh="load"
        />
      </section>
    </template>
  </div>
</template>

<script setup lang="ts">
import {
  FEE_MODEL_LABELS,
  LIFECYCLE_STEPS,
  STATE_LABELS,
  EscrowState,
  formatAmount,
  formatTimestamp,
  isNativeToken,
  shortAddress,
  type EscrowData,
} from '~/utils/escrow'

const route = useRoute()
const wallet = useWalletStore()
const { fetchEscrow, fetchPending, isArbitrator } = useEscrows()
const { getMeta } = useToken()

const id = computed(() => route.params.id as string)

const escrow = ref<EscrowData | null>(null)
const meta = ref({ symbol: 'ETH', decimals: 18 })
const pending = ref(0n)
const isArbitratorAccount = ref(false)
const loading = ref(true)
const error = ref<string | null>(null)

const isTerminalOffPath = computed(
  () =>
    escrow.value?.state === EscrowState.DISPUTED ||
    escrow.value?.state === EscrowState.RESOLVED ||
    escrow.value?.state === EscrowState.CANCELLED,
)

function fmt(value: bigint) {
  return formatAmount(value, meta.value.decimals, meta.value.symbol)
}

async function load() {
  loading.value = true
  error.value = null
  try {
    const data = await fetchEscrow(BigInt(id.value))
    escrow.value = data
    meta.value = await getMeta(data.token)
    if (wallet.account) {
      pending.value = await fetchPending(wallet.account, data.token)
      isArbitratorAccount.value = await isArbitrator(wallet.account)
    } else {
      pending.value = 0n
      isArbitratorAccount.value = false
    }
  } catch (e) {
    error.value = parseContractError(e)
  } finally {
    loading.value = false
  }
}

onMounted(load)
watch(() => wallet.account, load)
</script>
