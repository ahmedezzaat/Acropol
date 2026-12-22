<script setup lang="ts">
// Open deals that have been quiet longer than their stage allows, or whose follow-up date has passed.
// The talking happens on WhatsApp, so the salesperson records it here in a few taps.
definePageMeta({ layout: "dashboard", crmPermission: { module: "crm_deals" } });

const { t } = useI18n();
const toast = useToast();
const supabase = useSupabaseClient<any>();
const { hasPermission } = usePermissions();
useHead({ title: computed(() => t("followUp.title")) });

interface Row {
  deal_id: string; title: string; contact: string; phone: string | null; pipeline_id: string; pipeline: string; stage_id: string; stage: string;
  assigned_to: string | null; agent: string | null; last_update: string; every_days: number; stale: boolean;
  overdue_at: string | null; next_at: string | null; last_note: string | null;
}
const { data: rows, status, refresh } = await useAsyncData("deal-follow-up", () =>
  fetchAll<Row>((a, b) => supabase.rpc("deal_hygiene").order("deal_id").range(a, b) as never),
);
const { data: stages } = await useAsyncData("deal-follow-up-stages", async () => {
  const { data } = await supabase.from("pipeline_stages").select("id, pipeline_id, name, sort_order, is_closed, reason_category, system_key").order("sort_order");
  return (data ?? []) as { id: string; pipeline_id: string; name: string; is_closed: boolean; reason_category: string | null; system_key: string | null }[];
});
// the kind of the next step: the activity types of the system (a call, a meeting...)
const { data: stepTypes } = await useAsyncData("deal-follow-up-step-types", async () => {
  const { data } = await supabase.from("activity_types").select("key, name, icon").order("sort_order");
  return (data ?? []) as { key: string; name: string; icon: string | null }[];
});
const stepItems = computed(() => (stepTypes.value ?? []).map((x) => ({ label: x.name.trim(), value: x.key, icon: x.icon ?? undefined })));
const { data: reasons } = await useAsyncData("deal-follow-up-reasons", async () => {
  const { data } = await supabase.from("pipeline_stage_reasons").select("id, pipeline_id, category, name").order("sort_order");
  return (data ?? []) as { id: string; pipeline_id: string; category: string; name: string }[];
});

const seesAll = computed(() => hasPermission("crm_deals", "view_all"));
const agent = ref("all");
const filter = ref<"due" | "overdue" | "stale">("due");
const search = ref("");

const waiting = computed(() => (rows.value ?? []).filter((r) => r.stale || r.overdue_at));
const agents = computed(() => {
  const map = new Map<string, { id: string; name: string; due: number; overdue: number; open: number }>();
  for (const r of rows.value ?? []) {
    const id = r.assigned_to ?? "none";
    const a = map.get(id) ?? { id, name: r.agent ?? t("followUp.noAgent"), due: 0, overdue: 0, open: 0 };
    a.open++;
    if (r.stale || r.overdue_at) a.due++;
    if (r.overdue_at) a.overdue++;
    map.set(id, a);
  }
  return [...map.values()].sort((x, y) => y.due - x.due);
});
const days = (at: string) => Math.max(0, Math.floor((Date.now() - new Date(at).getTime()) / 86400000));
const shown = computed(() => {
  const q = search.value.trim().toLowerCase();
  return waiting.value
    .filter((r) => agent.value === "all" || (r.assigned_to ?? "none") === agent.value)
    .filter((r) => (filter.value === "overdue" ? !!r.overdue_at : filter.value === "stale" ? r.stale : true))
    .filter((r) => !q || r.contact.toLowerCase().includes(q) || phoneMatches(r.phone, q))
    // a promised date that passed comes first, then the longest silence
    .sort((x, y) => Number(!!y.overdue_at) - Number(!!x.overdue_at) || x.last_update.localeCompare(y.last_update));
});
const limit = ref(40);
watch([agent, filter, search], () => (limit.value = 40));

// ---- the update
const STATUSES = ["interested", "waiting", "no_reply", "lost"] as const;
const current = ref<Row | null>(null);
const open = computed({ get: () => !!current.value, set: (v) => !v && (current.value = null) });
const form = reactive({ status: "" as "" | (typeof STATUSES)[number], note: "", next: "", nextType: "call", stage: "", reason: "" });
const iso = (plus: number) => {
  const d = new Date();
  d.setDate(d.getDate() + plus);
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
};
const quickDays = [1, 3, 7, 14];
function start(r: Row) {
  Object.assign(form, { status: "", note: "", next: "", nextType: "call", stage: r.stage_id, reason: "" });
  current.value = r;
}
const lost = computed(() => form.status === "lost");
const stageItems = computed(() =>
  (stages.value ?? [])
    .filter((s) => s.pipeline_id === current.value?.pipeline_id && (lost.value ? !!s.reason_category : !s.is_closed))
    .map((s) => ({ label: s.name, value: s.id })),
);
const chosenStage = computed(() => (stages.value ?? []).find((s) => s.id === form.stage));
const reasonItems = computed(() =>
  (reasons.value ?? [])
    .filter((x) => x.pipeline_id === current.value?.pipeline_id && x.category === chosenStage.value?.reason_category)
    .map((x) => ({ label: x.name, value: x.id })),
);
watch(lost, (v) => {
  form.stage = v ? "" : (current.value?.stage_id ?? "");
  form.reason = "";
});
watch(() => form.stage, () => (form.reason = ""));
const ready = computed(() => !!form.status && (lost.value ? !!form.stage && !!form.reason : !!form.next && form.next >= iso(0)));

const saving = ref(false);
async function save() {
  const r = current.value;
  if (!r || !ready.value || saving.value) return;
  saving.value = true;
  const { error } = await supabase.rpc("deal_quick_update", {
    p_deal: r.deal_id,
    p_status: form.status,
    p_note: form.note,
    p_next: lost.value ? null : new Date(`${form.next}T10:00:00`).toISOString(),
    p_stage: form.stage && form.stage !== r.stage_id ? form.stage : null,
    p_reason: lost.value ? form.reason : null,
    p_next_type: lost.value ? null : form.nextType,
  });
  saving.value = false;
  if (error) {
    toast.add({ title: t("followUp.failed"), description: error.message, color: "error" });
    return;
  }
  current.value = null;
  toast.add({ title: t("followUp.saved"), color: "success" });
  await refresh();
}
</script>

<template>
  <UDashboardPanel :ui="{ body: 'kords-canvas !p-3 sm:!p-6' }">
    <template #header>
      <UDashboardNavbar :title="t('followUp.title')">
        <template #leading>
          <UDashboardSidebarCollapse />
        </template>
        <template #right>
          <UButton color="neutral" variant="ghost" icon="i-lucide-refresh-cw" :loading="status === 'pending'" :aria-label="t('followUp.refresh')" @click="refresh()" />
        </template>
      </UDashboardNavbar>
    </template>

    <template #body>
      <div class="max-w-5xl space-y-4">
        <p class="text-sm text-muted">{{ t("followUp.hint") }}</p>

        <section v-if="seesAll && agents.length > 1" class="kords-card overflow-x-auto p-4">
          <table class="w-full text-sm">
            <thead class="text-muted">
              <tr><th class="text-start font-medium">{{ t("followUp.agent") }}</th><th class="font-medium">{{ t("followUp.open") }}</th><th class="font-medium">{{ t("followUp.due") }}</th><th class="font-medium">{{ t("followUp.overdue") }}</th></tr>
            </thead>
            <tbody>
              <tr v-for="a in agents" :key="a.id" class="cursor-pointer border-t border-default hover:bg-elevated" :class="{ 'bg-elevated': agent === a.id }" @click="agent = agent === a.id ? 'all' : a.id">
                <td class="py-1.5">{{ a.name }}</td>
                <td class="text-center">{{ a.open }}</td>
                <td class="text-center font-semibold text-highlighted">{{ a.due }}</td>
                <td class="text-center" :class="{ 'text-error font-semibold': a.overdue }">{{ a.overdue }}</td>
              </tr>
            </tbody>
          </table>
        </section>

        <div class="flex flex-wrap items-center gap-2">
          <UButton v-for="f in (['due', 'overdue', 'stale'] as const)" :key="f" size="sm" :color="filter === f ? 'primary' : 'neutral'" :variant="filter === f ? 'solid' : 'outline'" :label="t(`followUp.filters.${f}`)" @click="() => { filter = f; }" />
          <UInput v-model="search" icon="i-lucide-search" :placeholder="t('followUp.search')" class="ms-auto w-full sm:w-64" />
        </div>
        <p class="text-sm font-medium">{{ t("followUp.count", { n: shown.length }) }}</p>

        <p v-if="!shown.length" class="py-12 text-center text-sm text-muted">{{ t("followUp.empty") }}</p>
        <article v-for="r in shown.slice(0, limit)" :key="r.deal_id" class="kords-card flex flex-wrap items-start gap-3 p-4">
          <div class="min-w-0 flex-1 space-y-1">
            <div class="flex flex-wrap items-center gap-2">
              <NuxtLink :to="`/crm/deals/${r.deal_id}`" class="font-semibold text-highlighted hover:underline">{{ r.contact }}</NuxtLink>
              <UBadge v-if="r.overdue_at" color="error" variant="subtle" :label="t('followUp.overdueSince', { date: formatDMY(r.overdue_at) })" />
              <UBadge v-if="r.stale" color="warning" variant="subtle" :label="t('followUp.quiet', { n: days(r.last_update) })" />
            </div>
            <p class="text-xs text-muted">{{ r.pipeline }} · {{ r.stage }}<template v-if="seesAll"> · {{ r.agent ?? t("followUp.noAgent") }}</template></p>
            <p v-if="r.last_note" class="line-clamp-2 text-sm">{{ r.last_note }}</p>
          </div>
          <div class="flex items-center gap-2">
            <UButton v-if="toWhatsAppLink(r.phone)" :to="toWhatsAppLink(r.phone)!" target="_blank" color="success" variant="soft" icon="i-lucide-message-circle" :aria-label="t('followUp.whatsapp')" />
            <UButton v-if="hasPermission('crm_deals', 'edit')" icon="i-lucide-check" :label="t('followUp.update')" @click="start(r)" />
          </div>
        </article>
        <UButton v-if="shown.length > limit" color="neutral" variant="outline" block :label="t('followUp.more')" @click="() => { limit += 40; }" />
      </div>

      <UModal v-model:open="open" :title="current?.contact ?? ''" :description="current ? `${current.pipeline} · ${current.stage}` : ''">
        <template #body>
          <div class="space-y-4">
            <UFormField :label="t('followUp.what')" required>
              <div class="grid grid-cols-2 gap-2">
                <UButton v-for="s in STATUSES" :key="s" block :color="form.status === s ? (s === 'lost' ? 'error' : 'primary') : 'neutral'" :variant="form.status === s ? 'solid' : 'outline'" :label="t(`followUp.statuses.${s}`)" @click="() => { form.status = s; }" />
              </div>
            </UFormField>
            <UFormField :label="t('followUp.note')">
              <UTextarea v-model="form.note" :rows="2" class="w-full" />
            </UFormField>
            <UFormField v-if="!lost" :label="t('followUp.next')" required>
              <div class="mb-2 flex flex-wrap gap-2">
                <UButton v-for="d in quickDays" :key="d" size="xs" :color="form.next === iso(d) ? 'primary' : 'neutral'" :variant="form.next === iso(d) ? 'solid' : 'outline'" :label="t(`followUp.in.${d}`)" @click="() => { form.next = iso(d); }" />
              </div>
              <div class="flex gap-2">
                <USelect v-model="form.nextType" :items="stepItems" value-key="value" :aria-label="t('followUp.nextType')" class="w-40 shrink-0" />
                <DateInput v-model="form.next" class="min-w-0 flex-1" />
              </div>
            </UFormField>
            <UFormField :label="lost ? t('followUp.closeAs') : t('followUp.stage')" :required="lost">
              <USelect v-model="form.stage" :items="stageItems" value-key="value" class="w-full" />
            </UFormField>
            <UFormField v-if="lost" :label="t('followUp.reason')" required>
              <USelect v-model="form.reason" :items="reasonItems" value-key="value" class="w-full" />
            </UFormField>
          </div>
        </template>
        <template #footer>
          <div class="flex w-full justify-between gap-2">
            <UButton color="neutral" variant="ghost" :label="t('common.cancel')" @click="() => { current = null; }" />
            <UButton icon="i-lucide-save" :label="t('common.save')" :loading="saving" :disabled="!ready" @click="save" />
          </div>
        </template>
      </UModal>
    </template>
  </UDashboardPanel>
</template>
