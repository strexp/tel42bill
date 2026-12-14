import type { SessionUser, SubscriberProfile } from '~~/shared/types/billing'
import { BILLING_CURRENCY_CODE } from '~~/shared/utils/billing'

export function useUserProfile() {
  const { user } = useUserSession()
  const sessionUser = computed(() => user.value as SessionUser | null)

  const storageKey = computed(() =>
    sessionUser.value
      ? `tel-bill:profile:${sessionUser.value.provider}:${sessionUser.value.sub}`
      : null,
  )

  const loadProfile = (): SubscriberProfile | null => {
    if (!import.meta.client || !storageKey.value) return null
    try {
      const raw = localStorage.getItem(storageKey.value)
      if (!raw) return null
      const profile = JSON.parse(raw) as SubscriberProfile
      return { ...profile, currencyCode: BILLING_CURRENCY_CODE }
    } catch {
      return null
    }
  }

  const saveProfile = (data: Omit<SubscriberProfile, 'completed' | 'updatedAt' | 'currencyCode'>) => {
    if (!import.meta.client || !storageKey.value) return
    const payload: SubscriberProfile = {
      ...data,
      currencyCode: BILLING_CURRENCY_CODE,
      completed: true,
      updatedAt: new Date().toISOString(),
    }
    localStorage.setItem(storageKey.value, JSON.stringify(payload))
  }

  return { sessionUser, loadProfile, saveProfile }
}
