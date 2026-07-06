<template>
  <header class="border-b border-slate-800 bg-slate-900/50 backdrop-blur">
    <div class="mx-auto flex flex-col xs:flex-row max-w-5xl items-center justify-between gap-4 px-4 py-3 sm:px-6">
      <nav class="flex items-center gap-6">
        <NuxtLink to="/" class="text-lg font-bold text-emerald-400">{{ appName }}</NuxtLink>
        <NuxtLink to="/" class="text-sm text-slate-300 hover:text-white" active-class="text-white">
          Dashboard
        </NuxtLink>
        <NuxtLink to="/create" class="text-sm text-slate-300 hover:text-white" active-class="text-white">
          Create escrow
        </NuxtLink>
      </nav>
      <WalletConnectButton />
    </div>
  </header>
</template>

<script setup lang="ts">
const config = useRuntimeConfig()
const appName = config.public.appName
</script>
