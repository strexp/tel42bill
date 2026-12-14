<script setup lang="ts">
import {
  NAlert,
  NAvatar,
  NButton,
  NCard,
  NFlex,
  NIcon,
  NLayout,
  NSpace,
  NText,
} from 'naive-ui'
import { ReceiptOutline } from '@vicons/ionicons5'

const route = useRoute()
const { loggedIn } = useUserSession()
if (loggedIn.value) {
  await navigateTo('/')
}

const { data: providers } = await useFetch<{ id: string; label: string }[]>('/api/auth/providers')

const errorMessage = computed(() => {
  const err = route.query.error
  const provider = route.query.provider || 'OIDC'
  if (err === 'no_telephony') {
    return `Access rejected (${provider}): your OpenID account did not provide any "telephony" prefixes.`
  }
  if (err === 'auth_failed') {
    return `Authentication via "${provider}" failed. Please try again.`
  }
  return ''
})
</script>

<template>
  <NLayout
    style="min-height: 100vh; display: flex; align-items: center; justify-content: center; padding: 24px"
  >
    <div style="width: 100%; max-width: 480px">
      <NFlex justify="center" align="center" :size="12" style="margin-bottom: 20px">
        <NAvatar
          round
          :size="52"
          style="background: linear-gradient(135deg, #2f6fed, #79a1ff); color: #fff"
        >
          <NIcon :size="30">
            <ReceiptOutline />
          </NIcon>
        </NAvatar>
        <div>
          <NText strong style="display: block; font-size: 20px">Telecom Statement Builder</NText>
          <NText depth="3" style="font-size: 12px">DN42 telephony billing console</NText>
        </div>
      </NFlex>

      <NCard :bordered="false">
        <template #header>
          <NText strong>Sign in</NText>
        </template>

        <NText depth="3">
          Use your OpenID Connect account to access call records within your authorized
          telephony prefixes.
        </NText>

        <NAlert
          v-if="errorMessage"
          type="warning"
          :bordered="false"
          style="margin-top: 16px"
        >
          {{ errorMessage }}
        </NAlert>

        <NSpace v-if="providers?.length" vertical :size="10" style="margin-top: 20px">
          <NButton
            v-for="provider in providers"
            :key="provider.id"
            tag="a"
            :href="`/auth/${provider.id}`"
            block
            size="large"
            secondary
            style="box-sizing: border-box"
          >
            Sign in with {{ provider.label }}
          </NButton>
        </NSpace>

        <NAlert v-else type="info" :bordered="false" style="margin-top: 20px">
          No OIDC providers configured. Add entries to
          <NText code>oidc-providers.json</NText> or
          <NText code>.env</NText>.
        </NAlert>
      </NCard>
    </div>
  </NLayout>
</template>
