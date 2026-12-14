import { stringify } from 'csv-stringify/sync'
import type { CdrApiResponse, SessionUser } from '~~/shared/types/billing'
import { expandAuthorizedPrefixes, normalizePrefixList } from '~~/shared/utils/prefix'
import { MAX_STATEMENT_ROWS, STATEMENT_COLUMNS } from '~~/shared/utils/billing'

export default defineEventHandler(async (event): Promise<CdrApiResponse> => {
  const session = await requireUserSession(event)
  const user = session.user as SessionUser
  const allowedPrefixes = expandAuthorizedPrefixes(user.allowedPrefixes)

  if (allowedPrefixes.length === 0) {
    throw createError({
      statusCode: 403,
      statusMessage: 'Access rejected: no telephony prefixes in OpenID claims',
    })
  }

  const query = getQuery(event)

  // The upstream CSV is refreshed by the scheduled server task only. Never let
  // a user-triggered request force an upstream fetch.
  if (query.refresh !== undefined) {
    throw createError({
      statusCode: 403,
      statusMessage: 'Manual CDR refresh is disabled. The cache is refreshed automatically by the server.',
    })
  }

  const startDate = typeof query.startDate === 'string' ? query.startDate : ''
  const endDate = typeof query.endDate === 'string' ? query.endDate : ''
  const dstQuery = typeof query.dstQuery === 'string' ? query.dstQuery.trim() : ''
  const minSec = Number(query.minSec || 0)

  let effectivePrefixes: string[]
  if (typeof query.prefixes === 'string') {
    const requested = normalizePrefixList(query.prefixes.split(','))

    for (const p of requested) {
      if (!isPrefixWithinAuthorized(p, allowedPrefixes)) {
        throw createError({
          statusCode: 403,
          statusMessage: `Prefix "${p}" is outside your authorized telephony scope (${allowedPrefixes.join(', ')})`,
        })
      }
    }
    effectivePrefixes = requested
  } else {
    effectivePrefixes = [...allowedPrefixes]
  }

  const dispositions = typeof query.dispositions === 'string' && query.dispositions.trim()
    ? new Set(query.dispositions.split(',').map(s => s.trim().toUpperCase()))
    : null

  const { rows, meta } = await getCdrSnapshot()

  const outputColumns = [...STATEMENT_COLUMNS]

  const accessibleRows = rows.filter((row) => {
    const callerNum = extractClidNumber(row.CLID || '')
    return allowedPrefixes.some(p => callerNum.startsWith(p))
  })

  let minDate: string | null = null
  let maxDate: string | null = null
  for (const r of accessibleRows) {
    const d = (r.start || '').slice(0, 10)
    if (d.length === 10) {
      if (!minDate || d < minDate) minDate = d
      if (!maxDate || d > maxDate) maxDate = d
    }
  }

  if (effectivePrefixes.length === 0) {
    return {
      csvText: stringify([], { header: true, columns: outputColumns }),
      matchedRows: 0,
      totalMatchedRows: 0,
      totalAccessibleRows: accessibleRows.length,
      cacheFetchedAt: meta?.fetchedAt ?? null,
      dateBounds: { min: minDate, max: maxDate },
      appliedPrefixes: [],
    }
  }

  const filtered = accessibleRows.filter((row) => {
    const callerNum = extractClidNumber(row.CLID || '')
    if (!effectivePrefixes.some(p => callerNum.startsWith(p))) return false

    const callDate = (row.start || '').slice(0, 10)
    if (startDate && callDate < startDate) return false
    if (endDate && callDate > endDate) return false

    if (dispositions && !dispositions.has((row.disposition || '').toUpperCase())) return false

    const sec = Number(row.billsec || 0)
    if (Number.isFinite(minSec) && minSec > 0 && sec < minSec) return false

    if (dstQuery) {
      const dstText = `${row.dst || ''} ${row.userfield || ''}`.toLowerCase()
      if (!dstText.includes(dstQuery.toLowerCase())) return false
    }

    return true
  })

  const totalMatchedRows = filtered.length

  // Statements are capped at 500 records. If a filter matches more, keep the
  // most recent records and drop the earliest ones.
  const statementRows = totalMatchedRows > MAX_STATEMENT_ROWS
    ? [...filtered]
        .sort((a, b) => (a.start || '').localeCompare(b.start || ''))
        .slice(-MAX_STATEMENT_ROWS)
    : filtered

  return {
    csvText: stringify(statementRows, { header: true, columns: outputColumns }),
    matchedRows: statementRows.length,
    totalMatchedRows,
    totalAccessibleRows: accessibleRows.length,
    cacheFetchedAt: meta?.fetchedAt ?? null,
    dateBounds: { min: minDate, max: maxDate },
    appliedPrefixes: effectivePrefixes,
  }
})
