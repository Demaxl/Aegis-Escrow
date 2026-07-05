<template>
  <form class="space-y-5" @submit.prevent>
    <div>
      <label class="mb-1 block text-sm text-slate-300">Seller address</label>
      <input
        v-model.trim="seller"
        type="text"
        placeholder="0x..."
        class="w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 font-mono text-sm"
      >
      <p v-if="seller && !sellerValid" class="mt-1 text-xs text-rose-400">Enter a valid address.</p>
    </div>

    <div>
      <label class="mb-1 block text-sm text-slate-300">Payment token</label>
      <div class="flex gap-3">
        <label class="flex items-center gap-2 text-sm">
          <input v-model="tokenType" type="radio" value="native"> Native (ETH)
        </label>
        <label class="flex items-center gap-2 text-sm">
          <input v-model="tokenType" type="radio" value="erc20"> ERC20
        </label>
      </div>
      <input
        v-if="tokenType === 'erc20'"
        v-model.trim="tokenAddress"
        type="text"
        placeholder="Token contract 0x..."
        class="mt-2 w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 font-mono text-sm"
      >
    </div>

    <div>
      <label class="mb-1 block text-sm text-slate-300">Amount ({{ tokenMeta.symbol }})</label>
      <input
        v-model.trim="amount"
        type="text"
        inputmode="decimal"
        placeholder="0.0"
        class="w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm"
      >
    </div>

    <div>
      <label class="mb-1 block text-sm text-slate-300">Order description</label>
      <textarea
        v-model="description"
        rows="3"
        placeholder="What is being purchased?"
        class="w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm"
      />
      <p class="mt-1 text-xs text-slate-500">Only the keccak256 hash is stored on-chain.</p>
    </div>

    <div class="grid gap-4 sm:grid-cols-2">
      <div>
        <label class="mb-1 block text-sm text-slate-300">Fee model</label>
        <select v-model.number="feeModel" class="w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm">
          <option v-for="(fmLabel, fm) in FEE_MODEL_LABELS" :key="fm" :value="Number(fm)">{{ fmLabel }}</option>
        </select>
      </div>
      <div>
        <label class="mb-1 block text-sm text-slate-300">Expiry (optional)</label>
        <input
          v-model="expiry"
          type="datetime-local"
          class="w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm"
        >
      </div>
    </div>

    <div v-if="amountWei > 0n" class="rounded-lg border border-slate-800 bg-slate-900/60 p-3 text-sm">
      <div class="flex justify-between"><span class="text-slate-400">Protocol fee ({{ feeBpsLabel }})</span><span>{{ format(protocolFee) }}</span></div>
      <div class="flex justify-between font-medium"><span class="text-slate-300">Buyer funds</span><span>{{ format(funding) }}</span></div>
    </div>

    <TxButton
      label="Create escrow"
      pending-label="Creating..."
      :disabled="!canSubmit"
      :submit="submit"
      @error="onError"
    />
    <p v-if="!wallet.isConnected" class="text-xs text-amber-400">Connect your wallet to create an escrow.</p>
    <p v-else-if="!wallet.isCorrectNetwork" class="text-xs text-amber-400">Switch to the expected network first.</p>
  </form>
</template>

<script setup lang="ts">
import { ZeroHash, isAddress, keccak256, parseUnits, toUtf8Bytes } from 'ethers'
import {
  FEE_MODEL_LABELS,
  FeeModel,
  NATIVE_TOKEN,
  computeFundingRequired,
  formatAmount,
} from '~/utils/escrow'

const wallet = useWalletStore()
const { readContract, writeContract } = useEscrowFactory()
const { getMeta } = useToken()

const seller = ref('')
const tokenType = ref<'native' | 'erc20'>('native')
const tokenAddress = ref('')
const amount = ref('')
const description = ref('')
const feeModel = ref<FeeModel>(FeeModel.BUYER_PAYS)
const expiry = ref('')

const protocolFeeBps = ref(0n)
onMounted(async () => {
  try {
    protocolFeeBps.value = await readContract().protocolFeeBps()
  } catch {
    protocolFeeBps.value = 0n
  }
})

const tokenMeta = ref({ symbol: 'ETH', decimals: 18 })
watchEffect(async () => {
  if (tokenType.value === 'native') {
    tokenMeta.value = { symbol: 'ETH', decimals: 18 }
  } else if (isAddress(tokenAddress.value)) {
    tokenMeta.value = await getMeta(tokenAddress.value)
  }
})

const sellerValid = computed(() => isAddress(seller.value))
const tokenValid = computed(() => tokenType.value === 'native' || isAddress(tokenAddress.value))

const amountWei = computed(() => {
  try {
    return amount.value ? parseUnits(amount.value, tokenMeta.value.decimals) : 0n
  } catch {
    return 0n
  }
})

const protocolFee = computed(() => (amountWei.value * protocolFeeBps.value) / 10000n)
const funding = computed(() => computeFundingRequired(amountWei.value, protocolFee.value, feeModel.value))
const feeBpsLabel = computed(() => `${Number(protocolFeeBps.value) / 100}%`)

const canSubmit = computed(
  () => wallet.isConnected && wallet.isCorrectNetwork && sellerValid.value && tokenValid.value && amountWei.value > 0n,
)

function format(value: bigint) {
  return formatAmount(value, tokenMeta.value.decimals, tokenMeta.value.symbol)
}

function onError() {
  /* error surfaced by TxButton */
}

async function submit() {
  const token = tokenType.value === 'native' ? NATIVE_TOKEN : tokenAddress.value
  const descriptionHash = description.value ? keccak256(toUtf8Bytes(description.value)) : ZeroHash
  const expiryUnix = expiry.value ? BigInt(Math.floor(new Date(expiry.value).getTime() / 1000)) : 0n

  const contract = await writeContract()
  const tx = await contract.createEscrow(seller.value, token, amountWei.value, descriptionHash, feeModel.value, expiryUnix)
  const receipt = await tx.wait()

  const created = receipt.logs
    .map((log: { topics: readonly string[]; data: string }) => {
      try {
        return contract.interface.parseLog(log)
      } catch {
        return null
      }
    })
    .find((parsed: { name: string } | null) => parsed?.name === 'EscrowCreated')

  const id = created?.args?.id as bigint | undefined
  await navigateTo(id !== undefined ? `/escrow/${id.toString()}` : '/')
}
</script>
