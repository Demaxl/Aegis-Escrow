<template>
  <NuxtLink
    :to="`/escrow/${escrow.id}`"
    class="block rounded-xl border border-slate-800 bg-slate-900/60 p-4 transition hover:border-slate-600"
  >
    <div class="mb-3 flex items-center justify-between">
      <span class="text-sm font-semibold text-slate-200">Escrow #{{ escrow.id.toString() }}</span>
      <EscrowStatusBadge :state="escrow.state" />
    </div>

    <dl class="space-y-1.5 text-sm">
      <div class="flex justify-between gap-4">
        <dt class="text-slate-400">Your role</dt>
        <dd class="capitalize">{{ role }}</dd>
      </div>
      <div class="flex justify-between gap-4">
        <dt class="text-slate-400">{{ counterpartyLabel }}</dt>
        <dd class="font-mono">{{ shortAddress(counterparty) }}</dd>
      </div>
      <div class="flex justify-between gap-4">
        <dt class="text-slate-400">Amount</dt>
        <dd class="font-medium">{{ amountLabel }}</dd>
      </div>
    </dl>
  </NuxtLink>
</template>

<script setup lang="ts">
import { escrowRole, formatAmount, shortAddress, type EscrowData } from '~/utils/escrow'

const props = defineProps<{ escrow: EscrowData; account: string | null }>()

const { getMeta } = useToken()

const role = computed(() => escrowRole(props.escrow, props.account))
const counterparty = computed(() => (role.value === 'seller' ? props.escrow.buyer : props.escrow.seller))
const counterpartyLabel = computed(() => (role.value === 'seller' ? 'Buyer' : 'Seller'))

const amountLabel = ref('...')
onMounted(async () => {
  const meta = await getMeta(props.escrow.token)
  amountLabel.value = formatAmount(props.escrow.amount, meta.decimals, meta.symbol)
})
</script>
