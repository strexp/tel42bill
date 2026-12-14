import type { SessionUser } from '~~/shared/types/billing'

export default defineNuxtRouteMiddleware(() => {
  const { loggedIn, user } = useUserSession()
  const sessionUser = user.value as SessionUser | null
  if (!loggedIn.value || !sessionUser?.allowedPrefixes?.length) {
    return navigateTo('/login')
  }
})
