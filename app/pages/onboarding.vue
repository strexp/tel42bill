<script setup lang="ts">
import type { FormInst, FormRules } from 'naive-ui'
import { expandAuthorizedPrefixes } from '~~/shared/utils/prefix'
import {
  NAlert,
  NAvatar,
  NButton,
  NCard,
  NFlex,
  NForm,
  NFormItem,
  NInput,
  NIcon,
  NLayout,
  NLayoutContent,
  NLayoutHeader,
  NTag,
  NText,
  useMessage,
} from 'naive-ui'
import { ReceiptOutline } from '@vicons/ionicons5'

definePageMeta({ middleware: 'auth' })

const { sessionUser, loadProfile, saveProfile } = useUserProfile()
const message = useMessage()

const formRef = ref<FormInst | null>(null)

const form = reactive({
  subName: sessionUser.value?.name || '',
  subAccount: sessionUser.value?.asn ? `ACT-${sessionUser.value.asn}` : 'ACT-042-0000',
  subAddress: '',
})

const rules: FormRules = {
  subName: {
    required: true,
    message: 'Enter the subscriber name.',
    trigger: ['input', 'blur'],
  },
  subAccount: {
    required: true,
    message: 'Enter the account number.',
    trigger: ['input', 'blur'],
  },
  subAddress: {
    required: true,
    message: 'Enter the billing address.',
    trigger: ['input', 'blur'],
  },
}

const authorizedPrefixes = computed(() => expandAuthorizedPrefixes(sessionUser.value?.allowedPrefixes))

onMounted(() => {
  const existing = loadProfile()
  if (existing) {
    form.subName = existing.subName
    form.subAccount = existing.subAccount
    form.subAddress = existing.subAddress
  }
})

const submit = async () => {
  try {
    await formRef.value?.validate()
  } catch {
    return
  }

  saveProfile({
    subName: form.subName.trim(),
    subAccount: form.subAccount.trim(),
    subAddress: form.subAddress.trim(),
  })

  message.success('Subscriber profile saved.')
  await navigateTo('/')
}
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
                Subscriber Profile
              </NText>
              <NText depth="3" style="font-size: 12px">
                Billing details used on your statement
              </NText>
            </div>
          </NFlex>

          <NButton quaternary size="small" @click="navigateTo('/')">
            Back to workspace
          </NButton>
        </NFlex>
      </div>
    </NLayoutHeader>

    <NLayoutContent content-style="padding: 24px">
      <div style="max-width: 720px; margin: 0 auto">
        <NCard :bordered="false">
          <template #header>Subscriber information</template>

          <NAlert type="info" :bordered="false" style="margin-bottom: 20px">
            Stored locally in your browser for
            <NText strong>{{ sessionUser?.activeMnt || sessionUser?.name }}</NText>.
          </NAlert>

          <NForm
            ref="formRef"
            :model="form"
            :rules="rules"
            label-placement="top"
            @submit.prevent="submit"
          >
            <NFormItem label="Authorized telephony prefixes" :show-feedback="false">
              <NFlex wrap :size="6">
                <NTag
                  v-for="prefix in authorizedPrefixes"
                  :key="prefix"
                  :bordered="false"
                  type="info"
                >
                  {{ prefix }}
                </NTag>
              </NFlex>
            </NFormItem>

            <NFormItem label="Account name" path="subName">
              <NInput v-model:value="form.subName" placeholder="e.g. Yukari Chiba" clearable />
            </NFormItem>

            <NFormItem label="Account number" path="subAccount">
              <NInput v-model:value="form.subAccount" placeholder="e.g. ACT-042-4-0803" clearable />
            </NFormItem>

            <NFormItem label="Billing address" path="subAddress">
              <NInput
                v-model:value="form.subAddress"
                type="textarea"
                placeholder="Line 1&#10;Line 2&#10;City / Network"
                :autosize="{ minRows: 3, maxRows: 6 }"
              />
            </NFormItem>

            <NFlex justify="end" :size="10" style="margin-top: 8px">
              <NButton quaternary @click="navigateTo('/')">Cancel</NButton>
              <NButton type="primary" attr-type="submit">Save &amp; continue</NButton>
            </NFlex>
          </NForm>
        </NCard>
      </div>
    </NLayoutContent>
  </NLayout>
</template>
