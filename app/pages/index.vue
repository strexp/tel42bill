<script setup lang="ts">
import type { CdrApiResponse, CdrFilterParams, SubscriberProfile } from '~~/shared/types/billing'
import { expandAuthorizedPrefixes, normalizePrefixList } from '~~/shared/utils/prefix'
import {
  NAlert,
  NAvatar,
  NButton,
  NFlex,
  NIcon,
  NLayout,
  NLayoutContent,
  NLayoutHeader,
  NLayoutSider,
  NTag,
  NText,
  useDialog,
  useMessage,
} from 'naive-ui'
import {
  LogOutOutline,
  PersonCircleOutline,
  PersonOutline,
  ReceiptOutline,
  SyncOutline,
} from '@vicons/ionicons5'

definePageMeta({ middleware: ['auth', 'profile'] })

const { clear, fetch: fetchSession } = useUserSession()
const { sessionUser, loadProfile } = useUserProfile()
const { isCompiling, compileError, svgOutput, renderPreview, downloadPdf } = useTypstInvoice()
const message = useMessage()
const dialog = useDialog()

const profile = ref<SubscriberProfile | null>(null)
const fetchingCdr = ref(false)
const syncing = ref(false)
const apiError = ref('')

const lastCdr = ref<CdrApiResponse>({
  csvText: '',
  matchedRows: 0,
  totalMatchedRows: 0,
  totalAccessibleRows: 0,
  cacheFetchedAt: null,
  dateBounds: { min: null, max: null },
  appliedPrefixes: [],
})

const allowedPrefixes = computed(() => expandAuthorizedPrefixes(sessionUser.value?.allowedPrefixes))

const fetchAndRender = async (filters: CdrFilterParams) => {
  if (!profile.value) return

  fetchingCdr.value = true
  apiError.value = ''

  const mergedPrefixes = normalizePrefixList([
    ...filters.selectedPrefixes,
    ...filters.customPrefixes,
  ])

  try {
    const res = await $fetch<CdrApiResponse>('/api/cdr', {
      query: {
        startDate: filters.startDate || undefined,
        endDate: filters.endDate || undefined,
        prefixes: mergedPrefixes.join(','),
        dispositions: filters.dispositions.join(','),
        dstQuery: filters.dstQuery || undefined,
        minSec: filters.minSec || undefined,
      },
    })
    lastCdr.value = res
    await renderPreview(res.csvText, profile.value, normalizePrefixList(res.appliedPrefixes))
  } catch (err: any) {
    apiError.value = err?.data?.statusMessage || err?.message || 'Failed to load CDR data'
  } finally {
    fetchingCdr.value = false
  }
}

const syncPrefixes = async () => {
  syncing.value = true

  try {
    const res = await $fetch<{ allowedPrefixes: string[]; refreshed: boolean }>(
      '/api/auth/refresh-prefixes',
      { method: 'POST' },
    )
    await fetchSession()

    const prefixes = normalizePrefixList(res.allowedPrefixes)
    if (res.refreshed) {
      message.success(`Telephony prefixes synced — ${prefixes.length} authorized.`)
    } else {
      message.info('Telephony prefixes are already up to date in this session.')
    }
  } catch (err: any) {
    const statusCode = err?.statusCode || err?.data?.statusCode
    if (statusCode === 403) {
      await clear()
      await navigateTo('/login?error=no_telephony')
      return
    }
    message.error(err?.data?.statusMessage || err?.message || 'Failed to sync telephony prefixes')
  } finally {
    syncing.value = false
  }
}

const handleDownloadPdf = async () => {
  if (!profile.value || !lastCdr.value.csvText) return
  await downloadPdf(
    lastCdr.value.csvText,
    profile.value,
    normalizePrefixList(lastCdr.value.appliedPrefixes),
    `statement-${profile.value.subAccount}.pdf`,
  )
}

const handleDownloadCsv = () => {
  if (!lastCdr.value.csvText) return
  const blob = new Blob([lastCdr.value.csvText], { type: 'text/csv;charset=utf-8' })
  const url = URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url
  a.download = `cdr-filtered-${profile.value?.subAccount || 'export'}.csv`
  a.click()
  URL.revokeObjectURL(url)
}

const logout = () => {
  dialog.warning({
    title: 'Sign out',
    content: 'Are you sure you want to end this session?',
    positiveText: 'Sign out',
    negativeText: 'Cancel',
    onPositiveClick: async () => {
      await $fetch('/api/auth/logout', { method: 'POST' })
      await clear()
      await navigateTo('/login')
    },
  })
}

onMounted(async () => {
  profile.value = loadProfile()
  if (profile.value && sessionUser.value) {
    await fetchAndRender({
      startDate: '',
      endDate: '',
      selectedPrefixes: [...allowedPrefixes.value],
      customPrefixes: [],
      dispositions: ['ANSWERED', 'BUSY', 'NO ANSWER', 'FAILED'],
      dstQuery: '',
      minSec: 0,
    })
  }
})
</script>

<template>
  <NLayout style="min-height: 100vh">
    <NLayoutHeader bordered style="position: sticky; top: 0; z-index: 10">
      <div style="padding: 10px 20px">
        <NFlex justify="space-between" align="center" :size="12" wrap>
          <NFlex align="center" :size="12">
            <NAvatar
              round
              :size="38"
              style="background: linear-gradient(135deg, #2f6fed, #79a1ff); color: #fff"
            >
              <NIcon :size="22">
                <ReceiptOutline />
              </NIcon>
            </NAvatar>
            <div>
              <NText strong style="display: block; font-size: 16px">
                Telecom Statement Builder
              </NText>
              <NText depth="3" style="font-size: 12px">
                DN42 telephony billing console
              </NText>
            </div>
          </NFlex>

          <NFlex align="center" :size="8" wrap>
            <NTag round :bordered="false" type="info">
              <template #icon>
                <NIcon>
                  <PersonCircleOutline />
                </NIcon>
              </template>
              {{ sessionUser?.activeMnt || sessionUser?.name }}
              <template v-if="sessionUser?.asn"> · AS{{ sessionUser.asn }}</template>
            </NTag>

            <NButton secondary size="small" :loading="syncing" @click="syncPrefixes">
              <template #icon>
                <NIcon>
                  <SyncOutline />
                </NIcon>
              </template>
              Sync telephony
            </NButton>

            <NButton quaternary size="small" @click="navigateTo('/onboarding')">
              <template #icon>
                <NIcon>
                  <PersonOutline />
                </NIcon>
              </template>
              Profile
            </NButton>

            <NButton quaternary size="small" @click="logout">
              <template #icon>
                <NIcon>
                  <LogOutOutline />
                </NIcon>
              </template>
              Logout
            </NButton>
          </NFlex>
        </NFlex>
      </div>
    </NLayoutHeader>

    <NLayout has-sider class="workbench">
      <NLayoutSider bordered :width="430" content-style="padding: 16px">
        <FilterPanel
          :allowed-prefixes="allowedPrefixes"
          :loading="fetchingCdr || isCompiling"
          :matched-rows="lastCdr.matchedRows"
          :total-matched-rows="lastCdr.totalMatchedRows"
          :total-accessible-rows="lastCdr.totalAccessibleRows"
          :cache-fetched-at="lastCdr.cacheFetchedAt"
          :date-bounds="lastCdr.dateBounds"
          @apply="fetchAndRender"
          @download-pdf="handleDownloadPdf"
          @download-csv="handleDownloadCsv"
        />
      </NLayoutSider>

      <NLayoutContent content-style="padding: 16px">
        <NAlert
          v-if="apiError"
          type="error"
          closable
          style="margin-bottom: 16px"
          @close="apiError = ''"
        >
          {{ apiError }}
        </NAlert>

        <ClientOnly>
          <InvoicePreview
            :svg-html="svgOutput"
            :compiling="isCompiling"
            :error="compileError"
          />
        </ClientOnly>
      </NLayoutContent>
    </NLayout>
  </NLayout>
</template>
