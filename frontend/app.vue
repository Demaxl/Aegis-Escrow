<template>
  <UApp>
    <div class="min-h-screen bg-slate-950 text-slate-100 flex flex-col">
      <AppHeader />
      <main class="flex-1 w-full max-w-5xl mx-auto px-4 sm:px-6 py-8">
        <NuxtPage />
      </main>
      <footer class="border-t border-slate-800 py-4 text-center text-xs text-slate-500">
        {{ appName }} - decentralized escrow
      </footer>
    </div>
  </UApp>
</template>

<script setup lang="ts">
const config = useRuntimeConfig()
const appName = config.public.appName

useHead({
  title: appName,
  meta: [{ name: 'description', content: 'Decentralized escrow platform for secure peer-to-peer transactions.' }],
})

// onMounted(() => {
//   if (import.meta.dev) {
//     window.aegis = useEscrowFactory()
//   }
// })
</script>
