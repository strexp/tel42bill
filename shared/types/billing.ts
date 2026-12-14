export interface SessionUser {
  provider: string
  sub: string
  asn?: number
  activeMnt?: string
  name: string
  email: string
  allowedPrefixes: string[]
  userinfoUrl?: string
  accessToken?: string
}

export interface SubscriberProfile {
  subName: string
  subAddress: string
  subAccount: string
  currencyCode: string
  completed: boolean
  updatedAt: string
}

export interface CdrFilterParams {
  startDate: string
  endDate: string
  selectedPrefixes: string[]
  customPrefixes: string[]
  dispositions: string[]
  dstQuery: string
  minSec: number
}

export interface CdrApiResponse {
  csvText: string
  matchedRows: number
  totalMatchedRows: number
  totalAccessibleRows: number
  cacheFetchedAt: string | null
  dateBounds: { min: string | null; max: string | null }
  appliedPrefixes: string[]
}
