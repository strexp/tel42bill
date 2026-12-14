export default defineNuxtRouteMiddleware(() => {
  if (import.meta.server) return
  const { loadProfile } = useUserProfile()
  if (!loadProfile()?.completed) {
    return navigateTo('/onboarding')
  }
})
