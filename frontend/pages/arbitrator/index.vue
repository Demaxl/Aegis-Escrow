<template>
  <div class="space-y-6">
    <div class="flex items-center justify-between gap-4">
      <div>
        <h1 class="text-2xl font-bold">Arbitrator dashboard</h1>
        <p class="text-sm text-slate-400">Open disputes and your assigned cases.</p>
      </div>
      <NuxtLink to="/" class="text-sm text-slate-400 hover:text-slate-200">&larr; Dashboard</NuxtLink>
    </div>

    <div v-if="!wallet.isConnected" class="text-sm text-slate-400">
      Connect your wallet to view arbitrator disputes.
    </div>

    <template v-else>
      <div v-if="authNeeded" class="rounded-lg border border-slate-800 bg-slate-900/60 p-4">
        <p class="mb-3 text-sm text-slate-300">Sign in with your wallet to access dispute assignments.</p>
        <button
          type="button"
          class="rounded-lg bg-emerald-600 px-4 py-2 text-sm font-medium hover:bg-emerald-500 disabled:opacity-50"
          :disabled="signingIn"
          @click="signInAndLoad"
        >
          {{ signingIn ? 'Signing in...' : 'Sign in' }}
        </button>
      </div>

      <p v-if="error" class="text-sm text-rose-400">{{ error }}</p>
      <p v-if="loading" class="text-sm text-slate-400">Loading disputes...</p>

      <div v-else-if="disputes.length" class="space-y-4">
        <ArbitratorDisputeCard
          v-for="dispute in disputes"
          :key="dispute.id"
          :dispute="dispute"
          :can-claim="dispute.status === 'open' && !dispute.assigned_arbitrator"
          @updated="replaceDispute"
        />
      </div>
      <p v-else-if="!authNeeded && !loading" class="text-sm text-slate-500">No open or assigned disputes.</p>
    </template>
  </div>
</template>

<script setup lang="ts">
import type { DisputeRecord } from '~/utils/dispute'

definePageMeta({
  middleware: 'require-role',
  roles: ['arbitrator', 'admin'],
})

const wallet = useWalletStore()
const auth = useAuthStore()
const { signIn } = useAuth()
const { listArbitratorDisputes } = useDispute()

const disputes = ref<DisputeRecord[]>([])
const loading = ref(false)
const signingIn = ref(false)
const error = ref<string | null>(null)

const authNeeded = computed(() => !auth.isAuthenticated)

function replaceDispute(updated: DisputeRecord) {
  disputes.value = disputes.value.map((item) => (item.id === updated.id ? updated : item))
}

async function load() {
  loading.value = true
  error.value = null
  try {
    disputes.value = await listArbitratorDisputes()
  } catch (e) {
    error.value = e instanceof Error ? e.message : 'Failed to load disputes.'
  } finally {
    loading.value = false
  }
}

async function signInAndLoad() {
  signingIn.value = true
  try {
    await signIn()
    await load()
  } catch (e) {
    error.value = e instanceof Error ? e.message : 'Sign in failed.'
  } finally {
    signingIn.value = false
  }
}

onMounted(async () => {
  if (auth.isAuthenticated) {
    await load()
  }
})
</script>
