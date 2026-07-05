<template>
  <div class="flex flex-col gap-1">
    <button
      type="button"
      class="rounded-lg px-4 py-2 text-sm font-semibold disabled:opacity-50"
      :class="variantClass"
      :disabled="pending || disabled"
      @click="run"
    >
      {{ pending ? pendingLabel : label }}
    </button>
    <p v-if="errorMsg" class="text-xs text-rose-400">{{ errorMsg }}</p>
  </div>
</template>

<script setup lang="ts">
type Variant = 'primary' | 'secondary' | 'danger'

const props = withDefaults(
  defineProps<{
    label: string
    submit: () => Promise<void>
    variant?: Variant
    disabled?: boolean
    pendingLabel?: string
  }>(),
  { variant: 'primary', disabled: false, pendingLabel: 'Confirming...' },
)

const emit = defineEmits<{ success: []; error: [message: string] }>()

const pending = ref(false)
const errorMsg = ref<string | null>(null)

const variantClass = computed(() => {
  switch (props.variant) {
    case 'secondary':
      return 'border border-slate-600 bg-slate-800 text-slate-100 hover:bg-slate-700'
    case 'danger':
      return 'bg-rose-500 text-white hover:bg-rose-400'
    default:
      return 'bg-emerald-500 text-slate-950 hover:bg-emerald-400'
  }
})

async function run() {
  errorMsg.value = null
  pending.value = true
  try {
    await props.submit()
    emit('success')
  } catch (e) {
    const message = parseContractError(e)
    errorMsg.value = message
    emit('error', message)
  } finally {
    pending.value = false
  }
}
</script>
