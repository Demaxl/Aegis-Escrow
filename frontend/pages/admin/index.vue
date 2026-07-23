<template>
  <div class="space-y-6">
    <div class="flex items-center justify-between gap-4">
      <div>
        <h1 class="text-2xl font-bold">Admin</h1>
        <p class="text-sm text-slate-400">Manage on-chain arbitrator roles and sync them to the backend.</p>
      </div>
      <NuxtLink to="/" class="text-sm text-slate-400 hover:text-slate-200">&larr; Dashboard</NuxtLink>
    </div>

    <div v-if="!wallet.isConnected" class="text-sm text-slate-400">
      Connect the admin wallet to manage arbitrators.
    </div>

    <div v-else-if="checkingAdmin" class="text-sm text-slate-400">Checking admin role...</div>

    <div v-else-if="!isAdmin" class="rounded-lg border border-amber-500/30 bg-amber-500/10 p-4 text-sm text-amber-200">
      The connected wallet does not hold <span class="font-mono">DEFAULT_ADMIN_ROLE</span> on ArbitratorRegistry.
    </div>

    <template v-else>
      <div v-if="!auth.isAuthenticated" class="rounded-lg border border-slate-800 bg-slate-900/60 p-4">
        <p class="mb-3 text-sm text-slate-300">
          Sign in with Ethereum so grants/revokes can sync the arbitrator role to the backend API.
        </p>
        <button
          type="button"
          class="rounded-lg bg-emerald-600 px-4 py-2 text-sm font-medium hover:bg-emerald-500 disabled:opacity-50"
          :disabled="signingIn"
          @click="signInForAdmin"
        >
          {{ signingIn ? 'Signing in...' : 'Sign in with Ethereum' }}
        </button>
        <p v-if="auth.error" class="mt-2 text-sm text-rose-400">{{ auth.error }}</p>
      </div>

      <template v-else>
        <section class="rounded-xl border border-slate-800 bg-slate-900/60 p-4">
          <h2 class="mb-3 text-sm font-semibold text-slate-200">Grant arbitrator</h2>
          <form class="flex flex-col gap-3 sm:flex-row sm:items-start" @submit.prevent>
            <div class="min-w-0 flex-1">
              <input
                v-model.trim="grantAddress"
                type="text"
                placeholder="0x..."
                class="w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 font-mono text-sm"
              >
              <p v-if="grantAddress && !grantValid" class="mt-1 text-xs text-rose-400">Enter a valid address.</p>
            </div>
            <TxButton
              label="Grant"
              pending-label="Granting..."
              :disabled="!grantValid || !wallet.isCorrectNetwork"
              :submit="submitGrant"
              @success="onMutationSuccess"
            />
          </form>
          <p v-if="!wallet.isCorrectNetwork" class="mt-2 text-xs text-amber-400">Switch to the expected network first.</p>
        </section>

        <section class="rounded-xl border border-slate-800 bg-slate-900/60 p-4">
          <div class="mb-3 flex items-center justify-between gap-3">
            <h2 class="text-sm font-semibold text-slate-200">Active arbitrators</h2>
            <button
              type="button"
              class="text-xs text-slate-400 hover:text-slate-200"
              :disabled="loading"
              @click="load"
            >
              Refresh
            </button>
          </div>

          <p v-if="error" class="mb-3 text-sm text-rose-400">{{ error }}</p>
          <p v-if="loading" class="text-sm text-slate-400">Loading arbitrators...</p>
          <p v-else-if="!arbitrators.length" class="text-sm text-slate-500">No active arbitrators yet.</p>

          <ul v-else class="divide-y divide-slate-800">
            <li
              v-for="address in arbitrators"
              :key="address"
              class="flex flex-col gap-3 py-3 first:pt-0 last:pb-0 sm:flex-row sm:items-center sm:justify-between"
            >
              <span class="font-mono text-sm text-slate-200">{{ address }}</span>
              <TxButton
                label="Revoke"
                pending-label="Revoking..."
                variant="danger"
                :disabled="!wallet.isCorrectNetwork"
                :submit="() => submitRevoke(address)"
                @success="onMutationSuccess"
              />
            </li>
          </ul>
        </section>
      </template>
    </template>
  </div>
</template>

<script setup lang="ts">
import { parseWalletAddress } from '~/utils/arbitratorAdmin'

definePageMeta({
  middleware: 'require-role',
  roles: ['admin'],
})

const wallet = useWalletStore()
const auth = useAuthStore()
const { signIn } = useAuth()
const { isRegistryAdmin, listArbitrators, grantArbitrator, revokeArbitrator } = useArbitratorAdmin()

const isAdmin = ref(false)
const checkingAdmin = ref(true)
const arbitrators = ref<string[]>([])
const loading = ref(false)
const signingIn = ref(false)
const error = ref<string | null>(null)
const grantAddress = ref('')

const grantValid = computed(() => parseWalletAddress(grantAddress.value) !== null)

async function refreshAdmin() {
  checkingAdmin.value = true
  try {
    if (!wallet.account) {
      isAdmin.value = false
      arbitrators.value = []
      return
    }
    isAdmin.value = await isRegistryAdmin(wallet.account)
    if (isAdmin.value && auth.isAuthenticated) await load()
    else arbitrators.value = []
  } finally {
    checkingAdmin.value = false
  }
}

async function load() {
  loading.value = true
  error.value = null
  try {
    arbitrators.value = await listArbitrators()
  } catch (e) {
    error.value = e instanceof Error ? e.message : 'Failed to load arbitrators.'
    arbitrators.value = []
  } finally {
    loading.value = false
  }
}

async function signInForAdmin() {
  signingIn.value = true
  try {
    await signIn()
    await load()
  } catch {
    // Error surfaced via auth.error
  } finally {
    signingIn.value = false
  }
}

async function submitGrant() {
  await grantArbitrator(grantAddress.value)
  grantAddress.value = ''
}

async function submitRevoke(address: string) {
  await revokeArbitrator(address)
}

async function onMutationSuccess() {
  await load()
}

watch(() => wallet.account, refreshAdmin, { immediate: true })
watch(() => auth.isAuthenticated, (ok) => {
  if (ok && isAdmin.value) void load()
})
</script>
