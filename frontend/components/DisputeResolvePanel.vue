<template>
  <div class="rounded-lg border border-rose-500/30 bg-rose-500/5 p-4">
    <h3 class="mb-3 text-sm font-semibold text-rose-300">Resolve dispute (arbitrator)</h3>
    <div class="space-y-3">
      <div>
        <label class="mb-1 block text-xs text-slate-400">Resolution</label>
        <select v-model.number="resolution" class="w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm">
          <option v-for="(rLabel, r) in RESOLUTION_LABELS" :key="r" :value="Number(r)">{{ rLabel }}</option>
        </select>
      </div>
      <div v-if="resolution === Resolution.SPLIT">
        <label class="mb-1 block text-xs text-slate-400">Buyer share (basis points, 0-10000)</label>
        <input
          v-model.number="splitBps"
          type="number"
          min="0"
          max="10000"
          class="w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm"
        >
      </div>
      <TxButton label="Submit resolution" variant="danger" :submit="submit" @success="emit('refresh')" />
    </div>
  </div>
</template>

<script setup lang="ts">
import { RESOLUTION_LABELS, Resolution, type EscrowData } from '~/utils/escrow'

const props = defineProps<{
  escrow: EscrowData
  disputeId?: number | null
}>()
const emit = defineEmits<{ refresh: [] }>()

const { writeContract } = useEscrowFactory()
const { ensureAuthenticated, auth } = useAuth()
const { updateDispute } = useDispute()

const resolution = ref<Resolution>(Resolution.REFUND_BUYER)
const splitBps = ref(5000)

async function submit() {
  const bps = resolution.value === Resolution.SPLIT ? BigInt(splitBps.value) : 0n
  const contract = await writeContract()
  const tx = await contract.resolveDispute(props.escrow.id, resolution.value, bps)
  await tx.wait()

  if (!props.disputeId) return
  try {
    if (!auth.isAuthenticated) {
      await ensureAuthenticated()
    }
    await updateDispute(props.disputeId, {
      status: 'resolved',
      resolution: resolution.value,
      split_bps: resolution.value === Resolution.SPLIT ? splitBps.value : undefined,
    })
  } catch (e) {
    console.error('Failed to update off-chain dispute record:', e)
  }
}
</script>
