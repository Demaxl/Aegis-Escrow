import { defineStore } from 'pinia'

import type { AuthUser } from '~/utils/auth'

const STORAGE_KEY = 'aegis.auth'

interface StoredAuth {
  access: string
  refresh: string
  user: AuthUser
}

function loadStored(): StoredAuth | null {
  if (!import.meta.client) return null
  try {
    const raw = sessionStorage.getItem(STORAGE_KEY)
    return raw ? (JSON.parse(raw) as StoredAuth) : null
  } catch {
    return null
  }
}

function persist(state: StoredAuth | null) {
  if (!import.meta.client) return
  if (!state) {
    sessionStorage.removeItem(STORAGE_KEY)
    return
  }
  sessionStorage.setItem(STORAGE_KEY, JSON.stringify(state))
}

export const useAuthStore = defineStore('auth', () => {
  const stored = loadStored()

  const accessToken = ref<string | null>(stored?.access ?? null)
  const refreshToken = ref<string | null>(stored?.refresh ?? null)
  const user = ref<AuthUser | null>(stored?.user ?? null)
  const loading = ref(false)
  const error = ref<string | null>(null)

  const isAuthenticated = computed(() => Boolean(accessToken.value && user.value))

  function setSession(access: string, refresh: string, nextUser: AuthUser) {
    accessToken.value = access
    refreshToken.value = refresh
    user.value = nextUser
    persist({ access, refresh, user: nextUser })
  }

  function clearSession() {
    accessToken.value = null
    refreshToken.value = null
    user.value = null
    persist(null)
  }

  return {
    accessToken,
    refreshToken,
    user,
    loading,
    error,
    isAuthenticated,
    setSession,
    clearSession,
  }
})
