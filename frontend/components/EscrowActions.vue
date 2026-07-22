<template>
  <div class="space-y-4">
    <div v-if="lifecycleActions.length" class="flex flex-wrap gap-3">
      <TxButton
        v-for="action in lifecycleActions"
        :key="action"
        :label="ACTION_META[action].label"
        :variant="ACTION_META[action].variant"
        :submit="() => runAction(action)"
        @success="emit('refresh')"
      />
    </div>

    <DisputeResolvePanel
      v-if="showResolve"
      :escrow="escrow"
      :dispute-id="disputeId"
      @refresh="emit('refresh')"
    />

    <div v-if="pending > 0n" class="rounded-lg border border-emerald-500/30 bg-emerald-500/5 p-4">
      <div class="mb-2 flex items-center justify-between text-sm">
        <span class="text-emerald-300">Withdrawable balance</span>
        <span class="font-medium">{{ pendingLabel }}</span>
      </div>
      <TxButton label="Withdraw" :submit="withdraw" @success="emit('refresh')" />
    </div>

    <p v-if="!hasAnything" class="text-sm text-slate-500">No actions available for your role in this state.</p>
  </div>
</template>

<script setup lang="ts">
import {
  type EscrowActionKey,
  type EscrowData,
  availableActions,
  formatAmount,
} from '~/utils/escrow'

const props = defineProps<{
  escrow: EscrowData
  account: string | null
  isArbitrator: boolean
  pending: bigint
  tokenDecimals: number
  tokenSymbol: string
  disputeId?: number | null
}>()

const emit = defineEmits<{ refresh: [] }>()

const { writeContract } = useEscrowFactory()

const ACTION_META: Record<EscrowActionKey, { label: string; variant: 'primary' | 'secondary' | 'danger' }> = {
  fund: { label: 'Fund escrow', variant: 'primary' },
  cancel: { label: 'Cancel', variant: 'secondary' },
  accept: { label: 'Accept', variant: 'primary' },
  reject: { label: 'Reject', variant: 'danger' },
  markDelivered: { label: 'Mark delivered', variant: 'primary' },
  confirmReceipt: { label: 'Confirm receipt', variant: 'primary' },
  raiseDispute: { label: 'Raise dispute', variant: 'danger' },
  resolve: { label: 'Resolve', variant: 'danger' },
}

const actions = computed(() => availableActions(props.escrow, props.account, props.isArbitrator))
const lifecycleActions = computed(() => actions.value.filter((a) => a !== 'resolve'))
const showResolve = computed(() => actions.value.includes('resolve'))

const pendingLabel = computed(() => formatAmount(props.pending, props.tokenDecimals, props.tokenSymbol))
const hasAnything = computed(() => lifecycleActions.value.length > 0 || showResolve.value || props.pending > 0n)

const funding = computed(() =>
  computeFundingRequired(props.escrow.amount, props.escrow.protocolFee, props.escrow.feeModel),
)

async function fund() {
  const wallet = useWalletStore()
  const contract = await writeContract()
  if (isNativeToken(props.escrow.token)) {
    const tx = await contract.fundEscrow(props.escrow.id, { value: funding.value })
    await tx.wait()
    return
  }

  const { Contract } = await import('ethers')
  const { erc20Abi } = await import('~/abis/erc20')
  const signer = await wallet.getSigner()
  const owner = await signer.getAddress()
  const erc20 = new Contract(props.escrow.token, erc20Abi, signer)
  const allowance: bigint = await erc20.allowance(owner, contract.target)
  if (allowance < funding.value) {
    const approveTx = await erc20.approve(contract.target, funding.value)
    await approveTx.wait()
  }
  const tx = await contract.fundEscrow(props.escrow.id)
  await tx.wait()
}

async function simpleCall(method: 'acceptEscrow' | 'rejectEscrow' | 'markDelivered' | 'confirmReceipt' | 'cancelEscrow') {
  const contract = await writeContract()
  const tx = await contract[method](props.escrow.id)
  await tx.wait()
}

async function raiseDispute() {
  const contract = await writeContract()
  const tx = await contract.raiseDispute(props.escrow.id, { value: props.escrow.disputeFee })
  const receipt = await tx.wait()

  const { ensureAuthenticated, auth } = useAuth()
  const { createDispute } = useDispute()
  try {
    if (!auth.isAuthenticated) {
      await ensureAuthenticated()
    }
    await createDispute({
      escrow_id: props.escrow.id,
      buyer_address: props.escrow.buyer,
      seller_address: props.escrow.seller,
      raised_by: props.account!,
      tx_hash: receipt?.hash ?? tx.hash,
    })
  } catch (e) {
    console.error('Failed to register off-chain dispute record:', e)
  }
}

async function withdraw() {
  const contract = await writeContract()
  const tx = await contract.withdraw(props.escrow.token)
  await tx.wait()
}

async function runAction(action: EscrowActionKey) {
  switch (action) {
    case 'fund':
      return fund()
    case 'accept':
      return simpleCall('acceptEscrow')
    case 'reject':
      return simpleCall('rejectEscrow')
    case 'markDelivered':
      return simpleCall('markDelivered')
    case 'confirmReceipt':
      return simpleCall('confirmReceipt')
    case 'cancel':
      return simpleCall('cancelEscrow')
    case 'raiseDispute':
      return raiseDispute()
    default:
      break
  }
}
</script>
