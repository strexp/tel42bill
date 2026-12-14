/**
 * Trim, drop empty values and remove duplicates while preserving the original
 * order. Used everywhere a telephony prefix list enters the app so refreshing
 * the OIDC claims can never append the same prefix twice.
 */
export function normalizePrefixList(values: readonly unknown[] | null | undefined): string[] {
  if (!values) return []

  const seen = new Set<string>()
  const result: string[] = []

  for (const value of values) {
    const prefix = String(value ?? '').trim()
    if (!prefix || seen.has(prefix)) continue
    seen.add(prefix)
    result.push(prefix)
  }

  return result
}

/**
 * Prefixes granted implicitly by another authorized prefix. Keep this list small
 * and explicit: it is applied whenever authorized telephony prefixes are resolved.
 */
export const IMPLIED_PREFIXES: Readonly<Record<string, readonly string[]>> = {
  '+04241331': ['+04240803'],
}

/**
 * Resolve the effective authorized prefix list: normalize the claim values and
 * append any prefixes implied by the special cases above.
 */
export function expandAuthorizedPrefixes(
  values: readonly unknown[] | null | undefined,
): string[] {
  const prefixes = normalizePrefixList(values)
  const seen = new Set(prefixes)
  const expanded = [...prefixes]

  for (const prefix of prefixes) {
    for (const implied of IMPLIED_PREFIXES[prefix] || []) {
      if (seen.has(implied)) continue
      seen.add(implied)
      expanded.push(implied)
    }
  }

  return expanded
}

export function isPrefixWithinAuthorized(
  prefix: string,
  authorizedPrefixes: readonly string[],
): boolean {
  const normalized = prefix.trim()
  if (!normalized) return false
  return expandAuthorizedPrefixes(authorizedPrefixes).some(allowed => normalized.startsWith(allowed))
}
