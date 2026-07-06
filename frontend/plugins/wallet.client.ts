export default defineNuxtPlugin(() => {
  const wallet = useWalletStore()
  wallet.init()
})
