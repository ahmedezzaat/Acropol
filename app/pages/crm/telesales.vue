<script setup lang="ts">
definePageMeta({ layout: "dashboard", crmPermission: { module: "crm_telesales", action: "view" } });
useHead({ htmlAttrs: { class: "carbon" } });

const supabase = useSupabaseClient();
// the three functions of migration 0204 are not in the generated types yet
const rpc = supabase.rpc.bind(supabase) as unknown as (
  fn: string,
  args?: Record<string, unknown>,
) => PromiseLike<{ data: unknown; error: { message: string } | null }>;
const toast = useToast();
const me = useSupabaseUser();
const { t } = useI18n();
const { hasPermission } = usePermissions();
const canHandoff = computed(() => hasPermission("crm_telesales", "handoff"));

interface Lead {
  id: string;
  name: string;
  phone: string | null;
  phone2: string | null;
  status: string;
  category_id: string | null;
}
interface Call {
  lead_id: string;
  outcome: string;
  called_at: string;
}
const OUTCOMES = ["no_answer", "not_interested", "interested", "wrong_data"] as const;
const outcomeColor: Record<string, "neutral" | "success" | "warning" | "error"> = {
  no_answer: "neutral",
  not_interested: "warning",
  interested: "success",
  wrong_data: "error",
};

const search = ref("");
const startOfToday = () => {
  const d = new Date();
  d.setHours(0, 0, 0, 0);
  return d;
};
const weekAgo = () => new Date(Date.now() - 7 * 24 * 3600 * 1000);

const { data, refresh } = await useAsyncData("telesales-data", async () => {
  const uid = me.value?.id ?? me.value?.sub;
  const [leads, calls, handoffs, cats, agents] = await Promise.all([
    supabase
      .from("leads")
      .select("id, name, phone, phone2, status, category_id")
      .eq("assigned_to", uid as string)
      .in("status", ["new", "contacted"])
      .order("created_at", { ascending: false })
      .limit(500),
    supabase
      .from("lead_calls")
      .select("lead_id, outcome, called_at")
      .eq("user_id", uid as string)
      .gte("called_at", new Date(Date.now() - 30 * 24 * 3600 * 1000).toISOString())
      .order("called_at", { ascending: false }),
    supabase.from("lead_handoffs").select("id").eq("from_user", uid as string).gte("handed_at", weekAgo().toISOString()),
    supabase.from("product_categories").select("id, name").order("name"),
    rpc("telesales_agents"),
  ]);
  return {
    leads: (leads.data ?? []) as Lead[],
    calls: (calls.data ?? []) as Call[],
    handoffsWeek: handoffs.data?.length ?? 0,
    categories: (cats.data ?? []) as { id: string; name: string }[],
    agents: (agents.data ?? []) as unknown as { id: string; full_name: string }[],
  };
});

const lastCall = computed(() => {
  const m = new Map<string, Call>();
  for (const c of data.value?.calls ?? []) if (!m.has(c.lead_id)) m.set(c.lead_id, c);
  return m;
});
const callsToday = computed(() => (data.value?.calls ?? []).filter((c) => new Date(c.called_at) >= startOfToday()).length);
const interestedToday = computed(
  () => (data.value?.calls ?? []).filter((c) => c.outcome === "interested" && new Date(c.called_at) >= startOfToday()).length,
);

const rows = computed(() => {
  const q = search.value.trim().toLowerCase();
  return (data.value?.leads ?? []).filter(
    (l) => !q || l.name.toLowerCase().includes(q) || (l.phone ?? "").includes(q) || (l.phone2 ?? "").includes(q),
  );
});

function when(iso: string) {
  return new Date(iso).toLocaleString("ar-EG", { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });
}

// --- log a call ---
const callOpen = ref(false);
const target = ref<Lead | null>(null);
const outcome = ref<(typeof OUTCOMES)[number] | undefined>();
const productId = ref<string | undefined>();
const note = ref("");
const saving = ref(false);

function openCall(l: Lead) {
  target.value = l;
  outcome.value = undefined;
  productId.value = l.category_id ?? undefined;
  note.value = "";
  callOpen.value = true;
}
async function saveCall() {
  if (!target.value || !outcome.value) return;
  saving.value = true;
  const { error } = await rpc("crm_log_call", {
    p_lead_id: target.value.id,
    p_outcome: outcome.value,
    p_category_id: productId.value ?? null,
    p_note: note.value,
  });
  saving.value = false;
  if (error) {
    toast.add({ title: t("crm.telesales.callFailed"), description: error.message, color: "error" });
    return;
  }
  toast.add({ title: t("crm.telesales.callLogged"), color: "success" });
  callOpen.value = false;
  const wasInterested = outcome.value === "interested";
  const lead = target.value;
  await refresh();
  // an interested lead goes straight to the hand-over step
  if (wasInterested && canHandoff.value) openHandoff(lead, productId.value);
}

// --- a new lead ---
const newOpen = ref(false);
const newName = ref("");
const newPhone = ref("");
const newProduct = ref<string | undefined>();
const canCreateLead = computed(() => hasPermission("crm_leads", "create"));
function openNew() {
  newName.value = "";
  newPhone.value = "";
  newProduct.value = undefined;
  newOpen.value = true;
}
async function saveNew() {
  const phone = newPhone.value.trim();
  if (!newName.value.trim() || !phone) return;
  saving.value = true;
  // the same number twice is the same person (only the leads this user can see are checked)
  const digits = phone.replace(/\D/g, "").slice(-10);
  const { data: same } = await supabase.from("leads").select("id").or(`phone.ilike.%${digits},phone2.ilike.%${digits}`).limit(1);
  if (same?.length) {
    saving.value = false;
    toast.add({ title: t("crm.telesales.duplicate"), color: "warning" });
    return;
  }
  const { error } = await supabase
    .from("leads")
    .insert({ name: newName.value.trim(), phone, category_id: newProduct.value ?? null });
  saving.value = false;
  if (error) {
    toast.add({ title: t("crm.telesales.newFailed"), description: error.message, color: "error" });
    return;
  }
  toast.add({ title: t("crm.telesales.newDone"), color: "success" });
  newOpen.value = false;
  refresh();
}

// --- hand over to sales ---
const handOpen = ref(false);
const repId = ref<string | undefined>();
const productIds = ref<string[]>([]);
const handNote = ref("");
function openHandoff(l: Lead, product?: string) {
  target.value = l;
  repId.value = undefined;
  productIds.value = product ? [product] : l.category_id ? [l.category_id] : [];
  handNote.value = "";
  handOpen.value = true;
}
async function saveHandoff() {
  if (!target.value || !repId.value || !productIds.value.length) return;
  saving.value = true;
  const { error } = await rpc("crm_handoff_lead", {
    p_lead_id: target.value.id,
    p_to: repId.value,
    p_pipeline_id: null,
    p_category_ids: productIds.value,
    p_note: handNote.value,
  });
  saving.value = false;
  if (error) {
    toast.add({ title: t("crm.telesales.handFailed"), description: error.message, color: "error" });
    return;
  }
  toast.add({ title: t("crm.telesales.handed"), color: "success" });
  handOpen.value = false;
  refresh();
}

const outcomeItems = computed(() => OUTCOMES.map((o) => ({ value: o, label: t(`crm.telesales.outcomes.${o}`) })));
const productItems = computed(() => (data.value?.categories ?? []).map((c) => ({ value: c.id, label: c.name })));
const agentItems = computed(() => (data.value?.agents ?? []).map((a) => ({ value: a.id, label: a.full_name })));
</script>

<template>
  <UDashboardPanel>
    <template #header>
      <UDashboardNavbar :title="t('crm.telesales.title')">
        <template #leading><UDashboardSidebarCollapse /></template>
      </UDashboardNavbar>
    </template>
    <template #body>
      <div class="space-y-4">
        <div class="grid grid-cols-3 gap-3">
          <UCard>
            <div class="text-sm text-muted">{{ t("crm.telesales.callsToday") }}</div>
            <div class="text-3xl font-bold">{{ callsToday }}</div>
          </UCard>
          <UCard>
            <div class="text-sm text-muted">{{ t("crm.telesales.interestedToday") }}</div>
            <div class="text-3xl font-bold">{{ interestedToday }}</div>
          </UCard>
          <UCard>
            <div class="text-sm text-muted">{{ t("crm.telesales.handoffsWeek") }}</div>
            <div class="text-3xl font-bold">{{ data?.handoffsWeek ?? 0 }}</div>
          </UCard>
        </div>

        <div class="flex flex-wrap items-center gap-2">
          <UInput v-model="search" icon="i-lucide-search" :placeholder="t('crm.telesales.search')" class="w-full max-w-sm" />
          <UButton v-if="canCreateLead" icon="i-lucide-user-plus" :label="t('crm.telesales.newLead')" @click="openNew" />
        </div>

        <p v-if="!rows.length" class="py-10 text-center text-muted">{{ t("crm.telesales.noLeads") }}</p>
        <div v-else class="divide-y divide-default rounded-lg border border-default">
          <div v-for="l in rows" :key="l.id" class="flex flex-wrap items-center gap-3 p-3">
            <div class="min-w-0 flex-1">
              <div class="truncate font-medium">{{ l.name }}</div>
              <div class="flex flex-wrap gap-x-3 text-sm text-muted" dir="ltr">
                <a v-if="l.phone" :href="`tel:${l.phone}`" class="hover:underline">{{ l.phone }}</a>
                <a v-if="l.phone2" :href="`tel:${l.phone2}`" class="hover:underline">{{ l.phone2 }}</a>
              </div>
            </div>
            <div class="text-sm text-muted">
              <template v-if="lastCall.get(l.id)">
                {{ t("crm.telesales.lastCall") }}:
                <UBadge :color="outcomeColor[lastCall.get(l.id)!.outcome]" variant="subtle" size="sm">
                  {{ t(`crm.telesales.outcomes.${lastCall.get(l.id)!.outcome}`) }}
                </UBadge>
                {{ when(lastCall.get(l.id)!.called_at) }}
              </template>
              <template v-else>{{ t("crm.telesales.never") }}</template>
            </div>
            <div class="flex gap-2">
              <UButton size="sm" icon="i-lucide-phone" :label="t('crm.telesales.logCall')" @click="openCall(l)" />
              <UButton
                v-if="canHandoff"
                size="sm"
                color="neutral"
                variant="outline"
                icon="i-lucide-send"
                :label="t('crm.telesales.handoff')"
                @click="openHandoff(l)"
              />
            </div>
          </div>
        </div>
      </div>

      <UModal v-model:open="newOpen" :title="t('crm.telesales.newLead')">
        <template #body>
          <div class="space-y-4">
            <UFormField :label="t('crm.telesales.name')" required>
              <UInput v-model="newName" class="w-full" />
            </UFormField>
            <UFormField :label="t('crm.telesales.phone')" required>
              <UInput v-model="newPhone" dir="ltr" inputmode="tel" class="w-full" />
            </UFormField>
            <UFormField :label="t('crm.telesales.product')">
              <USelect v-model="newProduct" :items="productItems" class="w-full" />
            </UFormField>
          </div>
        </template>
        <template #footer>
          <UButton :label="t('common.save')" :loading="saving" :disabled="!newName.trim() || !newPhone.trim()" @click="saveNew" />
        </template>
      </UModal>

      <UModal v-model:open="callOpen" :title="t('crm.telesales.logCall')" :description="target?.name">
        <template #body>
          <div class="space-y-4">
            <UFormField :label="t('crm.telesales.outcome')" required>
              <USelect v-model="outcome" :items="outcomeItems" class="w-full" />
            </UFormField>
            <UFormField :label="t('crm.telesales.product')">
              <USelect v-model="productId" :items="productItems" class="w-full" />
            </UFormField>
            <UFormField :label="t('crm.telesales.note')">
              <UTextarea v-model="note" class="w-full" />
            </UFormField>
          </div>
        </template>
        <template #footer>
          <UButton :label="t('common.save')" :loading="saving" :disabled="!outcome" @click="saveCall" />
        </template>
      </UModal>

      <UModal v-model:open="handOpen" :title="t('crm.telesales.handoff')" :description="target?.name">
        <template #body>
          <div class="space-y-4">
            <UFormField :label="t('crm.telesales.rep')" required>
              <USelect v-model="repId" :items="agentItems" :placeholder="t('crm.telesales.pickRep')" class="w-full" />
            </UFormField>
            <UFormField :label="t('crm.telesales.product')" required>
              <USelectMenu v-model="productIds" multiple value-key="value" :items="productItems" :placeholder="t('crm.telesales.pickProduct')" class="w-full" />
            </UFormField>
            <UFormField :label="t('crm.telesales.note')">
              <UTextarea v-model="handNote" :placeholder="t('crm.telesales.handNote')" class="w-full" />
            </UFormField>
          </div>
        </template>
        <template #footer>
          <UButton :label="t('crm.telesales.handoff')" :loading="saving" :disabled="!repId || !productIds.length" @click="saveHandoff" />
        </template>
      </UModal>
    </template>
  </UDashboardPanel>
</template>
