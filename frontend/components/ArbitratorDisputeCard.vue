<template>
  <article class="rounded-xl border border-slate-800 bg-slate-900/60 p-4">
    <div class="mb-3 flex flex-wrap items-center justify-between gap-3">
      <div>
        <h2 class="font-semibold text-slate-100">Escrow #{{ dispute.escrow_id }}</h2>
        <p class="text-xs text-slate-400">Dispute #{{ dispute.id }} · {{ dispute.status }}</p>
      </div>
      <span
        class="rounded-full px-3 py-1 text-xs capitalize"
        :class="statusClass"
      >
        {{ dispute.status }}
      </span>
    </div>

    <dl class="mb-4 grid gap-2 text-sm sm:grid-cols-2">
      <div><dt class="text-slate-400">Buyer</dt><dd class="font-mono">{{ shortAddress(dispute.buyer_address) }}</dd></div>
      <div><dt class="text-slate-400">Seller</dt><dd class="font-mono">{{ shortAddress(dispute.seller_address) }}</dd></div>
      <div><dt class="text-slate-400">Raised by</dt><dd class="font-mono">{{ shortAddress(dispute.raised_by) }}</dd></div>
      <div>
        <dt class="text-slate-400">Arbitrator</dt>
        <dd class="font-mono">
          {{ dispute.assigned_arbitrator ? shortAddress(dispute.assigned_arbitrator.wallet_address) : 'Unassigned' }}
        </dd>
      </div>
    </dl>

    <div class="flex flex-wrap gap-2">
      <button
        v-if="canClaim"
        type="button"
        class="rounded-lg bg-emerald-600 px-3 py-2 text-sm font-medium hover:bg-emerald-500 disabled:opacity-50"
        :disabled="claiming"
        @click="claim"
      >
        {{ claiming ? 'Claiming...' : 'Claim dispute' }}
      </button>
      <NuxtLink
        :to="`/escrow/${dispute.escrow_id}`"
        class="rounded-lg border border-slate-700 px-3 py-2 text-sm text-slate-200 hover:bg-slate-800"
      >
        Open escrow
      </NuxtLink>
    </div>
    <p v-if="error" class="mt-3 text-sm text-rose-400">{{ error }}</p>
  </article>
</template>

<script setup lang="ts">
import { shortAddress } from '~/utils/escrow'
import type { DisputeRecord } from '~/utils/dispute'

const props = defineProps<{
  dispute: DisputeRecord
  canClaim?: boolean
}>()

const emit = defineEmits<{
  updated: [dispute: DisputeRecord]
}>()

const { claimDispute } = useDispute()

const claiming = ref(false)
const error = ref<string | null>(null)

const statusClass = computed(() => {
  switch (props.dispute.status) {
    case 'open':
      return 'bg-amber-500/15 text-amber-300'
    case 'assigned':
      return 'bg-sky-500/15 text-sky-300'
    case 'resolved':
      return 'bg-emerald-500/15 text-emerald-300'
    default:
      return 'bg-slate-700 text-slate-300'
  }
})

async function claim() {
  claiming.value = true
  error.value = null
  try {
    const updated = await claimDispute(props.dispute.id)
    emit('updated', updated)
  } catch (e) {
    error.value = e instanceof Error ? e.message : 'Failed to claim dispute.'
  } finally {
    claiming.value = false
  }
}
</script>
