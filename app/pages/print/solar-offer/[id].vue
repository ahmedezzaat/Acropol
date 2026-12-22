<script setup lang="ts">
// A saved offer as it prints: "Print / Save as PDF" gives the file to send. /print/solar-offer/<id>
definePageMeta({ layout: false, crmPermission: { module: "crm_offers" } });

const { t } = useI18n();
const route = useRoute();
const toast = useToast();
const supabase = useSupabaseClient<any>();
const { hasPermission, loaded, load } = usePermissions();
if (!loaded.value) await load();
const id = route.params.id as string;
const { canMake } = useOfferTypes();

const { data: offer, status, refresh } = await useAsyncData(`solar-offer-${id}`, async () => {
  const { data } = await supabase.from("solar_quotations").select("id, seq, revision, category, deal_id, data, attachment_id, financial_attachment_id, created_by, file:deal_attachments!attachment_id(storage_path, file_name), financialFile:deal_attachments!financial_attachment_id(storage_path, file_name)").eq("id", id).maybeSingle();
  return data as { id: string; seq: number; revision: number; category: string; deal_id: string; data: SolarOfferData | HeaterOfferData; attachment_id: string | null; financial_attachment_id: string | null; created_by: string; file: { storage_path: string; file_name: string } | null; financialFile: { storage_path: string; file_name: string } | null } | null;
});
// the cost of the day it was saved: the rules give it only to those who may see costs
const { data: cost } = await useAsyncData(`solar-offer-cost-${id}`, async () => {
  if (!hasPermission("crm_offers", "view_cost")) return null;
  const { data } = await supabase.from("solar_quotation_costs").select("data").eq("quotation_id", id).maybeSingle();
  return (data?.data ?? null) as SolarCost | null;
});
const heater = computed(() => (offer.value && isHeaterOffer(offer.value.data) ? offer.value.data : null));
const station = computed(() => (offer.value && !heater.value ? (offer.value.data as SolarOfferData) : null));
const money = (n: number) => Math.round(n).toLocaleString("en-US");
// the language it was saved in, or the other one just for looking and downloading
const own = computed<SolarLang>(() => offer.value?.data.lang ?? "en");
const picked = ref<SolarLang | null>(null);
const lang = computed(() => picked.value ?? own.value);
const langItems = [{ label: "English", value: "en" }, { label: "العربية", value: "ar" }];
function setLang(v: string) {
  picked.value = v as SolarLang;
}
const refNo = computed(() => (offer.value ? solarRef(offer.value.seq, offer.value.revision, offer.value.category) : ""));
// the name the saved PDF gets
useHead({ title: computed(() => (offer.value ? `${refNo.value} - ${offer.value.data.clientName}` : "")) });

function doPrint() {
  window.print();
}

const me = useSupabaseUser();
const { make, makeTender } = useSolarFile();
const busy = ref(false);
const pdfRoot = ref<HTMLElement | null>(null);
const pdfTech = ref<HTMLElement | null>(null);
const pdfFin = ref<HTMLElement | null>(null);
// a tender in two files: which one is on screen (and printed)
const twoFiles = computed(() => station.value?.tender?.mode === "two");
const tPart = ref<"technical" | "financial">("technical");
const shownPart = computed(() => (twoFiles.value ? tPart.value : "both"));
const partItems = computed(() => [{ label: t("offers.tender.technical"), value: "technical" }, { label: t("offers.tender.financial"), value: "financial" }]);
async function saveFiled(f: { storage_path: string; file_name: string }) {
  const { data } = await supabase.storage.from("deal-attachments").download(f.storage_path);
  if (data) saveBlob(data, f.file_name);
  return !!data;
}
const drawing = ref(false);
async function download() {
  const o = offer.value;
  if (!o || busy.value) return;
  busy.value = true;
  try {
    // a tender in two files: both of them, filed or drawn now
    if (twoFiles.value) {
      if (o.file && o.financialFile && lang.value === own.value) {
        if (await saveFiled(o.file)) {
          await new Promise((r) => setTimeout(r, 700));
          await saveFiled(o.financialFile);
          busy.value = false;
          return;
        }
      }
      drawing.value = true;
      await nextTick();
      const mine = o.created_by === me.value?.sub;
      const both = await makeTender({ technical: pdfTech.value!, financial: pdfFin.value! }, { id: o.id, dealId: o.deal_id, refNo: refNo.value, client: o.data.clientName, lang: lang.value, hasFile: !!o.attachment_id || !mine || lang.value !== own.value, hasFinancial: !!o.financial_attachment_id || !mine || lang.value !== own.value });
      saveBlob(both.technical.blob, both.technical.name);
      await new Promise((r) => setTimeout(r, 700));
      saveBlob(both.financial.blob, both.financial.name);
      if (both.problem) toast.add({ title: t("offers.fileFailed"), description: both.problem, color: "warning" });
      else if (mine && (!o.attachment_id || !o.financial_attachment_id) && lang.value === own.value) await refresh();
      drawing.value = false;
      busy.value = false;
      return;
    }
    // the filed copy, when there is one this person may open
    if (o.file && lang.value === own.value) {
      const { data } = await supabase.storage.from("deal-attachments").createSignedUrl(o.file.storage_path, 60, { download: o.file.file_name });
      if (data?.signedUrl) {
        window.location.assign(data.signedUrl);
        busy.value = false;
        return;
      }
    }
    drawing.value = true;
    await nextTick();
    // only the person who made it files it, and only once
    const mine = o.created_by === me.value?.sub;
    const done = await make(pdfRoot.value!, { id: o.id, dealId: o.deal_id, refNo: refNo.value, client: o.data.clientName, hasFile: !!o.attachment_id || !mine || lang.value !== own.value });
    saveBlob(done.blob, done.name);
    if (done.problem) toast.add({ title: t("offers.fileFailed"), description: done.problem, color: "warning" });
    else if (mine && !o.attachment_id && lang.value === own.value) await refresh();
  } catch (e) {
    toast.add({ title: t("offers.fileFailed"), description: (e as Error).message, color: "error" });
  }
  drawing.value = false;
  busy.value = false;
}
</script>

<template>
  <div class="offer-wrap">
    <div class="offer-toolbar">
      <USelect :model-value="lang" :items="langItems" value-key="value" class="w-32" :aria-label="t('offers.language')" @update:model-value="(v: string) => setLang(v)" />
      <USelect v-if="twoFiles" v-model="tPart" :items="partItems" value-key="value" class="w-44" :aria-label="t('offers.tender.title')" />
      <UButton icon="i-lucide-download" :label="t('offers.download')" :loading="busy" :disabled="!offer" @click="download" />
      <UButton icon="i-lucide-printer" color="neutral" variant="outline" :label="t('offers.print')" :disabled="!offer" @click="doPrint" />
      <UButton v-if="offer && canMake(offer.category)" :to="heater ? `/crm/offers/heater?from=${offer.id}` : `/crm/offers/new?from=${offer.id}`" color="neutral" variant="outline" icon="i-lucide-pencil" :label="t('offers.revise')" />
      <SaveOfferTemplate v-if="offer && station" :offer-id="offer.id" />
      <UButton v-if="offer" :to="`/crm/deals/${offer.deal_id}`" color="neutral" variant="outline" icon="i-lucide-external-link" :label="t('offers.deal')" />
      <UButton to="/crm/offers" color="neutral" variant="ghost" :label="t('offers.title')" />
      <p v-if="cost" class="offer-hint">{{ t("offers.costLine", { cost: money(cost.cost), price: money(cost.excl), margin: money(cost.margin) }) }}</p>
    </div>
    <p v-if="status === 'pending'" class="offer-empty">…</p>
    <p v-else-if="!offer" class="offer-empty">{{ t("offers.notFound") }}</p>
    <template v-else>
      <div class="offer-sheet">
        <HeaterOfferDocument v-if="heater" :data="heater" :ref-no="refNo" :lang="lang" />
        <SolarOfferDocument v-else-if="station" :data="station" :ref-no="refNo" :lang="lang" :part="shownPart" />
      </div>
      <div v-if="drawing" ref="pdfRoot" class="offer-hidden" aria-hidden="true">
        <HeaterOfferDocument v-if="heater" :data="heater" :ref-no="refNo" :lang="lang" />
        <template v-else-if="station && twoFiles">
          <div ref="pdfTech"><SolarOfferDocument :data="station" :ref-no="refNo" :lang="lang" part="technical" /></div>
          <div ref="pdfFin"><SolarOfferDocument :data="station" :ref-no="refNo" :lang="lang" part="financial" /></div>
        </template>
        <SolarOfferDocument v-else-if="station" :data="station" :ref-no="refNo" :lang="lang" />
      </div>
    </template>
  </div>
</template>

<style>
.offer-wrap { min-height: 100vh; background: #8b95a3; padding: 16px 0 40px; }
.offer-toolbar { display: flex; flex-wrap: wrap; gap: 8px; justify-content: center; align-items: center; margin-bottom: 16px; padding: 0 12px; }
.offer-toolbar > a, .offer-toolbar > button { background-color: #fff; color: #0b2e57; }
.offer-hint { width: 100%; text-align: center; color: #fff; font-size: 12px; }
.offer-sheet { width: 210mm; margin: 0 auto; }
.offer-hidden { position: fixed; top: 0; left: -10000px; }
.offer-empty { text-align: center; color: #fff; padding: 60px 0; }
@media screen and (max-width: 820px) {
  .offer-sheet { zoom: 0.45; }
}
@media print {
  @page { size: A4; margin: 0; }
  html, body { margin: 0; padding: 0; background: #fff !important; }
  .offer-wrap { background: #fff; padding: 0; min-height: 0; }
  .offer-toolbar, .offer-hidden { display: none; }
  .offer-sheet .sq .sq-page { margin: 0; break-after: page; }
  .offer-sheet .sq .sq-page:last-child { break-after: auto; }
}
</style>
