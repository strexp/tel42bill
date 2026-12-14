<script setup lang="ts">
import type { CdrFilterParams } from '~~/shared/types/billing'
import { expandAuthorizedPrefixes, normalizePrefixList } from '~~/shared/utils/prefix'
import {
  NAlert,
  NButton,
  NButtonGroup,
  NCard,
  NCheckbox,
  NCheckboxGroup,
  NCode,
  NDatePicker,
  NDivider,
  NFlex,
  NForm,
  NFormItem,
  NGrid,
  NGridItem,
  NIcon,
  NInput,
  NInputGroup,
  NInputNumber,
  NStatistic,
  NTag,
  NText,
  NTooltip,
} from 'naive-ui'
import { CloudDoneOutline, DocumentTextOutline, DownloadOutline, OptionsOutline } from '@vicons/ionicons5'

const props = defineProps<{
  allowedPrefixes: string[]
  loading: boolean
  matchedRows: number
  totalMatchedRows: number
  totalAccessibleRows: number
  cacheFetchedAt: string | null
  dateBounds: { min: string | null; max: string | null }
}>()

const emit = defineEmits<{
  apply: [filters: CdrFilterParams]
  downloadPdf: []
  downloadCsv: []
}>()

const allDispositions = ['ANSWERED', 'BUSY', 'NO ANSWER', 'FAILED']

const normalizedAllowedPrefixes = computed(() => expandAuthorizedPrefixes(props.allowedPrefixes))

const filters = reactive({
  selectedPrefixes: [...normalizedAllowedPrefixes.value],
  customPrefixes: [] as string[],
  dispositions: [...allDispositions],
  dstQuery: '',
  minSec: 0,
})

const dateRange = ref<[string, string] | null>(null)
const customInput = ref('')
const customError = ref('')

watch(normalizedAllowedPrefixes, (list) => {
  // Replace, never append: syncing the OIDC claims must not grow the list.
  filters.selectedPrefixes = [...list]
  filters.customPrefixes = normalizePrefixList(filters.customPrefixes).filter(c =>
    list.some(allowed => c.startsWith(allowed)),
  )
}, { immediate: true })

const effectivePrefixes = computed(() =>
  normalizePrefixList([...filters.selectedPrefixes, ...filters.customPrefixes]),
)

const toDateInput = (date: Date) => {
  const month = String(date.getMonth() + 1).padStart(2, '0')
  const day = String(date.getDate()).padStart(2, '0')
  return `${date.getFullYear()}-${month}-${day}`
}

const buildFilters = (): CdrFilterParams => ({
  startDate: dateRange.value?.[0] || '',
  endDate: dateRange.value?.[1] || '',
  selectedPrefixes: normalizePrefixList(filters.selectedPrefixes),
  customPrefixes: normalizePrefixList(filters.customPrefixes),
  dispositions: [...filters.dispositions],
  dstQuery: filters.dstQuery.trim(),
  minSec: Number(filters.minSec) || 0,
})

const submitFilters = () => {
  emit('apply', buildFilters())
}

const selectAllPrefixes = () => {
  filters.selectedPrefixes = [...normalizedAllowedPrefixes.value]
}

const clearSelectedPrefixes = () => {
  filters.selectedPrefixes = []
}

const addCustomPrefixes = () => {
  customError.value = ''

  const candidates = normalizePrefixList(customInput.value.split(/[,;\s]+/))
  if (candidates.length === 0) return

  const invalid = candidates.filter(c =>
    !normalizedAllowedPrefixes.value.some(allowed => c.startsWith(allowed)),
  )
  if (invalid.length > 0) {
    customError.value = `Out of scope: "${invalid.join(', ')}". Must start with one of: ${normalizedAllowedPrefixes.value.join(', ')}`
    return
  }

  const existing = new Set(effectivePrefixes.value)
  const duplicates = candidates.filter(c => existing.has(c))
  const additions = candidates.filter(c => !existing.has(c))

  if (duplicates.length > 0) {
    customError.value = `Already added: ${duplicates.join(', ')}`
  }
  if (additions.length > 0) {
    filters.customPrefixes = normalizePrefixList([...filters.customPrefixes, ...additions])
    customInput.value = ''
  }
}

const removeCustomPrefix = (prefix: string) => {
  filters.customPrefixes = filters.customPrefixes.filter(p => p !== prefix)
}

const setQuickRange = (preset: 'thisMonth' | 'lastMonth' | 'all') => {
  const now = new Date()

  if (preset === 'all') {
    dateRange.value = props.dateBounds.min || props.dateBounds.max
      ? [props.dateBounds.min || '', props.dateBounds.max || '']
      : null
  } else if (preset === 'thisMonth') {
    dateRange.value = [toDateInput(new Date(now.getFullYear(), now.getMonth(), 1)), toDateInput(now)]
  } else {
    dateRange.value = [
      toDateInput(new Date(now.getFullYear(), now.getMonth() - 1, 1)),
      toDateInput(new Date(now.getFullYear(), now.getMonth(), 0)),
    ]
  }

  submitFilters()
}
</script>

<template>
  <NCard size="small" :bordered="false">
    <template #header>
      <NFlex align="center" :size="8">
        <NIcon :size="19">
          <OptionsOutline />
        </NIcon>
        <span>CDR Filters</span>
      </NFlex>
    </template>

    <template #header-extra>
      <NTooltip>
        <template #trigger>
          <NTag size="small" round :bordered="false" type="success">
            <template #icon>
              <NIcon>
                <CloudDoneOutline />
              </NIcon>
            </template>
            Auto-sync
          </NTag>
        </template>
        {{
          cacheFetchedAt
            ? `Cache updated ${new Date(cacheFetchedAt).toLocaleString()}`
            : 'Cache has not been loaded yet'
        }}
      </NTooltip>
    </template>

    <NForm label-placement="top" @submit.prevent="submitFilters">
      <NFormItem label="Billing period" :show-feedback="false">
        <NFlex vertical :size="8" style="width: 100%">
          <NDatePicker
            v-model:formatted-value="dateRange"
            type="daterange"
            value-format="yyyy-MM-dd"
            clearable
            style="width: 100%"
          />
          <NButtonGroup size="small">
            <NButton secondary @click="setQuickRange('thisMonth')">This month</NButton>
            <NButton secondary @click="setQuickRange('lastMonth')">Last month</NButton>
            <NButton secondary @click="setQuickRange('all')">All available</NButton>
          </NButtonGroup>
        </NFlex>
      </NFormItem>

      <NDivider title-placement="left">
        <NFlex align="center" :size="6" :wrap="false" style="white-space: nowrap">
          <span>Authorized telephony</span>
          <NTag size="small" round :bordered="false" type="info">
            {{ normalizedAllowedPrefixes.length }}
          </NTag>
        </NFlex>
      </NDivider>

      <NFlex justify="space-between" align="center" style="margin-bottom: 8px">
        <NText depth="3" style="font-size: 12px">
          Granted by your OIDC claims.
        </NText>
        <NButtonGroup size="tiny">
          <NButton secondary @click="selectAllPrefixes">All</NButton>
          <NButton secondary @click="clearSelectedPrefixes">None</NButton>
        </NButtonGroup>
      </NFlex>

      <NCheckboxGroup v-model:value="filters.selectedPrefixes">
        <NFlex vertical :size="2">
          <NCheckbox v-for="prefix in normalizedAllowedPrefixes" :key="prefix" :value="prefix">
            <NCode :code="prefix" inline />
          </NCheckbox>
        </NFlex>
      </NCheckboxGroup>

      <NAlert
        v-if="normalizedAllowedPrefixes.length === 0"
        type="warning"
        :bordered="false"
        style="margin-top: 8px"
      >
        No telephony prefixes are assigned to your account.
      </NAlert>

      <NDivider title-placement="left">Custom sub-prefixes</NDivider>

      <NInputGroup>
        <NInput
          v-model:value="customInput"
          placeholder="e.g. +042408039910, +042408039911"
          clearable
          @keydown.enter.prevent="addCustomPrefixes"
        />
        <NButton type="primary" secondary @click="addCustomPrefixes">Add</NButton>
      </NInputGroup>
      <NText depth="3" style="display: block; margin-top: 6px; font-size: 12px">
        Must start with an authorized prefix. Duplicates are ignored.
      </NText>

      <NAlert
        v-if="customError"
        type="warning"
        :bordered="false"
        style="margin-top: 8px"
      >
        {{ customError }}
      </NAlert>

      <NFlex v-if="filters.customPrefixes.length" wrap :size="6" style="margin-top: 8px">
        <NTag
          v-for="prefix in filters.customPrefixes"
          :key="prefix"
          type="info"
          :bordered="false"
          closable
          @close="removeCustomPrefix(prefix)"
        >
          {{ prefix }}
        </NTag>
      </NFlex>

      <NAlert
        :type="effectivePrefixes.length ? 'success' : 'error'"
        :bordered="false"
        style="margin-top: 12px"
      >
        <template #header>{{ effectivePrefixes.length }} active prefix(es)</template>
        <NFlex v-if="effectivePrefixes.length" wrap :size="4">
          <NTag
            v-for="prefix in effectivePrefixes"
            :key="prefix"
            size="small"
            :bordered="false"
          >
            {{ prefix }}
          </NTag>
        </NFlex>
        <span v-else>No prefix selected — zero rows will be billed.</span>
      </NAlert>

      <NDivider title-placement="left">Disposition</NDivider>

      <NCheckboxGroup v-model:value="filters.dispositions">
        <NFlex wrap :size="10">
          <NCheckbox v-for="disposition in allDispositions" :key="disposition" :value="disposition">
            {{ disposition }}
          </NCheckbox>
        </NFlex>
      </NCheckboxGroup>

      <NDivider title-placement="left">Call matching</NDivider>

      <NGrid :cols="2" :x-gap="12">
        <NGridItem>
          <NFormItem label="Destination contains" :show-feedback="false">
            <NInput v-model:value="filters.dstQuery" placeholder="Number or IP" clearable />
          </NFormItem>
        </NGridItem>
        <NGridItem>
          <NFormItem label="Min duration (sec)" :show-feedback="false">
            <NInputNumber
              v-model:value="filters.minSec"
              :min="0"
              :show-button="false"
              style="width: 100%"
            />
          </NFormItem>
        </NGridItem>
      </NGrid>

      <NAlert
        v-if="totalMatchedRows > matchedRows"
        type="warning"
        :bordered="false"
        style="margin-bottom: 16px"
      >
        Showing the latest {{ matchedRows }} of {{ totalMatchedRows }} matched rows.
        Older rows were truncated.
      </NAlert>

      <div style="margin: 8px 0 16px">
        <NGrid :cols="2" :x-gap="12">
          <NGridItem>
            <NStatistic label="Matched rows" :value="matchedRows" />
          </NGridItem>
          <NGridItem>
            <NStatistic label="Accessible rows" :value="totalAccessibleRows" />
          </NGridItem>
        </NGrid>
      </div>

      <NButton
        type="primary"
        size="large"
        block
        attr-type="submit"
        :loading="loading"
        :disabled="effectivePrefixes.length === 0"
      >
        Apply filters &amp; render
      </NButton>

      <NGrid :cols="2" :x-gap="12" style="margin-top: 8px">
        <NGridItem>
          <NButton
            block
            secondary
            :disabled="loading || matchedRows === 0"
            @click="emit('downloadPdf')"
          >
            <template #icon>
              <NIcon>
                <DownloadOutline />
              </NIcon>
            </template>
            Download PDF
          </NButton>
        </NGridItem>
        <NGridItem>
          <NButton
            block
            tertiary
            :disabled="loading || matchedRows === 0"
            @click="emit('downloadCsv')"
          >
            <template #icon>
              <NIcon>
                <DocumentTextOutline />
              </NIcon>
            </template>
            Export CSV
          </NButton>
        </NGridItem>
      </NGrid>

      <NAlert type="info" :bordered="false" style="margin-top: 16px">
        CDR data is refreshed automatically by the server. Manual refresh is disabled.
      </NAlert>
    </NForm>
  </NCard>
</template>
