<script setup lang="ts">
// The system's date box: always DD/MM/YY, whatever the language of the computer. Type it (050326 or 5/3/26) or pick
// it from the calendar. The value is the same as the browser's own date box gave: "YYYY-MM-DD", or with `with-time`
// "YYYY-MM-DDTHH:mm" (empty while it is incomplete or not a real date).
import { CalendarDate } from "@internationalized/date";

defineOptions({ inheritAttrs: false });
const props = defineProps<{ modelValue?: string | null; withTime?: boolean; disabled?: boolean; min?: string; max?: string; placeholder?: string }>();
const emit = defineEmits<{ "update:modelValue": [value: string]; input: [value: string] }>();
const attrs = useAttrs();
const { t } = useI18n();

// the time a date gets until another one is typed
const DEFAULT_TIME = "10:00";
const datePart = (v: string | null | undefined) => (v ? v.slice(0, 10) : "");
const timePart = (v: string | null | undefined) => (v && v.length > 10 ? v.slice(11, 16) : "");

const text = ref(formatDMY(datePart(props.modelValue)));
const date = ref(datePart(props.modelValue));
const time = ref(timePart(props.modelValue));

const outOfRange = (d: string) => (!!props.min && d < datePart(props.min)) || (!!props.max && d > datePart(props.max));
const value = () => {
  if (!date.value || outOfRange(date.value)) return "";
  return props.withTime ? (time.value ? `${date.value}T${time.value}` : "") : date.value;
};
let sent = props.modelValue ?? "";
function send() {
  const v = value();
  if (v === sent) return;
  sent = v;
  emit("update:modelValue", v);
  emit("input", v);
}
// a value set from outside (a form opening, a quick button) is shown; what is being typed is left alone
watch(
  () => props.modelValue ?? "",
  (v) => {
    if (v === sent) return;
    sent = v;
    date.value = datePart(v);
    time.value = timePart(v);
    text.value = formatDMY(date.value);
  },
);

function onType(raw: string) {
  text.value = addSlashes(raw, text.value);
  date.value = parseTypedDate(text.value) ?? "";
  if (date.value && props.withTime && !time.value) time.value = DEFAULT_TIME;
  send();
}
// leaving the box tidies what was typed (5/3/2026 -> 05/03/26)
function tidy() {
  if (date.value) text.value = formatDMY(date.value);
}
function onTime(v: string) {
  time.value = v;
  send();
}

const open = ref(false);
const toCalendar = (d: string | undefined) => {
  const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(d ?? "");
  return m ? new CalendarDate(Number(m[1]), Number(m[2]), Number(m[3])) : undefined;
};
const picked = computed(() => toCalendar(date.value));
function onPick(v: unknown) {
  if (!v) return;
  date.value = String(v).slice(0, 10);
  text.value = formatDMY(date.value);
  if (props.withTime && !time.value) time.value = DEFAULT_TIME;
  open.value = false;
  send();
}
// something typed that is not a date (or is outside the allowed days)
const wrong = computed(() => (!!text.value && text.value.length >= 6 && !date.value) || (!!date.value && outOfRange(date.value)));
</script>

<template>
  <div class="flex items-center gap-1.5" v-bind="attrs">
    <!-- the whole box reads left to right (also on the Arabic screens), so the numbers and the calendar button keep apart -->
    <div dir="ltr" class="min-w-0 flex-1">
      <UInput
        :model-value="text"
        inputmode="numeric"
        autocomplete="off"
        maxlength="10"
        :placeholder="placeholder || 'dd/mm/yy'"
        :disabled="disabled"
        :color="wrong ? 'error' : undefined"
        :highlight="wrong"
        class="w-full"
        :ui="{ trailing: 'pe-1' }"
        @update:model-value="(v: string | number) => onType(String(v))"
        @blur="tidy"
      >
        <template #trailing>
          <UPopover v-model:open="open">
            <UButton icon="i-lucide-calendar" color="neutral" variant="link" size="xs" :disabled="disabled" :aria-label="t('common.pickDate')" />
            <template #content>
              <UCalendar :model-value="picked" :min-value="toCalendar(min)" :max-value="toCalendar(max)" class="p-2" @update:model-value="onPick" />
            </template>
          </UPopover>
        </template>
      </UInput>
    </div>
    <UInput v-if="withTime" :model-value="time" type="time" :disabled="disabled" class="w-32 shrink-0" @update:model-value="(v: string | number) => onTime(String(v))" />
  </div>
</template>
