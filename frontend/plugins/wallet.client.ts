export default defineNuxtPlugin(() => {
  const wallet = useWalletStore()
  const auth = useAuthStore()
  wallet.init()

  // The SIWE tokens are issued for a specific wallet address. When the user
  // switches accounts in MetaMask (or disconnects), the persisted session still
  // belongs to the previous address, so drop it to avoid acting as the wrong
  // wallet against the backend.
  watch(
    () => wallet.account,
    (account) => {
      if (!auth.isAuthenticated) return
      const authed = auth.user?.wallet_address?.toLowerCase() ?? null
      if (!account || account.toLowerCase() !== authed) {
        auth.clearSession()
      }
    },
  )
})
