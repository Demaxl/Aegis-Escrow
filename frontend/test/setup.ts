import * as vue from 'vue'

// Nuxt auto-imports these Vue composition helpers in the app; expose them
// globally so single-file components can be mounted under plain Vitest.
Object.assign(globalThis, {
  computed: vue.computed,
  ref: vue.ref,
  reactive: vue.reactive,
  watch: vue.watch,
  watchEffect: vue.watchEffect,
  onMounted: vue.onMounted,
  onBeforeUnmount: vue.onBeforeUnmount,
  nextTick: vue.nextTick,
})
