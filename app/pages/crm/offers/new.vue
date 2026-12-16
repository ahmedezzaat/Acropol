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
  assigned_to: string | null;
  lead: { name: string; company_name: string | null; lead_type: string | null } | null;
  customer: { name: string; company: string | null } | null;
}
const { data: deals } = await useAsyncData("solar-offer-deals", () =>
  fetchAll<DealRow>((a, b) =>
    supabase.from("deals").select("id, title, assigned_to, lead:leads(name, company_name, lead_type), customer:customers(name, company)").order("created_at", { ascending: false }).order("id").range(a, b) as never,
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
  basis: (old?.savings?.basis ?? "bill") as "bill" | "kwh",
  annual: (old?.savings?.annual ?? null) as number | null,
});
watch(
  [dealId, deals],
  () => {
    if (!old) form.clientName = contactName(deals.value?.find((d) => d.id === dealId.value));
  },
  { immediate: true },
);

// the deal's salesperson goes on the offer; a deal nobody holds gets whoever is making it
const me = useSupabaseUser();
const agentId = computed(() => deals.value?.find((d) => d.id === dealId.value)?.assigned_to ?? me.value?.sub ?? null);
const { data: agent } = await useAsyncData(
  "solar-offer-agent",
  async () => {
    if (!agentId.value) return null;
    const { data } = await supabase.from("profiles").select("full_name, phone, email").eq("id", agentId.value).maybeSingle();
    return data ? { name: (data.full_name ?? "").trim(), phone: (data.phone ?? "").trim(), email: (data.email ?? "").trim() } : null;
  },
  { watch: [agentId] },
);

const boss = computed(() => hasPermission("crm_offers", "configure")); // may type another price or quantity
const vatIncluded = ref(old?.vatIncluded ?? false);
// what the offer includes and leaves out: the settings' text unless changed here (a revision keeps its own)
type Terms = Pick<SolarOfferData, "scope" | "excludes" | "prerequisites">;
const lang = ref<SolarLang>(old?.lang ?? "en");
const langItems = [{ label: "English", value: "en" }, { label: "العربية", value: "ar" }];
// the usual lines follow the offer's language; anything typed stays as it is
const said = (line: string) => solarUsualLine(line, lang.value);
function termsFrom(source?: Partial<Terms>) {
  const usual = settings.value;
  return {
    scope: (source?.scope ?? usual?.scope ?? []).map((x) => ({ work: said(x.work), description: said(x.description), included: x.included })),
    excludes: (source?.excludes ?? usual?.excludes ?? []).map(said).join("\n"),
    prerequisites: (source?.prerequisites ?? usual?.prerequisites ?? []).map(said).join("\n"),
  };
}
function setLang(value: SolarLang) {
  lang.value = value;
  const t = terms.value;
  terms.value = termsFrom({ scope: t.scope, excludes: t.excludes.split("\n"), prerequisites: t.prerequisites.split("\n") });
}
const terms = ref(termsFrom(old));
// an offer that included VAT was saved without the VAT line: bring it back, it is filtered again when printed
if (old?.vatIncluded) terms.value.excludes = [terms.value.excludes, ...(settings.value?.excludes ?? []).filter(solarIsVatLine).map(said)].filter(Boolean).join("\n");
function resetTerms() {
  terms.value = termsFrom();
}
const typedLines = (text: string) => text.split("\n").map((x) => x.trim()).filter(Boolean);
const picks = reactive<Record<string, string>>({ ...(old?.picks ?? {}) });
const qty = reactive<Record<string, number>>({ ...(old?.qty ?? {}) });
const typedPrice = ref<number | null>(null);
const kwp = computed(() => Number(form.targetKwp) || 0);

// the profit margin of this offer; empty means the station size's default. A revision keeps the one typed before.
const margin = ref<number | null>(null);
// what was typed over a line's product, for this offer only (price: per unit, VAT included)
type LineField = "brand" | "model" | "spec" | "origin" | "warranty" | "watts" | "kw" | "price";
const edits = reactive<Record<string, Partial<Record<LineField, string | number>>>>({});
const editing = ref("");
if (fromId && hasPermission("crm_offers", "view_cost")) {
  const { data: kept } = await useAsyncData(`solar-margin-${fromId}`, async () => {
    const { data } = await supabase.from("solar_quotation_costs").select("data").eq("quotation_id", fromId).maybeSingle();
    return {
      margin: (data?.data?.typedMargin ? Number(data.data.margin_pct) : null) as number | null,
      edits: (data?.data?.edits ?? {}) as typeof edits,
    };
  });
  margin.value = kept.value?.margin ?? null;
  Object.assign(edits, kept.value?.edits ?? {});
}
const typedQty = () =>
  ({
    ...qty,
    ...(margin.value === null ? {} : { _margin: margin.value }),
    ...(Object.keys(edits).length ? { _edit: JSON.parse(JSON.stringify(edits)) } : {}),
  }) as Record<string, number>;

// ---- starting from a template ----
const canUseTemplates = computed(() => !fromId && boss.value && hasPermission("crm_offers", "view_cost"));
const { data: templates, refresh: reloadTemplates } = await useAsyncData("solar-templates", async () => {
  if (!canUseTemplates.value) return [];
  const { data } = await supabase.from("solar_offer_templates").select("id, name, data").order("name");
  return (data ?? []) as { id: string; name: string; data: SolarOfferTemplate }[];
});
const templateId = ref<string | undefined>();
const templateItems = computed(() => (templates.value ?? []).map((x) => ({ label: x.name, value: x.id })));
async function applyTemplate(id: string) {
  const d = templates.value?.find((x) => x.id === id)?.data;
  if (!d) return;
  templateId.value = id;
  Object.assign(form, { targetKwp: d.targetKwp, mounting: d.mounting, validityDays: d.validityDays, downPaymentPct: d.downPaymentPct });
  vatIncluded.value = d.vatIncluded;
  // a new size clears what was chosen by hand: let that happen before putting the template's choices
  await nextTick();
  for (const [into, values] of [[picks, d.picks], [qty, d.qty], [edits, d.edits]] as [Record<string, unknown>, object][]) {
    for (const k of Object.keys(into)) delete into[k];
    Object.assign(into, JSON.parse(JSON.stringify(values ?? {})));
  }
  margin.value = d.margin;
  lang.value = d.lang ?? "en";
  terms.value = termsFrom(d);
  typedPrice.value = null;
  recalculate();
}
async function deleteTemplate() {
  const current = templates.value?.find((x) => x.id === templateId.value);
  if (!current || !window.confirm(t("offers.template.deleteConfirm", { name: current.name }))) return;
  const { error } = await supabase.from("solar_offer_templates").delete().eq("id", current.id);
  if (error) {
    toast.add({ title: t("offers.saveFailed"), description: error.message, color: "error" });
    return;
  }
  templateId.value = undefined;
  await reloadTemplates();
}

// the database picks the components, the quantities and the price
const computed_ = ref<SolarComputed | null>(null);
const calculating = ref(false);
const failed = ref("");
let asked = 0;
let timer: ReturnType<typeof setTimeout> | undefined;
async function calculate() {
  const mine = ++asked;
  if (!kwp.value) {
    computed_.value = null;
    calculating.value = false;
    return;
  }
  const { data, error } = await supabase.rpc("solar_compute", { p_category: "on_grid", p_kwp: kwp.value, p_picks: { ...picks }, p_qty: typedQty() });
  if (mine !== asked) return;
  calculating.value = false;
  failed.value = error?.message ?? "";
  computed_.value = (data ?? null) as SolarComputed | null;
}
function recalculate() {
  asked++;
  calculating.value = !!kwp.value;
  clearTimeout(timer);
  timer = setTimeout(calculate, 300);
}
watch(kwp, () => {
  for (const k of Object.keys(qty)) delete qty[k];
  typedPrice.value = null;
  margin.value = null;
  if (boss.value) {
    // a product picked by hand may not suit the new size
    for (const k of Object.keys(picks)) delete picks[k];
    for (const k of Object.keys(edits)) delete edits[k];
  }
  recalculate();
});
watch(vatIncluded, () => (typedPrice.value = null));
onMounted(recalculate);
onBeforeUnmount(() => clearTimeout(timer));

function setSize(q: number) {
  form.targetKwp = q;
}
function pick(key: string, id: string) {
  picks[key] = id;
  delete edits[key];
  recalculate();
}
function setQty(key: string, v: string | number) {
  if (v === "") delete qty[key];
  else qty[key] = Number(v);
  recalculate();
}
const textFields: LineField[] = ["brand", "spec", "origin", "warranty"];
const lineFields = (key: string): LineField[] => [...textFields, ...(key === "inverter" ? (["model", "kw"] as LineField[]) : []), ...(key === "panels" ? (["watts"] as LineField[]) : []), "price"];
const numeric = (f: LineField) => f === "watts" || f === "kw" || f === "price";
function setEdit(key: string, field: LineField, value: string) {
  const line = { ...edits[key] };
  if (value.trim() === "") delete line[field];
  else line[field] = numeric(field) ? Math.max(0, Number(value)) : value.trim();
  if (Object.keys(line).length) edits[key] = line;
  else delete edits[key];
  typedPrice.value = null;
  recalculate();
}
function resetLine(key: string) {
  delete edits[key];
  typedPrice.value = null;
  recalculate();
}
function toggleEdit(key: string) {
  editing.value = editing.value === key ? "" : key;
}
function setMargin(v: string | number) {
  margin.value = v === "" ? null : Math.max(0, Number(v));
  typedPrice.value = null;
  recalculate();
}
function setPrice(v: string | number) {
  typedPrice.value = v === "" ? null : Number(v);
}

const autoPrice = computed(() => (computed_.value ? (vatIncluded.value ? computed_.value.incl : computed_.value.excl) : 0));
const price = computed(() => (boss.value && typedPrice.value !== null ? typedPrice.value : autoPrice.value));
const incomplete = computed(() => computed_.value?.missing ?? []);
const money = (n: number) => Math.round(n).toLocaleString("en-US");

// the client's bill or consumption gives the savings page; without it the offer has none
const savingsSettings = computed(() => solarSavingsSettings(settings.value?.savings));
const savings = computed<SolarSavings | undefined>(() => {
  const { pricePerKwh: price, ...rules } = savingsSettings.value;
  const annual = Number(form.annual) || 0;
  if (!(annual > 0) || !(price > 0)) return undefined;
  return { ...rules, basis: form.basis, annual, price, monthlyKwh: Math.round((form.basis === "kwh" ? annual : annual / price) / 12) };
});

const data = computed<SolarOfferData | null>(() => {
  const s = settings.value;
  const c = computed_.value;
  if (!s || !c?.inverter || !c.panels) return null;
  const actual = solarActualKwp(c.panels, c.panelWp);
  return {
    clientName: form.clientName.trim() || "—",
    targetKwp: kwp.value,
    mounting: form.mounting,
    date: form.date || today(),
    validityDays: Number(form.validityDays) || 0,
    downPaymentPct: Math.min(100, Math.max(0, Number(form.downPaymentPct) || 0)),
    total: price.value,
    vatIncluded: vatIncluded.value,
    vatPct: c.vatPct,
    picks: c.picks,
    qty: typedQty(),
    panels: c.panels,
    panelWp: c.panelWp,
    panelBrand: c.panelBrand,
    inverterBrand: c.inverterBrand,
    inverter: c.inverter,
    warranty: s.warranty,
    boq: c.boq,
    savings: savings.value,
    agent: agent.value?.name ? agent.value : undefined,
    designBasis: solarDesignBasis(s.lines ?? [], c.boq, kwp.value, actual),
    scope: terms.value.scope.filter((x) => x.work.trim()),
    prerequisites: typedLines(terms.value.prerequisites),
    excludes: typedLines(terms.value.excludes).filter((x) => !(vatIncluded.value && solarIsVatLine(x))),
    lang: lang.value,
  };
});
const savingsResult = computed(() => (data.value?.savings ? solarSavingsYears(data.value.savings, solarActualKwp(data.value.panels, data.value.panelWp), data.value.total) : null));
const overProduces = computed(() => !!savingsResult.value && savingsResult.value.years[0]!.kwh > (data.value!.savings!.monthlyKwh * 12) * 1.05);
const tooManyPanels = computed(() => !!data.value && data.value.panels > data.value.inverter.strings * 8);
const missing = computed(() => {
  if (!dealId.value) return t("offers.pickDeal");
  if (!form.clientName.trim()) return t("offers.needClient");
  if (!kwp.value) return t("offers.needSize");
  if (calculating.value) return t("offers.calculating");
  if (failed.value) return failed.value;
  if (!data.value) return t("offers.noSystem");
  if (incomplete.value.length && !boss.value) return t("offers.askTechnical");
  if (incomplete.value.length && typedPrice.value === null) return t("offers.needPrice");
  if (!(price.value > 0)) return t("offers.needPrice");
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
    .select("id, seq, revision, data")
    .single();
  if (error || !row) {
    saving.value = false;
    toast.add({ title: t("offers.saveFailed"), description: error?.message, color: "error" });
    return;
  }
  clearNuxtData("solar-offers");
  // the offer is saved; a PDF that fails can still be made from its page
  try {
    // the database's own copy of the quantities and specifications
    printing.value = { data: row.data as SolarOfferData, refNo: solarRef(row.seq, row.revision) };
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
            <UFormField v-if="canUseTemplates && templateItems.length" :label="t('offers.template.startFrom')">
              <div class="flex gap-2">
                <USelectMenu :model-value="templateId" :items="templateItems" value-key="value" :placeholder="t('offers.template.choose')" class="w-full" @update:model-value="(v: string) => applyTemplate(v)" />
                <UButton v-if="templateId" color="error" variant="ghost" icon="i-lucide-trash-2" :aria-label="t('offers.template.delete')" @click="deleteTemplate" />
              </div>
            </UFormField>
            <UFormField :label="t('offers.language')">
              <USelect :model-value="lang" :items="langItems" value-key="value" class="w-full" @update:model-value="(v: string) => setLang(v as SolarLang)" />
            </UFormField>
            <UFormField :label="t('offers.category')">
              <USelect model-value="on_grid" :items="[{ label: 'On-Grid Solar PV', value: 'on_grid' }]" value-key="value" class="w-full" />
            </UFormField>
            <UFormField :label="t('offers.deal')" required>
              <USelectMenu v-model="dealId" :items="dealItems" value-key="value" :disabled="!!from" :placeholder="t('offers.pickDeal')" class="w-full" />
            </UFormField>
            <UFormField :label="t('offers.client')" required>
              <UInput v-model="form.clientName" class="w-full" />
            </UFormField>
            <div v-if="settings.quickSizes?.length" class="flex flex-wrap gap-2">
              <UButton v-for="q in settings.quickSizes" :key="q" size="sm" :color="kwp === q ? 'primary' : 'neutral'" :variant="kwp === q ? 'solid' : 'outline'" @click="setSize(q)"><bdi dir="ltr">{{ q }} kWp</bdi></UButton>
            </div>
            <div class="grid grid-cols-2 gap-3">
              <UFormField :label="t('offers.size')" required>
                <UInput v-model.number="form.targetKwp" type="number" min="1" step="0.5" class="w-full" />
              </UFormField>
              <UFormField :label="t('offers.mounting')">
                <USelect v-model="form.mounting" :items="[{ label: t('offers.roof'), value: 'roof' }, { label: t('offers.ground'), value: 'ground' }]" value-key="value" class="w-full" />
              </UFormField>
            </div>
            <UAlert v-if="agent && !agent.phone" color="warning" variant="subtle" icon="i-lucide-phone-off" :title="t('offers.agentNoPhone', { name: agent.name })" />
            <UAlert v-if="tooManyPanels" color="warning" variant="subtle" icon="i-lucide-triangle-alert" :title="t('offers.tooManyPanels', { n: data?.panels })" />
            <UAlert v-if="incomplete.length" color="warning" variant="subtle" icon="i-lucide-triangle-alert" :title="t('offers.missingItems', { items: incomplete.join('، ') })" />
          </section>

          <section class="kords-card space-y-3 p-4">
            <UFormField :label="t('offers.priceMode')">
              <USelect v-model="vatIncluded" :items="[{ label: t('offers.exclVat'), value: false }, { label: t('offers.inclVat', { pct: computed_?.vatPct ?? settings.vatPct }), value: true }]" value-key="value" class="w-full" />
            </UFormField>
            <UFormField v-if="boss && computed_?.cost" :label="t('offers.margin')" :help="t('offers.marginHelp', { pct: computed_.cost.stationMargin })">
              <UInput :model-value="(margin ?? computed_.cost.stationMargin) as never" type="number" min="0" step="0.5" class="w-full" @change="(e: Event) => setMargin((e.target as HTMLInputElement).value)" />
            </UFormField>
            <UFormField :label="t('offers.price')" :help="boss && typedPrice !== null ? t('offers.priceTyped', { price: money(autoPrice) }) : t('offers.priceAuto')">
              <UInput v-if="boss" :model-value="(typedPrice ?? (autoPrice || '')) as never" type="number" min="0" class="w-full" @update:model-value="setPrice" />
              <p v-else class="text-2xl font-bold text-highlighted"><bdi dir="ltr">{{ autoPrice ? money(autoPrice) : "—" }} EGP</bdi></p>
            </UFormField>
            <div class="grid grid-cols-3 gap-3">
              <UFormField :label="t('offers.date')"><DateInput v-model="form.date" /></UFormField>
              <UFormField :label="t('offers.validity')"><UInput v-model.number="form.validityDays" type="number" min="1" class="w-full" /></UFormField>
              <UFormField :label="t('offers.downPayment')"><UInput v-model.number="form.downPaymentPct" type="number" min="0" max="100" class="w-full" /></UFormField>
            </div>
          </section>

          <section class="kords-card space-y-3 p-4">
            <h3 class="text-sm font-semibold text-highlighted">{{ t("offers.save25.title") }}</h3>
            <p class="text-xs text-muted">{{ t("offers.save25.hint") }}</p>
            <UFormField :label="t('offers.save25.basis')">
              <USelect v-model="form.basis" :items="[{ label: t('offers.save25.bill'), value: 'bill' }, { label: t('offers.save25.kwh'), value: 'kwh' }]" value-key="value" class="w-full" />
            </UFormField>
            <UFormField :label="form.basis === 'bill' ? t('offers.save25.annualBill') : t('offers.save25.annualKwh')">
              <UInput v-model.number="form.annual" type="number" min="0" class="w-full" />
            </UFormField>
            <template v-if="savings && data">
              <p class="text-sm">{{ t("offers.save25.tier", { kwh: money(savings.monthlyKwh), price: savings.price }) }}</p>
              <p class="text-sm font-semibold text-highlighted">{{ savingsResult?.payback != null ? t("offers.save25.payback", { years: savingsResult.payback.toFixed(1) }) : t("offers.save25.noPayback") }}</p>
              <UAlert v-if="overProduces" color="warning" variant="subtle" :title="t('offers.save25.over')" />
            </template>
          </section>

          <section v-if="computed_?.lines.length" class="kords-card space-y-3 p-4">
            <h3 class="text-sm font-semibold text-highlighted">{{ t("offers.components") }}</h3>
            <div v-for="l in computed_.lines" :key="l.key" class="space-y-1" dir="ltr">
              <div class="flex items-center gap-2 text-sm">
                <span class="min-w-0 flex-1 truncate text-start">{{ l.component }} <span class="text-muted">· {{ l.spec || "—" }}</span></span>
                <UInput v-if="boss" :model-value="(qty[l.key] ?? l.qty) as never" type="number" min="0" size="sm" class="w-24" @change="(e: Event) => setQty(l.key, (e.target as HTMLInputElement).value)" />
                <span v-else class="w-16 text-end font-medium">{{ l.qty }}</span>
                <span class="w-10 text-xs text-muted">{{ l.unit }}</span>
                <UButton v-if="boss && l.componentId" size="xs" :color="edits[l.key] ? 'warning' : 'neutral'" variant="ghost" icon="i-lucide-pencil" :aria-label="t('offers.editLine')" @click="toggleEdit(l.key)" />
              </div>
              <USelect v-if="l.options.length > 1 || (l.options.length && !l.componentId)" :model-value="l.componentId ?? undefined" :items="l.options.map((o) => ({ label: o.fits === false ? `${o.label} (${t('offers.otherSize')})` : o.label, value: o.id }))" value-key="value" :placeholder="t('offers.pickProduct')" size="sm" class="w-full" @update:model-value="(v: string) => pick(l.key, v)" />
              <div v-if="editing === l.key && l.componentId" class="grid grid-cols-2 gap-2 rounded-lg border border-default p-2" dir="rtl">
                <UFormField v-for="f in lineFields(l.key)" :key="f" :label="t(`offers.lineField.${f}`)">
                  <UInput :model-value="(edits[l.key]?.[f] ?? (f === 'price' ? '' : (l[f as keyof typeof l] ?? ''))) as never" :type="numeric(f) ? 'number' : 'text'" :placeholder="f === 'price' ? t('offers.catalogPrice') : ''" size="sm" class="w-full" :dir="numeric(f) ? 'ltr' : 'auto'" @change="(e: Event) => setEdit(l.key, f, (e.target as HTMLInputElement).value)" />
                </UFormField>
                <div class="col-span-2">
                  <UButton v-if="edits[l.key]" size="xs" color="neutral" variant="outline" icon="i-lucide-rotate-ccw" :label="t('offers.resetLine')" @click="resetLine(l.key)" />
                </div>
              </div>
            </div>
          </section>

          <OfferTerms v-model="terms" @reset="resetTerms" />

          <details v-if="computed_?.cost" class="kords-card p-4 text-sm">
            <summary class="cursor-pointer font-semibold text-highlighted">{{ t("offers.costTitle") }}</summary>
            <p class="mt-2">{{ t("offers.costLine", { cost: money(computed_.cost.cost), price: money(computed_.cost.excl), margin: money(computed_.cost.margin) }) }}</p>
            <p v-if="computed_.cost.stationMargin != null" class="text-muted">{{ t("offers.stationMargin", { pct: computed_.cost.margin_pct ?? computed_.cost.stationMargin }) }}</p>
            <table class="mt-2 w-full text-xs" dir="ltr">
              <thead class="text-muted"><tr><th class="text-start">Item</th><th>{{ t("offers.supplier") }}</th><th>{{ t("offers.cost") }}</th><th>{{ t("offers.sell") }}</th></tr></thead>
              <tbody>
                <tr v-for="l in computed_.cost.lines" :key="l.key" class="border-t border-default">
                  <td class="py-1">{{ l.component }} × {{ l.qty }}</td><td class="text-center">{{ l.supplier }}</td><td class="text-end">{{ money(l.cost) }}</td><td class="text-end">{{ money(l.sell) }} <span class="text-muted">({{ l.markup }}%)</span></td>
                </tr>
              </tbody>
            </table>
          </details>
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
