<script setup lang="ts">
// A new solar water heater offer (?deal=<id>), or a new revision of a saved one (?from=<id>): sizes and quantities, with
// the list price unless another is typed, an optional discount, and payment terms, delivery and exclusions per offer.
definePageMeta({ layout: "dashboard", crmPermission: { module: "crm_offers", action: "create_water_heater" } });

const { t } = useI18n();
const route = useRoute();
const toast = useToast();
const supabase = useSupabaseClient<any>();
const { typeItems } = useOfferTypes();
useHead({ title: computed(() => t("offers.heater.new")) });

const { data: settings } = await useHeaterSettings();

const fromId = typeof route.query.from === "string" ? route.query.from : null;
const { data: from } = await useAsyncData(`heater-from-${fromId}`, async () => {
  if (!fromId) return null;
  const { data } = await supabase.from("solar_quotations").select("id, seq, revision, deal_id, data").eq("id", fromId).maybeSingle();
  return data as { id: string; seq: number; revision: number; deal_id: string; data: HeaterOfferData } | null;
});
const old = from.value && isHeaterOffer(from.value.data) ? from.value.data : null;

const dealId = ref<string | undefined>(from.value?.deal_id ?? (typeof route.query.deal === "string" ? route.query.deal : undefined));
const { deals, dealItems, clientOf, agent } = await useOfferDeals(dealId);

const today = () => {
  const d = new Date();
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
};
const lang = ref<SolarLang>(old?.lang ?? "ar");
const langItems = [{ label: "العربية", value: "ar" }, { label: "English", value: "en" }];
const usualDefaults = () => heaterDefaults(lang.value, settings.value?.downPaymentPct ?? 80, !!settings.value?.vatIncluded);
const start = usualDefaults();
const form = reactive({
  clientName: old?.clientName ?? "",
  date: today(),
  validityDays: old?.validityDays ?? settings.value?.validityDays ?? 7,
  delivery: old?.delivery ?? start.delivery,
  excludes: (old?.excludes ?? start.excludes).join("\n"),
});
const payments = ref<HeaterPayment[]>((old?.payments ?? start.payments).map((p) => ({ ...p })));
watch(
  [dealId, deals],
  () => {
    if (!old) form.clientName = clientOf(dealId.value);
  },
  { immediate: true },
);
// the usual lines follow the offer's language; anything typed stays as it is
function setLang(value: SolarLang) {
  lang.value = value;
  payments.value = payments.value.map((p) => ({ pct: p.pct, label: heaterUsual(p.label, value) }));
  form.delivery = heaterUsual(form.delivery, value);
  form.excludes = form.excludes.split("\n").map((l) => heaterUsual(l, value)).join("\n");
}
function addPayment() {
  payments.value.push({ pct: 0, label: "" });
}
function removePayment(i: number) {
  payments.value.splice(i, 1);
}

// how many of each size
const counts = reactive<Record<number, number>>(Object.fromEntries((old?.items ?? []).map((i) => [i.liters, i.qty])));
const models = computed(() => (settings.value?.models ?? []).filter((m) => m.price > 0).slice().sort((a, b) => a.liters - b.liters));
// a unit price typed for this offer; empty means the list price. A revision keeps the ones typed before.
const typed = reactive<Record<number, number>>(Object.fromEntries((old?.items ?? []).filter((i) => i.listPrice && i.price !== i.listPrice).map((i) => [i.liters, i.price])));
const priceOf = (m: HeaterModel) => typed[m.liters] || m.price;
const items = computed<HeaterItem[]>(() =>
  models.value.map((m) => ({ ...m, price: priceOf(m), listPrice: m.price, qty: Math.max(0, Math.floor(Number(counts[m.liters]) || 0)) })).filter((i) => i.qty > 0),
);
const subtotal = computed(() => items.value.reduce((s, i) => s + i.qty * i.price, 0));
// the discount is typed as a percentage or as an amount; whichever was typed last stays when the quantities change
const off = reactive({ by: "amount" as "amount" | "pct", value: old?.discount ?? 0 });
const discount = computed(() => {
  const n = off.by === "pct" ? Math.round((subtotal.value * off.value) / 100) : off.value;
  return Math.min(subtotal.value, Math.max(0, n));
});
const percent = computed(() => (off.by === "pct" ? off.value : subtotal.value ? Math.round((discount.value / subtotal.value) * 10000) / 100 : 0));
const total = computed(() => subtotal.value - discount.value);
const litres = computed(() => items.value.reduce((s, i) => s + i.qty * i.liters, 0));
function setCount(liters: number, value: number) {
  counts[liters] = Math.max(0, Math.floor(Number(value) || 0));
}
function setPrice(liters: number, value: string) {
  const n = Math.max(0, Math.round(Number(value) || 0));
  if (n) typed[liters] = n;
  else delete typed[liters];
}
function setDiscount(by: "amount" | "pct", value: string) {
  off.by = by;
  off.value = by === "pct" ? Math.min(100, Math.max(0, Number(value) || 0)) : Math.max(0, Math.round(Number(value) || 0));
}
const money = (n: number) => Math.round(n).toLocaleString("en-US");

const data = computed<HeaterOfferData | null>(() => {
  const s = settings.value;
  if (!s || !items.value.length) return null;
  return {
    kind: "water_heater",
    lang: lang.value,
    clientName: form.clientName.trim() || "—",
    date: form.date || today(),
    validityDays: Number(form.validityDays) || 0,
    items: items.value,
    discount: discount.value || undefined,
    total: total.value,
    vatIncluded: s.vatIncluded,
    payments: payments.value.filter((p) => Number(p.pct) > 0).map((p) => ({ pct: Number(p.pct), label: p.label.trim() })),
    delivery: form.delivery.trim(),
    excludes: form.excludes.split("\n").map((l) => l.trim()).filter(Boolean),
    warranty: s.warranty,
    agent: agent.value?.name ? agent.value : undefined,
  };
});
const paid = computed(() => payments.value.reduce((s, p) => s + (Number(p.pct) || 0), 0));
const missing = computed(() => {
  if (!dealId.value) return t("offers.pickDeal");
  if (!form.clientName.trim()) return t("offers.needClient");
  if (!models.value.length) return t("offers.heater.noPrices");
  if (!items.value.length) return t("offers.heater.pickHeater");
  if (!(total.value > 0)) return t("offers.needPrice");
  if (paid.value !== 100) return t("offers.heater.payTotal", { n: paid.value });
  return null;
});

const saving = ref(false);
const { make } = useSolarFile();
// a full-size copy of the pages, off screen, only while the PDF is drawn
const printing = ref<{ data: HeaterOfferData; refNo: string } | null>(null);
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
      category: "water_heater",
      client_name: data.value.clientName,
      system_kwp: litres.value, // litres for a heater offer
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
    printing.value = { data: row.data as HeaterOfferData, refNo: solarRef(row.seq, row.revision, "water_heater") };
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
function toCategory(v: string) {
  if (v === "on_grid") navigateTo({ path: "/crm/offers/new", query: dealId.value ? { deal: dealId.value } : {} });
}
const previewRef = computed(() => (from.value ? solarRef(from.value.seq, from.value.revision + 1, "water_heater") : "SWH-—"));
</script>

<template>
  <UDashboardPanel :ui="{ body: 'kords-canvas !p-3 sm:!p-6' }">
    <template #header>
      <UDashboardNavbar :title="from ? `${t('offers.revise')} ${solarRef(from.seq, from.revision, 'water_heater')}` : t('offers.heater.new')">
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
              <USelect model-value="water_heater" :items="typeItems" value-key="value" :disabled="!!from" class="w-full" @update:model-value="(v: string) => toCategory(v)" />
            </UFormField>
            <UFormField :label="t('offers.language')">
              <USelect :model-value="lang" :items="langItems" value-key="value" class="w-full" @update:model-value="(v: string) => setLang(v as SolarLang)" />
            </UFormField>
            <UFormField :label="t('offers.deal')" required>
              <USelectMenu v-model="dealId" :items="dealItems" value-key="value" :disabled="!!from" :placeholder="t('offers.pickDeal')" class="w-full" />
            </UFormField>
            <UFormField :label="t('offers.client')" required>
              <UInput v-model="form.clientName" class="w-full" />
            </UFormField>
            <UAlert v-if="agent && !agent.phone" color="warning" variant="subtle" icon="i-lucide-phone-off" :title="t('offers.agentNoPhone', { name: agent.name })" />
          </section>

          <section class="kords-card space-y-3 p-4">
            <h3 class="text-sm font-semibold text-highlighted">{{ t("offers.heater.heaters") }}</h3>
            <p v-if="!models.length" class="text-sm text-muted">{{ t("offers.heater.noPrices") }}</p>
            <div v-for="m in models" :key="m.liters" class="space-y-2 rounded-lg border border-default p-2">
              <p class="text-sm">
                <span class="font-semibold text-highlighted">{{ t("offers.heater.size", { litres: m.liters }) }}</span>
                <span class="text-muted"> · {{ t("offers.heater.listPrice") }} <bdi dir="ltr">{{ money(m.price) }}</bdi></span>
              </p>
              <div class="grid grid-cols-[6rem_1fr] gap-2">
                <UFormField :label="t('offers.heater.qty')">
                  <UInput :model-value="counts[m.liters] ?? 0" type="number" min="0" step="1" class="w-full" @update:model-value="(v: number) => setCount(m.liters, v)" />
                </UFormField>
                <UFormField :label="t('offers.heater.unitPrice')">
                  <UInput :model-value="(typed[m.liters] ?? '') as never" type="number" min="0" :placeholder="String(m.price)" class="w-full" @change="(e: Event) => setPrice(m.liters, (e.target as HTMLInputElement).value)" />
                </UFormField>
              </div>
            </div>
            <div class="grid grid-cols-2 gap-2">
              <UFormField :label="t('offers.heater.discountPct')">
                <UInput :model-value="(percent || '') as never" type="number" min="0" max="100" step="0.5" class="w-full" @change="(e: Event) => setDiscount('pct', (e.target as HTMLInputElement).value)" />
              </UFormField>
              <UFormField :label="t('offers.heater.discountAmount')">
                <UInput :model-value="(discount || '') as never" type="number" min="0" class="w-full" @change="(e: Event) => setDiscount('amount', (e.target as HTMLInputElement).value)" />
              </UFormField>
            </div>
            <p v-if="discount" class="text-sm text-muted">{{ t("offers.heater.subtotal") }}: <bdi dir="ltr">{{ money(subtotal) }} EGP</bdi></p>
            <div class="flex items-center justify-between border-t border-default pt-3">
              <span class="text-sm text-muted">{{ t("offers.heater.total") }}</span>
              <p class="text-2xl font-bold text-highlighted"><bdi dir="ltr">{{ total ? money(total) : "—" }} EGP</bdi></p>
            </div>
            <UAlert v-if="old && total && old.total !== total" color="warning" variant="subtle" :title="t('offers.heater.priceChanged', { old: money(old.total) })" />
          </section>

          <section class="kords-card space-y-3 p-4">
            <h3 class="text-sm font-semibold text-highlighted">{{ t("offers.heater.payments") }}</h3>
            <div v-for="(p, i) in payments" :key="i" class="flex items-center gap-2">
              <UInput v-model.number="p.pct" type="number" min="0" max="100" class="w-20" :aria-label="t('offers.heater.pct')" />
              <span class="text-muted">%</span>
              <UInput v-model="p.label" :placeholder="t('offers.heater.payLabel')" class="flex-1" dir="auto" />
              <UButton size="xs" color="error" variant="ghost" icon="i-lucide-trash-2" :aria-label="t('common.delete')" @click="removePayment(i)" />
            </div>
            <UButton size="sm" color="neutral" variant="outline" icon="i-lucide-plus" :label="t('offers.heater.addPayment')" @click="addPayment" />
            <p v-if="paid !== 100" class="text-sm text-warning">{{ t("offers.heater.payTotal", { n: paid }) }}</p>
          </section>

          <section class="kords-card space-y-3 p-4">
            <div class="grid grid-cols-2 gap-3">
              <UFormField :label="t('offers.date')"><DateInput v-model="form.date" /></UFormField>
              <UFormField :label="t('offers.validity')"><UInput v-model.number="form.validityDays" type="number" min="1" class="w-full" /></UFormField>
            </div>
            <UFormField :label="t('offers.heater.delivery')"><UInput v-model="form.delivery" class="w-full" dir="auto" /></UFormField>
            <UFormField :label="t('offers.excludes')" :help="t('offers.onePerLine')"><UTextarea v-model="form.excludes" :rows="5" dir="auto" class="w-full" /></UFormField>
          </section>
          <p v-if="missing" class="text-sm text-muted">{{ missing }}</p>
        </div>

        <div class="max-h-[80vh] overflow-auto rounded-[14px] bg-muted p-3">
          <div v-if="data" style="zoom: 0.62" class="mx-auto w-fit">
            <HeaterOfferDocument :data="data" :ref-no="previewRef" />
          </div>
          <p v-else class="py-16 text-center text-sm text-muted">{{ t("offers.heater.pickHeater") }}</p>
        </div>
      </div>
      <div v-if="printing" ref="printRoot" aria-hidden="true" style="position: fixed; top: 0; left: -10000px">
        <HeaterOfferDocument :data="printing.data" :ref-no="printing.refNo" />
      </div>
    </template>
  </UDashboardPanel>
</template>
