<script setup lang="ts">
import type { GlobalThemeOverrides } from 'naive-ui'
import {
  NConfigProvider,
  NDialogProvider,
  NGlobalStyle,
  NMessageProvider,
  NNotificationProvider,
  dateEnUS,
  enUS,
} from 'naive-ui'

const themeOverrides: GlobalThemeOverrides = {
  common: {
    primaryColor: '#2f6fed',
    primaryColorHover: '#4a83f5',
    primaryColorPressed: '#2559c9',
    primaryColorSuppl: '#4a83f5',
    infoColor: '#2f6fed',
    borderRadius: '8px',
    borderRadiusSmall: '6px',
    bodyColor: '#f3f5f9',
    cardColor: '#ffffff',
    fontFamily:
      'Inter, "Segoe UI", -apple-system, BlinkMacSystemFont, "Helvetica Neue", Arial, sans-serif',
  },
  Card: {
    borderRadius: '12px',
  },
  Layout: {
    color: '#f3f5f9',
    siderColor: '#f7f9fc',
    headerColor: '#ffffff',
  },
}
</script>

<template>
  <NConfigProvider
    :theme-overrides="themeOverrides"
    :locale="enUS"
    :date-locale="dateEnUS"
  >
    <NGlobalStyle />
    <NMessageProvider placement="top-right">
      <NDialogProvider>
        <NNotificationProvider placement="top-right">
          <NuxtPage />
        </NNotificationProvider>
      </NDialogProvider>
    </NMessageProvider>
  </NConfigProvider>
</template>
