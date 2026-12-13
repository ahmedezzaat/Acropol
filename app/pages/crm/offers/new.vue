<script setup lang="ts">
// A new offer (?deal=<id>), or a new revision of a saved one (?from=<id>): the form on one side, the printed pages on the other.
definePageMeta({ layout: "dashboard", crmPermission: { module: "crm_offers", action: "create" } });

const { t } = useI18n();
const route = useRoute();
const toast = useToast();
const supabase = useSupabaseClient<any>();
const { hasPermission } = usePermissions();
useHead({ title: computed(() => t("offers.new")) });

const { data: settings } = await useSolarSettings();

const fromId = typeof route.query.from === "string" ? route.query.from : null;
const { data: from } = await useAsyncData(`solar-from-${fromId}`, async () => {
  if (!fromId) return null;
  const { data } = await supabase.from("solar_quotations").select("id, seq, revision, deal_id, data").eq("id", fromId).maybeSingle();
  return data as { id: string; seq: number; revision: number; deal_id: string; data: SolarOfferData } | null;
});

interface DealRow {
  id: string;
  title: string;
  lead: { name: string; company_name: string | null; lead_type: string | null } | null;
  customer: { name: string; company: string | null } | null;
}
const { data: deals } = await useAsyncData("solar-offer-deals", () =>
  fetchAll<DealRow>((a, b) =>
    supabase.from("deals").select("id, title, lead:leads(name, company_name, lead_type), customer:customers(name, company)").order("created_at", { ascending: false }).order("id").range(a, b) as never,
  ),
);
const contactName = (d: DealRow | undefined) => {
  if (!d) return "";
  if (d.customer) return d.customer.company || d.customer.name;
  if (d.lead) return d.lead.lead_type === "company" && d.lead.company_name ? d.lead.company_name : d.lead.name;
  return d.title;
};
const dealItems = computed(() => (deals.value ?? []).map((d) => ({ label: `${contactName(d)} — ${d.title}`, value: d.id })));

const today = () => {
  const d = new Date();
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
};
const old = from.value?.data;
const dealId = ref<string | undefined>(from.value?.deal_id ?? (typeof route.query.deal === "string" ? route.query.deal : undefined));
const form = reactive({
  clientName: old?.clientName ?? "",
  targetKwp: (old?.targetKwp ?? null) as number | null,
  mounting: (old?.mounting ?? "roof") as SolarMounting,
  date: today(),
  validityDays: old?.validityDays ?? settings.value?.validityDays ?? 3,
  downPaymentPct: old?.downPaymentPct ?? settings.value?.downPaymentPct ?? 90,
  price: (old?.total ?? null) as number | null,
});
watch(
  [dealId, deals],
  () => {
    if (!old) form.clientName = contactName(deals.value?.find((d) => d.id === dealId.value));
  },
  { immediate: true },
);

const inverterModel = ref<string | undefined>(old?.inverter.model);
const kwp = computed(() => Number(form.targetKwp) || 0);
const autoInverter = computed(() => (settings.value && kwp.value ? solarInverterFor(settings.value.inverters, kwp.value) : null));
const inverter = computed(() => settings.value?.inverters.find((i) => i.model === inverterModel.value) ?? autoInverter.value);
const inverterItems = computed(() => (settings.value?.inverters ?? []).map((i) => ({ label: `${i.model} (${i.kw} kW)`, value: i.model })));
const panels = computed(() => (settings.value ? solarPanels(kwp.value, settings.value.panelWp) : 0));

// quantities follow the rules until one is typed over
const overrides = reactive<Record<string, number | null>>({});
const boq = computed<SolarBoqRow[]>(() => {
  if (!settings.value || !inverter.value || !panels.value) return [];
  return solarBoq(settings.value, kwp.value, panels.value, inverter.value).map((r) => (r.key in overrides ? { ...r, qty: overrides[r.key]! } : r));
});
function setQty(key: string, v: string | number) {
  overrides[key] = v === "" ? null : Number(v);
}
watch(
  () => form.targetKwp,
  () => {
    for (const k of Object.keys(overrides)) delete overrides[k];
    inverterModel.value = undefined;
    // the price set for this size, when the configuration has one
    const set = settings.value ? solarPriceFor(settings.value, kwp.value) : null;
    form.price = set;
  },
);
const priceLocked = computed(() => settings.value?.allowPriceEdit === false && !hasPermission("crm_offers", "configure"));
const listPrice = computed(() => (settings.value ? solarPriceFor(settings.value, kwp.value) : null));

const data = computed<SolarOfferData | null>(() => {
  const s = settings.value;
  const inv = inverter.value;
  if (!s || !inv || !panels.value) return null;
  return {
    clientName: form.clientName.trim() || "—",
    targetKwp: kwp.value,
    mounting: form.mounting,
    date: form.date || today(),
    validityDays: Number(form.validityDays) || 0,
    downPaymentPct: Math.min(100, Math.max(0, Number(form.downPaymentPct) || 0)),
    total: Number(form.price) || 0,
    panels: panels.value,
    panelWp: s.panelWp,
    panelBrand: s.panelBrand,
    inverterBrand: s.inverterBrand,
    inverter: inv,
    warranty: s.warranty,
    boq: boq.value,
    designBasis: solarDesignBasis(s, kwp.value, panels.value),
    scope: s.scope,
    prerequisites: s.prerequisites,
    excludes: s.excludes,
  };
});
const tooManyPanels = computed(() => !!inverter.value && panels.value > inverter.value.strings * 8);
const missing = computed(() => {
  if (!dealId.value) return t("offers.pickDeal");
  if (!form.clientName.trim()) return t("offers.needClient");
  if (!kwp.value) return t("offers.needSize");
  if (!inverter.value) return t("offers.noInverter");
  if (!(Number(form.price) > 0)) return priceLocked.value ? t("offers.noPrice") : t("offers.needPrice");
  return null;
});

const saving = ref(false);
const { make } = useSolarFile();
// a full-size copy of the pages, off screen, only while the PDF is drawn
const printing = ref<{ data: SolarOfferData; refNo: string } | null>(null);
const printRoot = ref<HTMLElement | null>(null);
async function save() {
  if (missing.value || !data.value || saving.value) return;
  saving.value = true;
  const { data: row, error } = await supabase
    .from("solar_quotations")
    .insert({
      deal_id: dealId.value,
      parent_id: from.value?.id ?? null,
      seq: 0, // the database gives the number and the revision
      category: "on_grid",
      client_name: data.value.clientName,
      system_kwp: data.value.targetKwp,
      total: data.value.total,
      offer_date: data.value.date,
      data: data.value,
    })
    .select("id, seq, revision")
    .single();
  if (error || !row) {
    saving.value = false;
    toast.add({ title: t("offers.saveFailed"), description: error?.message, color: "error" });
    return;
  }
  clearNuxtData("solar-offers");
  // the offer is saved; a PDF that fails can still be made from its page
  try {
    printing.value = { data: data.value, refNo: solarRef(row.seq, row.revision) };
    await nextTick();
    const done = await make(printRoot.value!, { id: row.id, dealId: dealId.value!, refNo: printing.value.refNo, client: printing.value.data.clientName, hasFile: false });
    saveBlob(done.blob, done.name);
    if (done.filed && !done.problem) toast.add({ title: t("offers.savedFiled", { ref: printing.value.refNo }), color: "success" });
    else toast.add({ title: t("offers.fileFailed"), description: done.problem ?? undefined, color: "warning" });
  } catch (e) {
    toast.add({ title: t("offers.fileFailed"), description: (e as Error).message, color: "warning" });
  }
  saving.value = false;
  await navigateTo(`/print/solar-offer/${row.id}`);
}
</script>

<template>
  <UDashboardPanel :ui="{ body: 'kords-canvas !p-3 sm:!p-6' }">
    <template #header>
      <UDashboardNavbar :title="from ? `${t('offers.revise')} ${solarRef(from.seq, from.revision)}` : t('offers.new')">
        <template #leading>
          <UDashboardSidebarCollapse />
        </template>
        <template #right>
          <UButton to="/crm/offers" color="neutral" variant="ghost" :label="t('common.cancel')" />
          <UButton icon="i-lucide-save" :label="t('offers.save')" :loading="saving" :disabled="!!missing" @click="save" />
        </template>
      </UDashboardNavbar>
    </template>

    <template #body>
      <UAlert v-if="!settings" color="error" variant="subtle" icon="i-lucide-triangle-alert" :title="t('offers.noSettings')" />
      <div v-else class="grid items-start gap-4 xl:grid-cols-[minmax(0,26rem)_minmax(0,1fr)]">
        <div class="space-y-4">
          <section class="kords-card space-y-3 p-4">
            <UFormField :label="t('offers.category')">
              <USelect model-value="on_grid" :items="[{ label: 'On-Grid Solar PV', value: 'on_grid' }]" value-key="value" class="w-full" />
            </UFormField>
            <UFormField :label="t('offers.deal')" required>
              <USelectMenu v-model="dealId" :items="dealItems" value-key="value" :disabled="!!from" :placeholder="t('offers.pickDeal')" class="w-full" />
            </UFormField>
            <UFormField :label="t('offers.client')" required>
              <UInput v-model="form.clientName" class="w-full" />
            </UFormField>
            <div class="grid grid-cols-2 gap-3">
              <UFormField :label="t('offers.size')" required>
                <UInput v-model.number="form.targetKwp" type="number" min="1" step="0.5" class="w-full" />
              </UFormField>
              <UFormField :label="t('offers.mounting')">
                <USelect v-model="form.mounting" :items="[{ label: t('offers.roof'), value: 'roof' }, { label: t('offers.ground'), value: 'ground' }]" value-key="value" class="w-full" />
              </UFormField>
            </div>
            <UFormField v-if="kwp" :label="t('offers.inverter')" :error="!inverter ? t('offers.noInverter') : undefined">
              <USelect :model-value="inverter?.model" :items="inverterItems" value-key="value" class="w-full" @update:model-value="(v: string) => (inverterModel = v)" />
            </UFormField>
            <UAlert v-if="tooManyPanels" color="warning" variant="subtle" icon="i-lucide-triangle-alert" :title="t('offers.tooManyPanels', { n: panels })" />
          </section>

          <section class="kords-card space-y-3 p-4">
            <UFormField :label="t('offers.price')" required :help="listPrice ? t('offers.listPrice', { price: listPrice.toLocaleString('en-US') }) : kwp ? t('offers.noListPrice') : undefined">
              <UInput v-model.number="form.price" type="number" min="0" :disabled="priceLocked" class="w-full" />
            </UFormField>
            <div class="grid grid-cols-3 gap-3">
              <UFormField :label="t('offers.date')"><DateInput v-model="form.date" /></UFormField>
              <UFormField :label="t('offers.validity')"><UInput v-model.number="form.validityDays" type="number" min="1" class="w-full" /></UFormField>
              <UFormField :label="t('offers.downPayment')"><UInput v-model.number="form.downPaymentPct" type="number" min="0" max="100" class="w-full" /></UFormField>
            </div>
          </section>

          <section v-if="boq.length" class="kords-card space-y-2 p-4">
            <h3 class="text-sm font-semibold text-highlighted">{{ t("offers.quantities") }}</h3>
            <div v-for="r in boq" :key="r.key" class="flex items-center gap-2 text-sm">
              <span class="min-w-0 flex-1 truncate" dir="ltr">{{ r.component }} <span class="text-muted">· {{ r.spec }}</span></span>
              <UInput :model-value="(r.qty ?? '') as never" type="number" min="0" size="sm" class="w-24" @update:model-value="(v: string | number) => setQty(r.key, v)" />
              <span class="w-8 text-xs text-muted">{{ r.unit }}</span>
            </div>
          </section>
          <p v-if="missing" class="text-sm text-muted">{{ missing }}</p>
        </div>

        <div class="max-h-[80vh] overflow-auto rounded-[14px] bg-muted p-3">
          <div v-if="data" style="zoom: 0.62" class="mx-auto w-fit">
            <SolarOfferDocument :data="data" :ref-no="from ? solarRef(from.seq, from.revision + 1) : 'PV-—'" />
          </div>
          <p v-else class="py-16 text-center text-sm text-muted">{{ t("offers.previewHint") }}</p>
        </div>
      </div>
      <div v-if="printing" ref="printRoot" aria-hidden="true" style="position: fixed; top: 0; left: -10000px">
        <SolarOfferDocument :data="printing.data" :ref-no="printing.refNo" />
      </div>
    </template>
  </UDashboardPanel>
</template>
