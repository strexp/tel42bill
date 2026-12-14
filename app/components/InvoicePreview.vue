<script setup lang="ts">
import {
  NAlert,
  NCard,
  NEmpty,
  NFlex,
  NSpin,
  NTag,
  NText,
} from 'naive-ui'

defineProps<{
  svgHtml: string
  compiling: boolean
  error: string | null
}>()
</script>

<template>
  <NCard :bordered="false">
    <template #header>
      <span>Statement Preview</span>
    </template>

    <template #header-extra>
      <NFlex :size="6">
        <NTag size="small" :bordered="false">A4</NTag>
        <NTag size="small" :bordered="false" type="info">Typst</NTag>
      </NFlex>
    </template>

    <NAlert v-if="error" type="error" :bordered="false">
      <template #header>Typst compile error</template>
      <NText code>{{ error }}</NText>
    </NAlert>

    <NSpin v-else :show="compiling" description="Compiling Typst in browser…">
      <div v-if="svgHtml" class="typst-svg-container" v-html="svgHtml" />
      <NEmpty
        v-else
        description="Apply filters to build your statement"
        style="padding: 72px 0"
      />
    </NSpin>
  </NCard>
</template>
