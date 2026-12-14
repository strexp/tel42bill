/** Billing currency is fixed by policy and must not be user-editable. */
export const BILLING_CURRENCY_CODE = 'FTK'

/** Maximum number of call records included in a generated statement. */
export const MAX_STATEMENT_ROWS = 500

/**
 * Only these CDR columns are consumed by the statement template. Keep the API
 * response limited to them so upstream/internal fields are never exposed.
 */
export const STATEMENT_COLUMNS = [
  'CLID',
  'start',
  'userfield',
  'dst',
  'billsec',
  'disposition',
] as const
