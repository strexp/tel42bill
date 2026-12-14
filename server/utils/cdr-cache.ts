import { parse } from 'csv-parse/sync'

export interface CdrCacheMeta {
  fetchedAt: string
  etag?: string
  lastModified?: string
  rowCount: number
}

export interface CdrRow {
  CLID: string
  start: string
  userfield: string
  dst: string
  billsec: string
  disposition: string
  [key: string]: string
}

const CACHE_CSV_KEY = 'raw.csv'
const CACHE_META_KEY = 'meta.json'

let inflightRefresh: Promise<string> | null = null

export function extractClidNumber(rawClid: string): string {
  const idx = rawClid.indexOf('<')
  if (idx !== -1) {
    return rawClid.slice(idx + 1).replace(/>/g, '').trim()
  }
  return rawClid.trim()
}

export async function refreshCdrCache(force = false): Promise<string> {
  if (inflightRefresh) return inflightRefresh

  inflightRefresh = (async () => {
    const config = useRuntimeConfig()
    const storage = useStorage('cdrCache')

    const existingCsv = await storage.getItem<string>(CACHE_CSV_KEY)
    const existingMeta = await storage.getItem<CdrCacheMeta>(CACHE_META_KEY)

    if (!force && existingCsv && existingMeta) {
      const ageSec = (Date.now() - Date.parse(existingMeta.fetchedAt)) / 1000
      if (ageSec < config.cdrCacheTtlSec) {
        return existingCsv
      }
    }

    if (!config.cdrSourceUrl) {
      if (existingCsv) return existingCsv
      throw createError({ statusCode: 500, statusMessage: 'NUXT_CDR_SOURCE_URL is not configured' })
    }

    const headers: Record<string, string> = { Accept: 'text/csv,text/plain,*/*' }
    if (config.cdrBasicUser || config.cdrBasicPass) {
      const token = Buffer.from(`${config.cdrBasicUser}:${config.cdrBasicPass}`).toString('base64')
      headers.Authorization = `Basic ${token}`
    }
    if (!force && existingMeta?.etag) headers['If-None-Match'] = existingMeta.etag
    if (!force && existingMeta?.lastModified) headers['If-Modified-Since'] = existingMeta.lastModified

    // try {
      const res = await fetch(config.cdrSourceUrl, {
        headers,
        signal: AbortSignal.timeout(15_000),
      })

      if (res.status === 304 && existingCsv) {
        await storage.setItem<CdrCacheMeta>(CACHE_META_KEY, {
          ...existingMeta!,
          fetchedAt: new Date().toISOString(),
        })
        return existingCsv
      }

      if (!res.ok) {
        throw new Error(`Upstream CDR HTTP ${res.status} ${res.statusText}`)
      }

      const csvText = (await res.text()).replace(/^\uFEFF/, '')
      const rows = parse(csvText, { columns: true, skip_empty_lines: true }) as CdrRow[]

      await storage.setItem(CACHE_CSV_KEY, csvText)
      await storage.setItem<CdrCacheMeta>(CACHE_META_KEY, {
        fetchedAt: new Date().toISOString(),
        etag: res.headers.get('etag') || undefined,
        lastModified: res.headers.get('last-modified') || undefined,
        rowCount: rows.length,
      })

      return csvText
    // } catch (err) {
    //   if (existingCsv) {
    //     console.warn('[cdr-cache] Fetch failed, serving stale cache:', err)
    //     return existingCsv
    //   }
    //   throw createError({ statusCode: 502, statusMessage: 'Failed to fetch upstream CDR CSV' })
    // }
  })()

  try {
    return await inflightRefresh
  } finally {
    inflightRefresh = null
  }
}

export async function getCdrSnapshot() {
  const csvText = await refreshCdrCache(false)
  const storage = useStorage('cdrCache')
  const meta = await storage.getItem<CdrCacheMeta>(CACHE_META_KEY)
  const rows = parse(csvText, {
    columns: true,
    skip_empty_lines: true,
    relax_column_count: true,
  }) as CdrRow[]

  const columns = rows.length > 0
    ? Object.keys(rows[0]!)
    : ['CLID', 'start', 'userfield', 'dst', 'billsec', 'disposition']

  return { rows, columns, meta }
}
