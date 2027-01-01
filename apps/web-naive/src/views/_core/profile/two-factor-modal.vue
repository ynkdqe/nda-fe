<script setup lang="ts">
import type { TwoFactorApi } from '#/models/account';

import { computed, ref } from 'vue';

import { useVbenModal } from '@vben/common-ui';

import { useClipboard } from '@vueuse/core';
import { NButton, NInput, NQrCode, NSpin } from 'naive-ui';

import { message } from '#/adapter/naive';
import { getAuthenticationCodeApi, updateTwoFactorApi } from '#/api';
import { $t } from '#/locales';

const emit = defineEmits<{ codeLoaded: []; updated: [enabled: boolean] }>();

const CODE_LENGTH = 6;

/** Trạng thái sẽ áp dụng khi xác nhận: true là bật, false là tắt. */
const enable = ref(true);
const code = ref('');
const authentication = ref<null | TwoFactorApi.AuthenticationCode>(null);
const loading = ref(false);
const saving = ref(false);
const submitFailed = ref(false);
// Bỏ qua phản hồi của lần mở trước nếu modal đã đóng hoặc được mở lại.
let loadVersion = 0;

const { copied, copy } = useClipboard({ legacy: true });

const canSubmit = computed(
  () =>
    code.value.length === CODE_LENGTH &&
    !saving.value &&
    (!enable.value || authentication.value !== null),
);

function handleCodeChange(value: string) {
  code.value = value.replaceAll(/\D/g, '').slice(0, CODE_LENGTH);
  submitFailed.value = false;
}

function reset() {
  loadVersion += 1;
  code.value = '';
  authentication.value = null;
  loading.value = false;
  submitFailed.value = false;
}

async function loadAuthenticationCode() {
  loadVersion += 1;
  const version = loadVersion;
  loading.value = true;
  try {
    const result = await getAuthenticationCodeApi();
    // Lần đầu lấy khóa, backend tạo khóa mới và làm đổi concurrencyStamp của hồ sơ.
    emit('codeLoaded');
    if (version === loadVersion) authentication.value = result.data ?? null;
  } catch {
    // Interceptor đã báo lỗi; modal hiển thị nút thử lại.
  } finally {
    if (version === loadVersion) loading.value = false;
  }
}

async function handleSubmit() {
  if (!canSubmit.value) return;

  const nextEnabled = enable.value;
  let succeeded = false;
  saving.value = true;
  submitFailed.value = false;
  modalApi.lock();
  try {
    await updateTwoFactorApi({
      enable: nextEnabled,
      verificationCode: code.value,
    });
    succeeded = true;
  } catch {
    code.value = '';
    submitFailed.value = true;
  } finally {
    saving.value = false;
    modalApi.unlock();
  }
  if (!succeeded) return;

  message.success(
    $t(
      nextEnabled
        ? 'page.profile.twoFactor.enableSuccess'
        : 'page.profile.twoFactor.disableSuccess',
    ),
  );
  emit('updated', nextEnabled);
  await modalApi.close();
}

const [Modal, modalApi] = useVbenModal({
  fullscreenButton: false,
  onBeforeClose: () => !saving.value,
  onConfirm: handleSubmit,
  onOpenChange(open) {
    reset();
    if (open && enable.value) void loadAuthenticationCode();
  },
});

defineExpose({
  open(nextEnabled: boolean) {
    enable.value = nextEnabled;
    modalApi.open();
  },
});
</script>

<template>
  <Modal
    :title="
      $t(
        enable
          ? 'page.profile.twoFactor.enableTitle'
          : 'page.profile.twoFactor.disableTitle',
      )
    "
    :confirm-text="
      $t(
        enable
          ? 'page.profile.twoFactor.enable'
          : 'page.profile.twoFactor.disable',
      )
    "
    :cancel-text="$t('page.profile.twoFactor.cancel')"
    :confirm-disabled="!canSubmit"
    :confirm-loading="saving"
    :close-on-click-modal="false"
    class="md:w-[440px]"
  >
    <div class="flex flex-col gap-4">
      <template v-if="enable">
        <p class="text-sm">{{ $t('page.profile.twoFactor.scanHint') }}</p>
        <div class="flex min-h-52 items-center justify-center">
          <NSpin v-if="loading" />
          <NQrCode
            v-else-if="authentication"
            :value="authentication.otpAuth"
            :size="184"
            error-correction-level="M"
            class="!box-content"
          />
          <div v-else class="flex flex-col items-center gap-2 text-sm">
            <p>{{ $t('page.profile.twoFactor.loadFailed') }}</p>
            <NButton size="small" @click="loadAuthenticationCode">
              {{ $t('page.profile.twoFactor.retry') }}
            </NButton>
          </div>
        </div>
        <div v-if="authentication" class="flex flex-col gap-1 text-sm">
          <p class="text-muted-foreground">
            {{ $t('page.profile.twoFactor.manualKey') }}
          </p>
          <div class="flex items-center justify-between gap-2">
            <code class="break-words">{{ authentication.sharedKey }}</code>
            <NButton
              size="small"
              @click="copy(authentication.sharedKey.replaceAll(' ', ''))"
            >
              {{
                $t(
                  copied
                    ? 'page.profile.twoFactor.copied'
                    : 'page.profile.twoFactor.copy',
                )
              }}
            </NButton>
          </div>
        </div>
      </template>
      <p v-else class="text-sm">
        {{ $t('page.profile.twoFactor.disableHint') }}
      </p>

      <div class="flex flex-col gap-1">
        <label for="two-factor-code" class="text-sm font-medium">
          {{ $t('page.profile.twoFactor.codeLabel') }}
        </label>
        <NInput
          :value="code"
          :disabled="saving"
          :status="submitFailed ? 'error' : undefined"
          :input-props="{
            id: 'two-factor-code',
            autocomplete: 'one-time-code',
            inputmode: 'numeric',
          }"
          placeholder="000000"
          @update:value="handleCodeChange"
          @keydown.enter.prevent="handleSubmit"
        />
        <p v-if="submitFailed" role="alert" class="text-sm text-destructive">
          {{ $t('page.profile.twoFactor.submitFailed') }}
        </p>
      </div>
    </div>
  </Modal>
</template>
