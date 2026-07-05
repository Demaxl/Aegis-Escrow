import tailwindcss from "@tailwindcss/vite";

// https://nuxt.com/docs/api/configuration/nuxt-config
export default defineNuxtConfig({
  compatibilityDate: '2025-05-28',
  devtools: { enabled: true },
  css: ['~/assets/css/main.css'],
  modules: ['@pinia/nuxt', '@vueuse/nuxt', '@nuxt/ui'],
  typescript: {
    tsConfig: {
      compilerOptions: {
        // ethers `Contract` methods are exposed via an index signature; Nuxt 4
        // flipped `noUncheckedIndexedAccess` on by default, which would flag
        // every runtime-safe contract call. Keep the pre-v4 behavior.
        noUncheckedIndexedAccess: false,
      },
    },
  },
  vite: {
    plugins: [
      tailwindcss()
    ],
  },
  runtimeConfig: {
    public: {
      appName: process.env.NUXT_PUBLIC_APP_NAME || 'Aegis Escrow',
      rpcUrl: process.env.NUXT_PUBLIC_RPC_URL || 'http://127.0.0.1:8545',
      backendUrl: process.env.NUXT_PUBLIC_BACKEND_URL || 'http://127.0.0.1:8000',
      chainId: Number(process.env.NUXT_PUBLIC_CHAIN_ID || 31337),
      escrowFactoryAddress:
        process.env.NUXT_PUBLIC_ESCROW_FACTORY_ADDRESS || '0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512',
      arbitratorRegistryAddress:
        process.env.NUXT_PUBLIC_ARBITRATOR_REGISTRY_ADDRESS || '0x5FbDB2315678afecb367f032d93F642f64180aa3',
    },
  },
})
