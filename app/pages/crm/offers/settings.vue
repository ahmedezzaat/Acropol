<script setup lang="ts">
// The quotation module's configuration: prices, inverter table, bill of quantities rules, defaults, warranty and texts.
// Saved offers keep their own copy, so changing something here only affects new ones.
definePageMeta({ layout: "dashboard", crmPermission: { module: "crm_offers", action: "configure" } });

const { t } = useI18n();
const toast = useToast();
const supabase = useSupabaseClient<any>();
useHead({ title: computed(() => t("offers.settings")) });

const { data: saved, refresh } = await useSolarSettings();
const s = ref<SolarSettings | null>(null);
const excludes = ref("");
const prerequisites = ref("");
function reset() {
  s.value = saved.value ? (JSON.parse(JSON.stringify(saved.value)) as SolarSettings) : null;
  excludes.value = s.value?.excludes.join("\n") ?? "";
  prerequisites.value = s.value?.prerequisites.join("\n") ?? "";
}
reset();

const basisItems = computed(() => [
  { label: t("offers.basis.fixed"), value: "fixed" },
  { label: t("offers.basis.per_kwp"), value: "per_kwp" },
  { label: t("offers.basis.per_panel"), value: "per_panel" },
]);
function removeAt(list: unknown[], i: number) {
  list.splice(i, 1);
}
const lines = (v: string) => v.split("\n").map((x) => x.trim()).filter(Boolean);

function addPrice() {
  s.value?.prices.push({ kwp: 0, price: 0 });
}
function addInverter() {
  s.value?.inverters.push({ maxKwp: 0, model: "", kw: 0, strings: 2, combinerBreaker: "", acCable: "", acBreaker: "" });
}
function addItem() {
  s.value?.items.push({ key: `item-${Date.now()}`, component: "", brand: "", spec: "", unit: "pcs", origin: "", warranty: "1 year", basis: "fixed", qty: 1 });
}
function addScope() {
  s.value?.scope.push({ work: "", description: "", included: true });
}

const saving = ref(false);
async function save() {
  const x = s.value;
  if (!x || saving.value) return;
  const data: SolarSettings = {
    ...x,
    prices: x.prices.filter((p) => Number(p.kwp) > 0 && Number(p.price) > 0).map((p) => ({ kwp: Number(p.kwp), price: Number(p.price) })).sort((a, b) => a.kwp - b.kwp),
    inverters: x.inverters.filter((i) => i.model.trim() && Number(i.maxKwp) > 0).map((i) => ({ ...i, maxKwp: Number(i.maxKwp), kw: Number(i.kw), strings: Number(i.strings) })),
    items: x.items.filter((i) => i.component.trim()).map((i) => ({ ...i, qty: Number(i.qty) || 0 })),
    scope: x.scope.filter((i) => i.work.trim()),
    excludes: lines(excludes.value),
    prerequisites: lines(prerequisites.value),
    panelWp: Number(x.panelWp),
    validityDays: Number(x.validityDays),
    downPaymentPct: Math.min(100, Math.max(0, Number(x.downPaymentPct))),
  };
  if (!data.panelWp || !data.inverters.length || !data.items.length) {
    toast.add({ title: t("offers.settingsIncomplete"), color: "error" });
    return;
  }
  saving.value = true;
  // an update the rules refuse changes nothing and says nothing: ask for the row back
  const { data: done, error } = await supabase.from("solar_offer_settings").update({ data, updated_at: new Date().toISOString() }).eq("id", true).select("id");
  saving.value = false;
  if (error || !done?.length) {
    toast.add({ title: t("offers.saveFailed"), description: error?.message, color: "error" });
    return;
  }
  await refresh();
  reset();
  toast.add({ title: t("offers.settingsSaved"), color: "success" });
}
</script>

<template>
  <UDashboardPanel :ui="{ body: 'kords-canvas !p-3 sm:!p-6' }">
    <template #header>
      <UDashboardNavbar :title="t('offers.settings')">
        <template #leading>
          <UDashboardSidebarCollapse />
        </template>
        <template #right>
          <UButton to="/crm/offers" color="neutral" variant="ghost" :label="t('offers.title')" />
          <UButton icon="i-lucide-save" :label="t('common.save')" :loading="saving" :disabled="!s" @click="save" />
        </template>
      </UDashboardNavbar>
    </template>

    <template #body>
      <UAlert v-if="!s" color="error" variant="subtle" icon="i-lucide-triangle-alert" :title="t('offers.noSettings')" />
      <div v-else class="max-w-5xl space-y-4">
        <!-- prices -->
        <section class="kords-card space-y-3 p-4">
          <h3 class="font-semibold text-highlighted">{{ t("offers.prices") }}</h3>
          <div v-for="(p, i) in s.prices" :key="i" class="flex flex-wrap items-end gap-2">
            <UFormField :label="t('offers.size')"><UInput v-model.number="p.kwp" type="number" step="0.5" class="w-28" /></UFormField>
            <UFormField :label="t('offers.price')"><UInput v-model.number="p.price" type="number" class="w-40" /></UFormField>
            <UButton color="error" variant="ghost" icon="i-lucide-trash-2" :aria-label="t('common.delete')" @click="removeAt(s.prices, i)" />
          </div>
          <UButton color="neutral" variant="outline" size="sm" icon="i-lucide-plus" :label="t('offers.addPrice')" @click="addPrice" />
          <UCheckbox v-model="s.allowPriceEdit" :label="t('offers.allowPriceEdit')" />
        </section>

        <!-- defaults -->
        <section class="kords-card space-y-3 p-4">
          <h3 class="font-semibold text-highlighted">{{ t("offers.defaults") }}</h3>
          <div class="grid gap-3 sm:grid-cols-3">
            <UFormField :label="t('offers.panelBrand')"><UInput v-model="s.panelBrand" class="w-full" /></UFormField>
            <UFormField :label="t('offers.panelWp')"><UInput v-model.number="s.panelWp" type="number" class="w-full" /></UFormField>
            <UFormField :label="t('offers.inverterBrand')"><UInput v-model="s.inverterBrand" class="w-full" /></UFormField>
            <UFormField :label="t('offers.validity')"><UInput v-model.number="s.validityDays" type="number" class="w-full" /></UFormField>
            <UFormField :label="t('offers.downPayment')"><UInput v-model.number="s.downPaymentPct" type="number" class="w-full" /></UFormField>
          </div>
          <h4 class="pt-2 text-sm font-semibold text-highlighted">{{ t("offers.warranty") }}</h4>
          <div class="grid gap-3 sm:grid-cols-5">
            <UFormField :label="t('offers.wSystem')"><UInput v-model.number="s.warranty.systemMonths" type="number" class="w-full" /></UFormField>
            <UFormField :label="t('offers.wPerformance')"><UInput v-model.number="s.warranty.panelPerformanceYears" type="number" class="w-full" /></UFormField>
            <UFormField :label="t('offers.wProduct')"><UInput v-model.number="s.warranty.panelProductYears" type="number" class="w-full" /></UFormField>
            <UFormField :label="t('offers.wInverter')"><UInput v-model.number="s.warranty.inverterYears" type="number" class="w-full" /></UFormField>
            <UFormField :label="t('offers.wStructure')"><UInput v-model.number="s.warranty.structureYears" type="number" class="w-full" /></UFormField>
          </div>
        </section>

        <!-- inverters -->
        <section class="kords-card space-y-3 p-4">
          <h3 class="font-semibold text-highlighted">{{ t("offers.inverterTable") }}</h3>
          <div v-for="(inv, i) in s.inverters" :key="i" class="flex flex-wrap items-end gap-2 border-b border-default pb-3" dir="ltr">
            <UFormField :label="t('offers.upTo')"><UInput v-model.number="inv.maxKwp" type="number" step="0.5" class="w-24" /></UFormField>
            <UFormField :label="t('offers.model')"><UInput v-model="inv.model" class="w-40" /></UFormField>
            <UFormField label="kW"><UInput v-model.number="inv.kw" type="number" class="w-20" /></UFormField>
            <UFormField label="Strings"><UInput v-model.number="inv.strings" type="number" class="w-20" /></UFormField>
            <UFormField label="DC MCCB"><UInput v-model="inv.combinerBreaker" class="w-24" /></UFormField>
            <UFormField label="AC cable"><UInput v-model="inv.acCable" class="w-36" /></UFormField>
            <UFormField label="AC MCCB"><UInput v-model="inv.acBreaker" class="w-24" /></UFormField>
            <UButton color="error" variant="ghost" icon="i-lucide-trash-2" :aria-label="t('common.delete')" @click="removeAt(s.inverters, i)" />
          </div>
          <UButton color="neutral" variant="outline" size="sm" icon="i-lucide-plus" :label="t('offers.addInverter')" @click="addInverter" />
        </section>

        <!-- bill of quantities -->
        <section class="kords-card space-y-3 p-4">
          <h3 class="font-semibold text-highlighted">{{ t("offers.boqItems") }}</h3>
          <p class="text-xs text-muted" dir="ltr">{panelBrand} {panelWp} {inverterBrand} {model} {strings} {combinerBreaker} {acCable} {acBreaker}</p>
          <div v-for="(it, i) in s.items" :key="it.key" class="flex flex-wrap items-end gap-2 border-b border-default pb-3" dir="ltr">
            <UFormField label="Component"><UInput v-model="it.component" class="w-44" /></UFormField>
            <UFormField label="Brand"><UInput v-model="it.brand" class="w-52" /></UFormField>
            <UFormField label="Specification"><UInput v-model="it.spec" class="w-56" /></UFormField>
            <UFormField label="Unit"><UInput v-model="it.unit" class="w-20" /></UFormField>
            <UFormField label="Origin"><UInput v-model="it.origin" class="w-28" /></UFormField>
            <UFormField label="Warranty"><UInput v-model="it.warranty" class="w-48" /></UFormField>
            <UFormField :label="t('offers.rule')"><USelect v-model="it.basis" :items="basisItems" value-key="value" class="w-36" /></UFormField>
            <UFormField :label="t('offers.qty')"><UInput v-model.number="it.qty" type="number" step="0.05" class="w-24" /></UFormField>
            <UButton color="error" variant="ghost" icon="i-lucide-trash-2" :aria-label="t('common.delete')" @click="removeAt(s.items, i)" />
          </div>
          <UButton color="neutral" variant="outline" size="sm" icon="i-lucide-plus" :label="t('offers.addItem')" @click="addItem" />
          <UAlert v-if="s.items.length > 14" color="warning" variant="subtle" :title="t('offers.manyItems')" />
        </section>

        <!-- scope and terms -->
        <section class="kords-card space-y-3 p-4">
          <h3 class="font-semibold text-highlighted">{{ t("offers.scope") }}</h3>
          <div v-for="(w, i) in s.scope" :key="i" class="flex flex-wrap items-center gap-2" dir="ltr">
            <UInput v-model="w.work" class="w-48" />
            <UInput v-model="w.description" class="min-w-64 flex-1" />
            <UCheckbox v-model="w.included" :label="t('offers.included')" />
            <UButton color="error" variant="ghost" icon="i-lucide-trash-2" :aria-label="t('common.delete')" @click="removeAt(s.scope, i)" />
          </div>
          <UButton color="neutral" variant="outline" size="sm" icon="i-lucide-plus" :label="t('offers.addScope')" @click="addScope" />
          <div class="grid gap-3 sm:grid-cols-2">
            <UFormField :label="t('offers.prerequisites')" :help="t('offers.onePerLine')"><UTextarea v-model="prerequisites" :rows="6" dir="ltr" class="w-full" /></UFormField>
            <UFormField :label="t('offers.excludes')" :help="t('offers.onePerLine')"><UTextarea v-model="excludes" :rows="6" dir="ltr" class="w-full" /></UFormField>
          </div>
        </section>
      </div>
    </template>
  </UDashboardPanel>
</template>
