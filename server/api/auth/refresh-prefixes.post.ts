import type { SessionUser } from '~~/shared/types/billing'
import { expandAuthorizedPrefixes } from '~~/shared/utils/prefix'

export default defineEventHandler(async (event) => {
  const session = await requireUserSession(event)
  const currentUser = session.user as SessionUser

  if (!currentUser.userinfoUrl || !currentUser.accessToken) {
    return {
      allowedPrefixes: expandAuthorizedPrefixes(currentUser.allowedPrefixes),
      refreshed: false,
    }
  }

  const freshClaims = await $fetch<Record<string, any>>(currentUser.userinfoUrl, {
    headers: { Authorization: `Bearer ${currentUser.accessToken}` },
  })

  const updated = extractSessionUserStrict(
    currentUser.provider,
    freshClaims,
    { access_token: currentUser.accessToken },
    currentUser.userinfoUrl,
  )

  if (!updated) {
    await clearUserSession(event)
    throw createError({
      statusCode: 403,
      statusMessage: 'Your OpenID account no longer has any telephony prefixes assigned.',
    })
  }

  const allowedPrefixes = expandAuthorizedPrefixes(updated.allowedPrefixes)

  await replaceUserSession(event, {
    ...session,
    user: { ...currentUser, allowedPrefixes },
  })

  return { allowedPrefixes, refreshed: true }
})
