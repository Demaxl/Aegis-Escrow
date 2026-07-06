<template>
  <span
    class="inline-flex items-center rounded-full px-2.5 py-0.5 text-xs font-medium"
    :class="badgeClass"
  >
    {{ label }}
  </span>
</template>

<script setup lang="ts">
import { EscrowState, STATE_BADGE_CLASSES, STATE_LABELS } from '~/utils/escrow'

const props = defineProps<{ state: EscrowState }>()

const label = computed(() => STATE_LABELS[props.state] ?? 'Unknown')
const badgeClass = computed(() => STATE_BADGE_CLASSES[props.state] ?? 'bg-slate-800 text-slate-300')
</script>
