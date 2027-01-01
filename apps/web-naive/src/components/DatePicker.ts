import { defineComponent, h, mergeProps, ref } from 'vue';

import { NDatePicker } from 'naive-ui';

import { formatDateInput } from '#/utils/date';

const DATE_FORMAT = 'dd-MM-yyyy';

/**
 * Chạy ở pha capture, trước khi NDatePicker đọc nội dung.
 * Bỏ qua khi con trỏ ở giữa để không làm nhảy con trỏ lúc sửa từng phần.
 */
function handleInputCapture(event: Event) {
  const input = event.target;
  if (
    input instanceof HTMLInputElement &&
    input.selectionStart === input.value.length
  ) {
    input.value = formatDateInput(input.value);
  }
}

/**
 * Ô ngày dùng chung, nhận mọi prop của NDatePicker.
 * `date` và `daterange` mặc định hiển thị `dd-MM-yyyy`, gõ `11041995` tự thành `11-04-1995`.
 * Loại khác (datetime, month...) hoặc format khác giữ nguyên hành vi của NDatePicker.
 */
export const DatePicker = defineComponent({
  name: 'DatePicker',
  inheritAttrs: false,
  setup(_props, { attrs, expose, slots }) {
    const pickerRef = ref<InstanceType<typeof NDatePicker>>();
    expose({
      blur: () => pickerRef.value?.blur(),
      focus: () => pickerRef.value?.focus(),
    });

    return () => {
      const type = attrs.type ?? 'date';
      const format = attrs.format ?? DATE_FORMAT;
      const quickInput =
        (type === 'date' || type === 'daterange') && format === DATE_FORMAT;

      return h(
        NDatePicker,
        mergeProps(
          attrs,
          quickInput ? { format, onInputCapture: handleInputCapture } : {},
          { ref: pickerRef },
        ),
        slots,
      );
    };
  },
}) as unknown as typeof NDatePicker;
