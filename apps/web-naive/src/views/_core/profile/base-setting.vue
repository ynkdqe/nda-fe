<script setup lang="ts">
import type { VbenFormSchema } from '#/adapter/form';

import { computed, nextTick, onMounted, ref } from 'vue';

import { ProfileBaseSetting } from '@vben/common-ui';

import { z } from '#/adapter/form';
import { message } from '#/adapter/naive';
import { getUserInfoApi, updateUserInfoApi } from '#/api';
import { $t } from '#/locales';
import { useAuthStore } from '#/store';
import { dateOnlyToTimestamp, toDateOnlyString } from '#/utils/date';

const props = defineProps<{ pendingAvatar?: string }>();
const emit = defineEmits<{ saved: [] }>();

const saving = ref(false);
const profileReady = ref(false);
let profileSnapshot: Record<string, unknown> = {};
const authStore = useAuthStore();
const profileBaseSettingRef = ref();

const MIN_BIRTH_DATE = new Date(1900, 0, 1).getTime();

function isValidBirthDate(timestamp: number) {
  return timestamp >= MIN_BIRTH_DATE && timestamp <= Date.now();
}

const formSchema = computed((): VbenFormSchema[] => {
  return [
    {
      fieldName: 'realName',
      component: 'Input',
      label: $t('page.profile.realName'),
      componentProps: {
        disabled: true,
      },
    },
    {
      fieldName: 'username',
      component: 'Input',
      label: $t('page.profile.username'),
      componentProps: {
        disabled: true,
      },
    },
    {
      fieldName: 'email',
      component: 'Input',
      label: $t('page.profile.email'),
      componentProps: {
        disabled: true,
      },
    },
    {
      fieldName: 'phoneNumber',
      component: 'Input',
      label: $t('page.profile.phoneNumber'),
    },
    {
      fieldName: 'birthDate',
      component: 'DatePicker',
      label: $t('page.profile.birthday'),
      componentProps: {
        isDateDisabled: (timestamp: number) => !isValidBirthDate(timestamp),
        type: 'date',
      },
      // Gõ tay không bị isDateDisabled chặn nên phải kiểm tra lại khi lưu.
      rules: z
        .number()
        .nullish()
        .refine(
          (value) =>
            value === null || value === undefined || isValidBirthDate(value),
          { message: $t('page.profile.birthdayInvalid') },
        ),
    },
  ];
});

async function handleSubmit(values: any) {
  if (saving.value || !profileReady.value) return;
  saving.value = true;
  try {
    const data = {
      ...profileSnapshot,
      ...values,
      birthDate: toDateOnlyString(values.birthDate),
    };
    if (props.pendingAvatar !== undefined) data.avatar = props.pendingAvatar;
    await updateUserInfoApi(data);
    emit('saved');
    message.success($t('page.profile.updateSuccess'));
    profileReady.value = false;
    const profile = await authStore.fetchUserInfo();
    fillForm(profile);
  } catch {
    // handled by request interceptor
  } finally {
    saving.value = false;
  }
}

function fillForm(data: any) {
  if (!data) return;
  profileSnapshot = { ...data };

  const values = {
    ...data,
    email: data.email || '',
    realName: data.realName || data.name || '',
    username: data.username || data.userName || '',
    phoneNumber: data.phoneNumber || '',
    birthDate: dateOnlyToTimestamp(data.birthDate),
  };
  profileBaseSettingRef.value?.getFormApi()?.setValues(values);
  profileReady.value = true;
}

/** Bật/tắt 2FA làm đổi concurrencyStamp; cập nhật nó mà giữ nguyên dữ liệu đang nhập. */
function updateConcurrencyStamp(concurrencyStamp: string) {
  profileSnapshot = { ...profileSnapshot, concurrencyStamp };
}

defineExpose({ updateConcurrencyStamp });

onMounted(async () => {
  await nextTick();
  try {
    fillForm(await getUserInfoApi());
  } catch {
    // Do not submit a profile without its original concurrency stamp.
  }
});
</script>

<template>
  <p v-if="pendingAvatar" class="mb-4 text-sm text-primary">
    {{ $t('page.profile.avatarUpload.pendingSave') }}
  </p>
  <ProfileBaseSetting
    ref="profileBaseSettingRef"
    :form-schema="formSchema"
    @submit="handleSubmit"
  />
</template>
