<template>
  <div class="space-y-8">
    <section class="flex items-center justify-between">
      <div>
        <h1 class="text-2xl font-bold">Your escrows</h1>
        <p class="text-sm text-slate-400">Track and act on the escrows you are part of.</p>
      </div>
      <NuxtLink to="/create"
        class="rounded-lg bg-emerald-500 px-4 py-2 text-sm font-semibold text-slate-950 hover:bg-emerald-400">
        + Create escrow
      </NuxtLink>
    </section>

    <div v-if="!wallet.isConnected" class="rounded-xl border border-slate-800 bg-slate-900/60 p-8 text-center">
      <p class="mb-4 text-slate-300">Connect your wallet to view your escrows.</p>
      <WalletConnectButton class="inline-flex justify-center" />
    </div>

    <template v-else>
      <section v-if="pendingBalances.length" class="rounded-xl border border-emerald-500/30 bg-emerald-500/5 p-4">
        <h2 class="mb-3 text-sm font-semibold text-emerald-300">Withdrawable balances</h2>
        <div class="space-y-3">
          <div v-for="bal in pendingBalances" :key="bal.token" class="flex items-center justify-between gap-4">
            <span class="text-sm">{{ bal.label }}</span>
            <TxButton label="Withdraw" :submit="() => withdraw(bal.token)" @success="load" />
          </div>
        </div>
      </section>

      <div v-if="loading" class="text-sm text-slate-400">Loading escrows...</div>
      <div v-else-if="error" class="text-sm text-rose-400">{{ error }}</div>
      <div v-else-if="!escrows.length"
        class="rounded-xl border border-slate-800 bg-slate-900/60 p-8 text-center text-slate-400">
        You have no escrows yet.
      </div>
      <div v-else class="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        <EscrowCard v-for="escrow in escrows" :key="escrow.id.toString()" :escrow="escrow" :account="wallet.account" />
      </div>
    </template>
  </div>
</template>

<script setup lang="ts">
import { formatAmount, type EscrowData } from '~/utils/escrow'

const wallet = useWalletStore()
const { fetchMyEscrows, fetchPendingBalances } = useEscrows()
const { writeContract } = useEscrowFactory()
const { getMeta } = useToken()

const escrows = ref<EscrowData[]>([])
const pendingBalances = ref<{ token: string; label: string }[]>([])
const loading = ref(false)
const error = ref<string | null>(null)

async function load() {
  if (!wallet.account) {
    escrows.value = []
    pendingBalances.value = []
    return
  }
  loading.value = true
  error.value = null
  try {
    const list = await fetchMyEscrows(wallet.account)
    escrows.value = list

    const tokens = list.map((e) => e.token)
    const balances = await fetchPendingBalances(wallet.account, tokens)
    pendingBalances.value = await Promise.all(
      balances.map(async (b) => {
        const meta = await getMeta(b.token)
        return { token: b.token, label: formatAmount(b.amount, meta.decimals, meta.symbol) }
      }),
    )
  } catch (e) {
    error.value = parseContractError(e)
  } finally {
    loading.value = false
  }
}

async function withdraw(token: string) {
  const contract = await writeContract()
  const tx = await contract.withdraw(token)
  await tx.wait()
}

onMounted(load)
watch(() => wallet.account, load)
</script>
