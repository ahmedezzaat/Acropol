<script setup lang="ts">
// The quotation module's configuration: VAT and rounding, the offer's lines and quantity rules, defaults, warranty and texts.
// Saved offers keep their own copy, so changing something here only affects new ones.
definePageMeta({ layout: "dashboard", crmPermission: { module: "crm_offers", action: "configure" } });

const { t } = useI18n();
const toast = useToast();
const { hasPermission } = usePermissions();
const supabase = useSupabaseClient<any>();
useHead({ title: computed(() => t("offers.settings")) });

const { data: saved, refresh } = await useSolarSettings();
const s = ref<SolarSettings | null>(null);
const excludes = ref("");
const prerequisites = ref("");
const sizes = ref("");
const sav = ref(solarSavingsSettings());
function reset() {
  s.value = saved.value ? (JSON.parse(JSON.stringify(saved.value)) as SolarSettings) : null;
  if (s.value) {
    s.value.lines ??= []; // before the database update there are none
    s.value.margins ??= {};
    s.value.margins.on_grid ??= [];
  }
  sav.value = solarSavingsSettings(JSON.parse(JSON.stringify(s.value?.savings ?? {})));
  sizes.value = s.value?.quickSizes?.join(", ") ?? "";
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

const num = (v: unknown) => Math.max(0, Number(v) || 0);
function savingsData(): SolarSavingsSettings {
  const x = sav.value;
  return { pricePerKwh: num(x.pricePerKwh), yieldPerKwp: num(x.yieldPerKwp), degradeFirstPct: num(x.degradeFirstPct), degradePct: num(x.degradePct), omPerYear: num(x.omPerYear), increases: x.increases.map((v) => Number(v) || 0) };
}
function addMargin() {
  s.value?.margins?.on_grid?.push({ maxKwp: 0, pct: 25 });
}
function addItem() {
  s.value?.lines.push({ key: `item-${Date.now()}`, component: "", basis: "fixed", qty: 1, print: true });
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
    savings: savingsData(),
    margins: { ...x.margins, on_grid: (x.margins?.on_grid ?? []).map((m) => ({ maxKwp: Number(m.maxKwp), pct: Number(m.pct) })).filter((m) => m.maxKwp > 0 && m.pct >= 0).sort((a, b) => a.maxKwp - b.maxKwp) },
    quickSizes: sizes.value.split(/[,،\s]+/).map(Number).filter((n) => n > 0).sort((a, b) => a - b),
    lines: x.lines.filter((i) => i.component.trim()).map((i) => ({ ...i, qty: Number(i.qty) || 0 })),
    scope: x.scope.filter((i) => i.work.trim()),
    excludes: lines(excludes.value),
    prerequisites: lines(prerequisites.value),
    vatPct: Math.max(0, Number(x.vatPct) || 0),
    priceRounding: Math.max(0, Number(x.priceRounding) || 0),
    validityDays: Number(x.validityDays),
    downPaymentPct: Math.min(100, Math.max(0, Number(x.downPaymentPct))),
  };
  if (!data.lines.some((l) => l.key === "panels") || !data.lines.some((l) => l.key === "inverter")) {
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
        <!-- pricing: the costs and margins live in the catalog -->
        <section class="kords-card space-y-3 p-4">
          <h3 class="font-semibold text-highlighted">{{ t("offers.pricing") }}</h3>
          <div class="grid gap-3 sm:grid-cols-3">
            <UFormField :label="t('offers.vatPct')"><UInput v-model.number="s.vatPct" type="number" min="0" class="w-full" /></UFormField>
            <UFormField :label="t('offers.rounding')" :help="t('offers.roundingHint')"><UInput v-model.number="s.priceRounding" type="number" min="0" class="w-full" /></UFormField>
          </div>
          <UButton v-if="hasPermission('crm_offers', 'view_cost')" to="/crm/offers/catalog" color="neutral" variant="outline" size="sm" icon="i-lucide-boxes" :label="t('offers.catalog.title')" />
        </section>

        <!-- margin by station size -->
        <section class="kords-card space-y-3 p-4">
          <h3 class="font-semibold text-highlighted">{{ t("offers.margins") }}</h3>
          <p class="text-xs text-muted">{{ t("offers.marginsHint") }}</p>
          <div v-for="(m, i) in s.margins!.on_grid" :key="i" class="flex flex-wrap items-end gap-2">
            <UFormField :label="t('offers.upTo')"><UInput v-model.number="m.maxKwp" type="number" min="0" step="any" class="w-32" /></UFormField>
            <UFormField :label="t('offers.marginPct')"><UInput v-model.number="m.pct" type="number" min="0" step="any" class="w-32" /></UFormField>
            <UButton color="error" variant="ghost" icon="i-lucide-trash-2" :aria-label="t('common.delete')" @click="removeAt(s.margins!.on_grid!, i)" />
          </div>
          <UButton color="neutral" variant="outline" size="sm" icon="i-lucide-plus" :label="t('offers.addMargin')" @click="addMargin" />
          <UFormField :label="t('offers.quickSizes')" :help="t('offers.quickSizesHint')"><UInput v-model="sizes" class="w-full sm:w-80" dir="ltr" /></UFormField>
        </section>

        <!-- savings and payback -->
        <section class="kords-card space-y-3 p-4">
          <h3 class="font-semibold text-highlighted">{{ t("offers.save25.title") }}</h3>
          <div class="grid gap-3 sm:grid-cols-5">
            <UFormField :label="t('offers.save25.price')"><UInput v-model.number="sav.pricePerKwh" type="number" min="0" step="any" class="w-full" /></UFormField>
            <UFormField :label="t('offers.save25.yield')"><UInput v-model.number="sav.yieldPerKwp" type="number" min="0" class="w-full" /></UFormField>
            <UFormField :label="t('offers.save25.degradeFirst')"><UInput v-model.number="sav.degradeFirstPct" type="number" min="0" step="any" class="w-full" /></UFormField>
            <UFormField :label="t('offers.save25.degrade')"><UInput v-model.number="sav.degradePct" type="number" min="0" step="any" class="w-full" /></UFormField>
            <UFormField :label="t('offers.save25.om')"><UInput v-model.number="sav.omPerYear" type="number" min="0" class="w-full" /></UFormField>
          </div>

          <h4 class="pt-2 text-sm font-semibold text-highlighted">{{ t("offers.save25.increases") }}</h4>
          <p class="text-xs text-muted">{{ t("offers.save25.increasesHint") }}</p>
          <div class="grid grid-cols-4 gap-2 sm:grid-cols-8">
            <UFormField v-for="(_, i) in sav.increases" :key="i" :label="t('offers.save25.year', { n: i + 2 })">
              <UInput v-model.number="sav.increases[i]" type="number" step="any" class="w-full" />
            </UFormField>
          </div>
        </section>

        <!-- defaults -->
        <section class="kords-card space-y-3 p-4">
          <h3 class="font-semibold text-highlighted">{{ t("offers.defaults") }}</h3>
          <div class="grid gap-3 sm:grid-cols-3">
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

        <!-- the offer's lines and their quantities -->
        <section class="kords-card space-y-3 p-4">
          <h3 class="font-semibold text-highlighted">{{ t("offers.boqItems") }}</h3>
          <p class="text-xs text-muted">{{ t("offers.boqHint") }}</p>
          <div v-for="(it, i) in s.lines" :key="it.key" class="flex flex-wrap items-end gap-2 border-b border-default pb-3" dir="ltr">
            <UFormField label="Component"><UInput v-model="it.component" class="w-56" /></UFormField>
            <UFormField :label="t('offers.rule')"><USelect v-model="it.basis" :items="basisItems" value-key="value" class="w-36" /></UFormField>
            <UFormField :label="t('offers.qty')"><UInput v-model.number="it.qty" type="number" step="any" class="w-28" /></UFormField>
            <UCheckbox :model-value="it.print !== false" :label="t('offers.printed')" class="pb-2" @update:model-value="(v: boolean | 'indeterminate') => (it.print = v === true)" />
            <UButton v-if="it.key !== 'panels' && it.key !== 'inverter'" color="error" variant="ghost" icon="i-lucide-trash-2" :aria-label="t('common.delete')" @click="removeAt(s.lines, i)" />
          </div>
          <UButton color="neutral" variant="outline" size="sm" icon="i-lucide-plus" :label="t('offers.addItem')" @click="addItem" />
          <UAlert v-if="s.lines.filter((l) => l.print !== false).length > 14" color="warning" variant="subtle" :title="t('offers.manyItems')" />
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
