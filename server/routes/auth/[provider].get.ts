export default defineEventHandler(async (event) => {
  const providerId = (getRouterParam(event, 'provider') || '').toLowerCase()
  const provider = await getOidcProviderById(providerId)

  if (!provider) {
    throw createError({
      statusCode: 404,
      statusMessage: `OIDC provider "${providerId}" is not configured or disabled`,
    })
  }

  let userinfoUrl: string | undefined
  try {
    const discovery = await $fetch<{ userinfo_endpoint?: string }>(provider.openidConfig)
    userinfoUrl = discovery.userinfo_endpoint
  } catch {
    // handled in OIDC
  }

  const fallbackRedirect = `${getRequestURL(event).origin}/auth/${provider.id}`

  const handler = defineOAuthOidcEventHandler({
    config: {
      clientId: provider.clientId,
      clientSecret: provider.clientSecret,
      openidConfig: provider.openidConfig,
      redirectURL: provider.redirectUrl || fallbackRedirect,
      scope: provider.scope,
    },
    async onSuccess(ev, { user, tokens }) {
      const sessionUser = extractSessionUserStrict(provider.id, user, tokens, userinfoUrl)

      if (!sessionUser) {
        await clearUserSession(ev)
        return sendRedirect(ev, `/login?error=no_telephony&provider=${encodeURIComponent(provider.id)}`)
      }

      await replaceUserSession(ev, {
        user: sessionUser,
        loggedInAt: Date.now(),
      })
      return sendRedirect(ev, '/')
    },
    onError(ev, error) {
      console.error(`[OIDC:${provider.id}] login error:`, error)
      return sendRedirect(ev, `/login?error=auth_failed&provider=${encodeURIComponent(provider.id)}`)
    },
  })

  return handler(event)
})
