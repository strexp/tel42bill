import { decodeJwt } from 'jose'
import type { SessionUser } from '~~/shared/types/billing'
import { expandAuthorizedPrefixes, normalizePrefixList } from '~~/shared/utils/prefix'

export function parseTelephonyClaim(raw: unknown): string[] {
  if (Array.isArray(raw)) {
    return normalizePrefixList(raw)
  }
  if (typeof raw === 'string') {
    return normalizePrefixList(raw.split(/[,;\s]+/))
  }
  return []
}

export function extractSessionUserStrict(
  provider: string,
  userInfo: Record<string, any>,
  tokens?: { id_token?: string; access_token?: string },
  userinfoUrl?: string,
): SessionUser | null {
  const idClaims = tokens?.id_token ? decodeJwt(tokens.id_token) : {}
  const merged: Record<string, any> = {
    ...idClaims,
    ...userInfo,
    dn42: {
      ...(typeof idClaims.dn42 === 'object' ? idClaims.dn42 : {}),
      ...(typeof userInfo.dn42 === 'object' ? userInfo.dn42 : {}),
    },
  }

  const dn42 = merged.dn42 || {}
  const allowedPrefixes = expandAuthorizedPrefixes(
    parseTelephonyClaim(dn42.telephony ?? merged.telephony),
  )

  if (allowedPrefixes.length === 0) {
    return null
  }

  const activeMnt = dn42.active_mnt || merged.mnt || merged.active_mnt || ''

  return {
    provider,
    sub: String(merged.sub),
    asn: typeof dn42.asn === 'number' ? dn42.asn : undefined,
    activeMnt: activeMnt ? String(activeMnt) : undefined,
    name: String(
      dn42.active_name || merged.name || merged.preferred_username || activeMnt || merged.sub,
    ),
    email: String(dn42.active_email || merged.email || ''),
    allowedPrefixes,
    userinfoUrl,
    accessToken: tokens?.access_token,
  }
}
