<template>
  <header class="border-b border-slate-800 bg-slate-900/50 backdrop-blur">
    <div class="mx-auto flex flex-col xs:flex-row max-w-5xl items-center justify-between gap-4 px-4 py-3 sm:px-6">
      <nav class="flex flex-wrap items-center gap-6">
        <NuxtLink to="/" class="flex items-center gap-2 text-lg font-bold text-emerald-400">
          <img src="/icon.png" alt="" width="28" height="28" class="size-7 rounded-md" />
          <span>{{ appName }}</span>
        </NuxtLink>
        <NuxtLink to="/" class="text-sm text-slate-300 hover:text-white" active-class="text-white">
          Dashboard
        </NuxtLink>
        <NuxtLink to="/create" class="text-sm text-slate-300 hover:text-white" active-class="text-white">
          Create escrow
        </NuxtLink>
        <NuxtLink
          v-if="showArbitratorLink"
          to="/arbitrator"
          class="text-sm text-slate-300 hover:text-white"
          active-class="text-white"
        >
          Arbitrator pool
        </NuxtLink>
        <NuxtLink
          v-if="showAdminLink"
          to="/admin"
          class="text-sm text-slate-300 hover:text-white"
          active-class="text-white"
        >
          Admin
        </NuxtLink>
      </nav>
      <WalletConnectButton />
    </div>
  </header>
</template>

<script setup lang="ts">
const config = useRuntimeConfig()
const appName = config.public.appName
const wallet = useWalletStore()
const { isArbitrator } = useEscrows()
const { isRegistryAdmin } = useArbitratorAdmin()

const showArbitratorLink = ref(false)
const showAdminLink = ref(false)
let refreshSeq = 0

async function refreshRoleLinks() {
  const seq = ++refreshSeq
  const account = wallet.account
  if (!account) {
    if (seq === refreshSeq) {
      showArbitratorLink.value = false
      showAdminLink.value = false
    }
    return
  }

  const [arbitrator, admin] = await Promise.all([
    isArbitrator(account),
    isRegistryAdmin(account),
  ])

  if (seq === refreshSeq) {
    showArbitratorLink.value = arbitrator
    showAdminLink.value = admin
  }
}

watch(() => wallet.account, refreshRoleLinks, { immediate: true })
</script>
