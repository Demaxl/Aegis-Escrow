/**
 * Role gate for sensitive pages. Backend permissions remain the source of truth.
 *
 * Unauthenticated visitors may still reach the page so on-page SIWE prompts work.
 * Authenticated users with the wrong role are redirected home.
 *
 * Page meta:
 *   definePageMeta({ middleware: 'require-role', roles: ['admin'] })
 *   definePageMeta({ middleware: 'require-role', roles: ['arbitrator', 'admin'] })
 */
export default defineNuxtRouteMiddleware((to) => {
  const auth = useAuthStore()
  if (!auth.isAuthenticated) {
    return
  }

  const roles = (to.meta.roles as string[] | undefined) ?? []
  const role = auth.user?.role
  if (roles.length > 0 && (!role || !roles.includes(role))) {
    return navigateTo('/')
  }
})
