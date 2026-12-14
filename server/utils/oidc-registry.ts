import { readFile } from 'node:fs/promises'
import { resolve } from 'node:path'

export interface OidcProviderConfig {
  id: string
  label: string
  openidConfig: string
  clientId: string
  clientSecret: string
  redirectUrl?: string
  scope: string[]
  enabled?: boolean
}

function normalizeScope(raw: unknown): string[] {
  if (Array.isArray(raw)) {
    const list = raw.map(s => String(s).trim()).filter(Boolean)
    return list.length ? list : ['openid', 'profile', 'email']
  }
  if (typeof raw === 'string' && raw.trim()) {
    return raw.trim().split(/\s+/)
  }
  return ['openid', 'profile', 'email']
}

async function loadFromJsonFile(filePath: string): Promise<OidcProviderConfig[]> {
  try {
    const content = await readFile(resolve(process.cwd(), filePath), 'utf-8')
    const parsed = JSON.parse(content)
    if (!Array.isArray(parsed)) return []

    return parsed
      .filter((item): item is Record<string, any> => Boolean(item && typeof item === 'object'))
      .filter(item => item.enabled !== false && item.id && item.openidConfig && item.clientId)
      .map(item => ({
        id: String(item.id).toLowerCase(),
        label: String(item.label || item.id),
        openidConfig: String(item.openidConfig),
        clientId: String(item.clientId),
        clientSecret: String(item.clientSecret || ''),
        redirectUrl: item.redirectUrl ? String(item.redirectUrl) : undefined,
        scope: normalizeScope(item.scope),
      }))
      .filter(p => /^[a-z0-9-]+$/.test(p.id))
  } catch (err: any) {
    if (err?.code !== 'ENOENT') {
      console.warn('[oidc-registry] Failed to read OIDC providers JSON:', err)
    }
    return []
  }
}

function loadFromDynamicEnv(): OidcProviderConfig[] {
  const result: OidcProviderConfig[] = []
  const prefix = 'NUXT_OIDC_'
  const suffix = '_OPENID_CONFIG'

  for (const key of Object.keys(process.env)) {
    if (!key.startsWith(prefix) || !key.endsWith(suffix)) continue
    const envKey = key.slice(prefix.length, -suffix.length)
    if (!envKey || envKey === 'PROVIDERS') continue

    const openidConfig = process.env[`${prefix}${envKey}_OPENID_CONFIG`] || ''
    const clientId = process.env[`${prefix}${envKey}_CLIENT_ID`] || ''
    const clientSecret = process.env[`${prefix}${envKey}_CLIENT_SECRET`] || ''
    if (!openidConfig || !clientId) continue

    const id = envKey.toLowerCase().replace(/_/g, '-')
    if (!/^[a-z0-9-]+$/.test(id)) continue

    result.push({
      id,
      label: process.env[`${prefix}${envKey}_LABEL`] || id,
      openidConfig,
      clientId,
      clientSecret,
      redirectUrl: process.env[`${prefix}${envKey}_REDIRECT_URL`] || undefined,
      scope: normalizeScope(process.env[`${prefix}${envKey}_SCOPE`]),
    })
  }
  return result
}

export async function getOidcProviders(): Promise<OidcProviderConfig[]> {
  const { oidcProvidersFile } = useRuntimeConfig()
  const [fromJson, fromEnv] = await Promise.all([
    loadFromJsonFile(oidcProvidersFile),
    Promise.resolve(loadFromDynamicEnv()),
  ])

  const map = new Map<string, OidcProviderConfig>()
  for (const p of fromJson) map.set(p.id, p)
  for (const p of fromEnv) map.set(p.id, p)
  return [...map.values()]
}

export async function getOidcProviderById(id: string): Promise<OidcProviderConfig | null> {
  if (!/^[a-z0-9-]+$/.test(id)) return null
  const providers = await getOidcProviders()
  return providers.find(p => p.id === id) ?? null
}
