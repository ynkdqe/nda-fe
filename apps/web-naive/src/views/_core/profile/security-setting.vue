<script setup lang="ts">
import type { Recordable } from '@vben/types';

import { computed, ref } from 'vue';

import { ProfileSecuritySetting } from '@vben/common-ui';
import { useUserStore } from '@vben/stores';

import { $t } from '#/locales';
import { useAuthStore } from '#/store';

import TwoFactorModal from './two-factor-modal.vue';

const emit = defineEmits<{ profileChanged: [concurrencyStamp: string] }>();

const MFA_FIELD = 'securityMfa';

const authStore = useAuthStore();
const userStore = useUserStore();
const twoFactorModalRef = ref<InstanceType<typeof TwoFactorModal>>();

const twoFactorEnabled = computed(
  () => userStore.userInfo?.twoFactorEnabled === true,
);

const formSchema = computed(() => {
  return [
    {
      value: true,
      fieldName: 'accountPassword',
      label: $t('page.profile.accountPassword'),
      description: $t('page.profile.passwordStrengthStrong'),
    },
    {
      value: true,
      fieldName: 'securityPhone',
      label: $t('page.profile.securityPhone'),
      description: $t('page.profile.boundPhone', { phone: '138****8293' }),
    },
    {
      value: twoFactorEnabled.value,
      fieldName: MFA_FIELD,
      label: $t('page.profile.mfaDevice'),
      description: $t(
        twoFactorEnabled.value
          ? 'page.profile.twoFactor.enabled'
          : 'page.profile.mfaNotBound',
      ),
    },
  ];
});

// Công tắc chỉ đổi sau khi backend xác nhận mã trong modal.
function handleChange({ fieldName, value }: Recordable<any>) {
  if (fieldName === MFA_FIELD) twoFactorModalRef.value?.open(value);
}

async function refreshProfile() {
  try {
    await authStore.fetchUserInfo();
    emit('profileChanged', userStore.userInfo?.concurrencyStamp);
  } catch {
    // Interceptor đã báo lỗi tải lại hồ sơ.
  }
}

async function handleUpdated(enabled: boolean) {
  if (userStore.userInfo) {
    userStore.setUserInfo({ ...userStore.userInfo, twoFactorEnabled: enabled });
  }
  await refreshProfile();
}
</script>
<template>
  <ProfileSecuritySetting :form-schema="formSchema" @change="handleChange" />
  <TwoFactorModal
    ref="twoFactorModalRef"
    @code-loaded="refreshProfile"
    @updated="handleUpdated"
  />
</template>
