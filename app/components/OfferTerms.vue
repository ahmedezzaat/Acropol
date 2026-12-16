<script setup lang="ts">
// What one offer includes and leaves out. It starts from the text in the offer settings and can be changed here
// without changing that default. The two lists are typed one item per line.
export interface OfferTermsValue {
  scope: SolarScopeLine[];
  excludes: string;
  prerequisites: string;
}
const terms = defineModel<OfferTermsValue>({ required: true });
defineEmits<{ reset: [] }>();

const { t } = useI18n();
const open = ref(false);
function toggle() {
  open.value = !open.value;
}
function addLine() {
  terms.value.scope.push({ work: "", description: "", included: true });
}
function removeLine(i: number) {
  terms.value.scope.splice(i, 1);
}
const included = computed(() => terms.value.scope.filter((x) => x.included).length);
</script>

<template>
  <section class="kords-card space-y-3 p-4">
    <button type="button" class="flex w-full items-center justify-between gap-2 text-start" :aria-expanded="open" @click="toggle">
      <span class="font-semibold text-highlighted">{{ t("offers.terms.title") }}</span>
      <span class="flex items-center gap-2 text-xs text-muted">
        {{ t("offers.terms.count", { yes: included, no: terms.scope.length - included }) }}
        <UIcon :name="open ? 'i-lucide-chevron-up' : 'i-lucide-chevron-down'" class="size-4" />
      </span>
    </button>
    <template v-if="open">
      <div v-for="(x, i) in terms.scope" :key="i" class="space-y-2 rounded-lg border border-default p-2">
        <div class="flex items-center gap-2">
          <UInput v-model="x.work" :placeholder="t('offers.terms.work')" size="sm" class="flex-1" dir="auto" />
          <USwitch v-model="x.included" :label="x.included ? t('offers.terms.included') : t('offers.terms.notIncluded')" />
          <UButton size="xs" color="error" variant="ghost" icon="i-lucide-trash-2" :aria-label="t('common.delete')" @click="removeLine(i)" />
        </div>
        <UInput v-model="x.description" :placeholder="t('offers.terms.description')" size="sm" class="w-full" dir="auto" />
      </div>
      <UButton size="sm" color="neutral" variant="outline" icon="i-lucide-plus" :label="t('offers.terms.add')" @click="addLine" />
      <UFormField :label="t('offers.excludes')" :help="t('offers.onePerLine')"><UTextarea v-model="terms.excludes" :rows="6" dir="auto" class="w-full" /></UFormField>
      <UFormField :label="t('offers.prerequisites')" :help="t('offers.onePerLine')"><UTextarea v-model="terms.prerequisites" :rows="6" dir="auto" class="w-full" /></UFormField>
      <UButton size="sm" color="neutral" variant="ghost" icon="i-lucide-rotate-ccw" :label="t('offers.terms.reset')" @click="$emit('reset')" />
    </template>
  </section>
</template>
