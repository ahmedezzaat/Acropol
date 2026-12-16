<script setup lang="ts">
// The solar water heater price list, changed whenever the prices change. Saved offers keep their own prices.
definePageMeta({ layout: "dashboard", crmPermission: { module: "crm_offers", action: "configure" } });

const { t } = useI18n();
const toast = useToast();
const supabase = useSupabaseClient<any>();
useHead({ title: computed(() => t("offers.heater.prices")) });

const { data: settings, refresh } = await useHeaterSettings();
const form = ref<HeaterSettings | null>(settings.value ? JSON.parse(JSON.stringify(settings.value)) : null);

function addSize() {
  form.value?.models.push({ liters: 0, price: 0, collectors: 1, area: 2 });
}
function removeSize(i: number) {
  form.value?.models.splice(i, 1);
}
const wrong = computed(() => {
  const models = form.value?.models ?? [];
  const sizes = new Set(models.map((m) => Number(m.liters)));
  return sizes.size !== models.length || models.some((m) => !(Number(m.liters) > 0) || !(Number(m.price) > 0) || !(Number(m.collectors) > 0));
});

const saving = ref(false);
async function save() {
  const f = form.value;
  if (!f || wrong.value || saving.value) return;
  saving.value = true;
  const data: HeaterSettings = {
    ...f,
    models: f.models
      .map((m) => ({ liters: Number(m.liters), price: Number(m.price), collectors: Number(m.collectors), area: Number(m.area) || 0 }))
      .sort((a, b) => a.liters - b.liters),
    downPaymentPct: Math.min(100, Math.max(0, Number(f.downPaymentPct) || 0)),
    validityDays: Number(f.validityDays) || 0,
  };
  const { data: rows, error } = await supabase.from("heater_offer_settings").update({ data, updated_at: new Date().toISOString() }).eq("id", true).select("id");
  saving.value = false;
  if (error || !rows?.length) {
    toast.add({ title: t("offers.saveFailed"), description: error?.message, color: "error" });
    return;
  }
  form.value = JSON.parse(JSON.stringify(data));
  await refresh();
  toast.add({ title: t("offers.settingsSaved"), color: "success" });
}
</script>

<template>
  <UDashboardPanel :ui="{ body: 'kords-canvas !p-3 sm:!p-6' }">
    <template #header>
      <UDashboardNavbar :title="t('offers.heater.prices')">
        <template #leading>
          <UDashboardSidebarCollapse />
        </template>
        <template #right>
          <UButton to="/crm/offers" color="neutral" variant="ghost" :label="t('offers.title')" />
          <UButton icon="i-lucide-save" :label="t('common.save')" :loading="saving" :disabled="!form || wrong" @click="save" />
        </template>
      </UDashboardNavbar>
    </template>

    <template #body>
      <UAlert v-if="!form" color="error" variant="subtle" icon="i-lucide-triangle-alert" :title="t('offers.noSettings')" />
      <div v-else class="max-w-3xl space-y-4">
        <section class="kords-card space-y-3 p-4">
          <h3 class="text-sm font-semibold text-highlighted">{{ t("offers.heater.sizes") }}</h3>
          <div v-for="(m, i) in form.models" :key="i" class="grid grid-cols-2 items-end gap-2 sm:grid-cols-[1fr_1.4fr_1fr_1fr_auto]">
            <UFormField :label="t('offers.heater.litres')"><UInput v-model.number="m.liters" type="number" min="1" class="w-full" /></UFormField>
            <UFormField :label="t('offers.heater.price')"><UInput v-model.number="m.price" type="number" min="0" class="w-full" /></UFormField>
            <UFormField :label="t('offers.heater.collectors')"><UInput v-model.number="m.collectors" type="number" min="1" class="w-full" /></UFormField>
            <UFormField :label="t('offers.heater.area')"><UInput v-model.number="m.area" type="number" min="0" step="0.1" class="w-full" /></UFormField>
            <UButton color="error" variant="ghost" icon="i-lucide-trash-2" :aria-label="t('common.delete')" @click="removeSize(i)" />
          </div>
          <UButton size="sm" color="neutral" variant="outline" icon="i-lucide-plus" :label="t('offers.heater.addSize')" @click="addSize" />
          <p v-if="wrong" class="text-sm text-warning">{{ t("offers.heater.badSizes") }}</p>
        </section>

        <section class="kords-card space-y-3 p-4">
          <h3 class="text-sm font-semibold text-highlighted">{{ t("offers.heater.defaults") }}</h3>
          <USwitch v-model="form.vatIncluded" :label="t('offers.heater.vat')" />
          <div class="grid grid-cols-2 gap-3 sm:grid-cols-3">
            <UFormField :label="t('offers.heater.downPct')"><UInput v-model.number="form.downPaymentPct" type="number" min="0" max="100" class="w-full" /></UFormField>
            <UFormField :label="t('offers.validity')"><UInput v-model.number="form.validityDays" type="number" min="1" class="w-full" /></UFormField>
            <UFormField :label="t('offers.heater.maintenance')"><UInput v-model.number="form.warranty.maintenanceMonths" type="number" min="0" class="w-full" /></UFormField>
            <UFormField :label="t('offers.heater.warCollector')"><UInput v-model.number="form.warranty.collectorYears" type="number" min="0" class="w-full" /></UFormField>
            <UFormField :label="t('offers.heater.warTank')"><UInput v-model.number="form.warranty.tankYears" type="number" min="0" class="w-full" /></UFormField>
            <UFormField :label="t('offers.heater.warParts')"><UInput v-model.number="form.warranty.partsYears" type="number" min="0" class="w-full" /></UFormField>
          </div>
        </section>
      </div>
    </template>
  </UDashboardPanel>
</template>
