<script setup lang="ts">
// Keeps a saved offer as a template. Saving under an existing name replaces that template.
const props = defineProps<{ offerId: string; size?: "xs" | "md"; iconOnly?: boolean }>();

const { t } = useI18n();
const toast = useToast();
const supabase = useSupabaseClient<any>();
const { hasPermission } = usePermissions();
const allowed = computed(() => hasPermission("crm_offers", "view_cost") && hasPermission("crm_offers", "configure"));

const open = ref(false);
const name = ref("");
const busy = ref(false);
function show() {
  name.value = "";
  open.value = true;
}
function close() {
  open.value = false;
}
function failed(message: string): void {
  busy.value = false;
  toast.add({ title: t("offers.saveFailed"), description: message, color: "error" });
}
async function save() {
  if (!name.value.trim() || busy.value) return;
  busy.value = true;
  const [offer, cost] = await Promise.all([
    supabase.from("solar_quotations").select("data").eq("id", props.offerId).single(),
    supabase.from("solar_quotation_costs").select("data").eq("quotation_id", props.offerId).maybeSingle(),
  ]);
  if (offer.error || cost.error) return failed((offer.error ?? cost.error)!.message);
  const d = offer.data.data as SolarOfferData;
  const c = cost.data?.data;
  const data: SolarOfferTemplate = {
    targetKwp: d.targetKwp,
    mounting: d.mounting,
    validityDays: d.validityDays,
    downPaymentPct: d.downPaymentPct,
    vatIncluded: !!d.vatIncluded,
    picks: d.picks ?? {},
    qty: d.qty ?? {},
    margin: c?.typedMargin ? Number(c.margin_pct) : null,
    edits: c?.edits ?? {},
    lang: d.lang ?? "en",
    scope: d.scope,
    excludes: d.excludes,
    prerequisites: d.prerequisites,
  };
  const { error } = await supabase.from("solar_offer_templates").upsert({ name: name.value.trim(), data, updated_at: new Date().toISOString() }, { onConflict: "name" });
  if (error) return failed(error.message);
  busy.value = false;
  open.value = false;
  clearNuxtData("solar-templates");
  toast.add({ title: t("offers.template.saved"), color: "success" });
}
</script>

<template>
  <template v-if="allowed">
    <UButton :size="size" color="neutral" variant="outline" icon="i-lucide-bookmark-plus" :label="iconOnly ? undefined : t('offers.template.save')" :aria-label="t('offers.template.save')" :title="t('offers.template.save')" @click="show" />
    <UModal v-model:open="open" :title="t('offers.template.save')">
      <template #body>
        <UFormField :label="t('offers.template.name')" :help="t('offers.template.replaceHint')" required>
          <UInput v-model="name" class="w-full" autofocus @keyup.enter="save" />
        </UFormField>
      </template>
      <template #footer>
        <div class="flex w-full justify-end gap-2">
          <UButton color="neutral" variant="ghost" :label="t('common.cancel')" @click="close" />
          <UButton icon="i-lucide-save" :label="t('common.save')" :loading="busy" :disabled="!name.trim()" @click="save" />
        </div>
      </template>
    </UModal>
  </template>
</template>
