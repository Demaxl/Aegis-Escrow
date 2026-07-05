<template>
  <div class="flex items-center w-full xs:w-auto sm gap-2 ">
    <button v-if="!wallet.isConnected" type="button"
      class="rounded-lg bg-emerald-500 px-4 py-2 text-sm block w-full xs:w-auto font-semibold text-slate-950 hover:bg-emerald-400 disabled:opacity-60"
      :disabled="wallet.connecting" @click="wallet.connect()">
      {{ wallet.connecting ? 'Connecting...' : 'Connect wallet' }}
    </button>

    <template v-else>
      <button v-if="!wallet.isCorrectNetwork" type="button"
        class="rounded-lg bg-amber-500 px-3 py-2 text-sm font-semibold text-slate-950 hover:bg-amber-400"
        @click="wallet.switchNetwork()">
        Wrong network - switch
      </button>
      <div class="flex items-center gap-2 rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm">
        <span class="h-2 w-2 rounded-full bg-emerald-400" />
        <span class="font-mono">{{ shortAddress(wallet.account) }}</span>
        <button type="button" class="text-slate-400 hover:text-slate-200" title="Disconnect"
          @click="wallet.disconnect()">
          x
        </button>
      </div>
    </template>

    <UModal v-model:open="showError" title="Wallet connection error" :ui="{ footer: 'justify-end' }">
      <template #body>
        <div class="flex items-start gap-3">
          <UIcon name="i-lucide-triangle-alert" class="mt-0.5 size-5 shrink-0 text-red-400" />
          <p class="text-sm text-slate-300">
            {{ wallet.error }}
          </p>
        </div>
      </template>

      <template #footer="{ close }">
        <UButton label="Dismiss" color="neutral" variant="outline" @click="close" />
      </template>
    </UModal>
  </div>
</template>

<script setup lang="ts">
import { shortAddress } from '~/utils/escrow'

const wallet = useWalletStore()

const showError = computed({
  get: () => wallet.error !== null,
  set: (value) => {
    if (!value) wallet.error = null
  },
})
</script>
