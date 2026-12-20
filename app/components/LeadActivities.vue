<script setup lang="ts">
// Activities of a lead: log a call (with its outcome) or a note, schedule the next call, finish a
// scheduled one, and hand an interested lead over to the sales team (it becomes a deal of the rep).
const props = defineProps<{ leadId: string; leadName: string; canEdit: boolean }>();

const supabase = useSupabaseClient();
const toast = useToast();
const { t } = useI18n();
const { hasPermission } = usePermissions();
const canHandoff = computed(() => hasPermission("crm_telesales", "handoff"));

interface Activity {
  id: string;
  type: string;
  content: string | null;
  scheduled_at: string | null;
  completed_at: string | null;
  metadata: Record<string, unknown> | null;
  created_by: string | null;
  created_at: string;
}
const OUTCOMES = ["no_answer", "not_interested", "interested", "wrong_data"] as const;
type Outcome = (typeof OUTCOMES)[number];
const outcomeColor: Record<string, "neutral" | "success" | "warning" | "error"> = {
  no_answer: "neutral",
  not_interested: "warning",
  interested: "success",
  wrong_data: "error",
};

// the three functions of migration 0205/0204 are not in the generated types
const rpc = supabase.rpc.bind(supabase) as unknown as (
  fn: string,
  args?: Record<string, unknown>,
) => PromiseLike<{ data: unknown; error: { message: string } | null }>;

// inserts into the new table (not in the generated types yet)
const addRow = (row: Record<string, unknown>) =>
  (supabase.from("lead_activities") as unknown as { insert: (v: Record<string, unknown>) => PromiseLike<{ error: { message: string } | null }> }).insert(row);

const { data, refresh } = await useAsyncData(`lead-activities-${props.leadId}`, async () => {
  const [acts, types, people, cats, agents] = await Promise.all([
    supabase.from("lead_activities").select("*").eq("lead_id", props.leadId).order("created_at", { ascending: false }),
    supabase.from("activity_types").select("key, name, icon").order("sort_order"),
    supabase.from("profiles").select("id, full_name, email"),
    supabase.from("product_categories").select("id, name").order("name"),
    canHandoff.value ? rpc("telesales_agents") : Promise.resolve({ data: [] }),
  ]);
  return {
    activities: (acts.data ?? []) as unknown as Activity[],
    types: (types.data ?? []) as { key: string; name: string; icon: string }[],
    people: (people.data ?? []) as { id: string; full_name: string | null; email: string }[],
    categories: (cats.data ?? []) as { id: string; name: string }[],
    agents: (agents.data ?? []) as unknown as { id: string; full_name: string }[],
  };
});

const typeItems = computed(() => (data.value?.types ?? []).map((x) => ({ value: x.key, label: x.name })));
const typeName = (k: string) => (k === "note" ? t("crm.telesales.note") : (data.value?.types.find((x) => x.key === k)?.name ?? k));
const typeIcon = (k: string) => (k === "note" ? "i-lucide-sticky-note" : (data.value?.types.find((x) => x.key === k)?.icon ?? "i-lucide-circle"));
const who = (id: string | null) => {
  const p = data.value?.people.find((x) => x.id === id);
  return p ? p.full_name || p.email : "";
};
const when = (iso: string) =>
  new Date(iso).toLocaleString("ar-EG", { day: "numeric", month: "short", year: "numeric", hour: "2-digit", minute: "2-digit" });

const open = computed(() => (data.value?.activities ?? []).find((a) => a.type !== "note" && a.scheduled_at && !a.completed_at));
const outcomeOf = (a: Activity) => (a.metadata?.outcome as string | undefined) ?? "";

// a local date-time field value ("2026-12-21T09:00") for the next morning at nine
function tomorrowNine() {
  const d = new Date();
  d.setDate(d.getDate() + 1);
  d.setHours(9, 0, 0, 0);
  const pad = (n: number) => String(n).padStart(2, "0");
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

const busy = ref(false);
function fail(e: { message: string }) {
  toast.add({ title: t("crm.telesales.activityFailed"), description: e.message, color: "error" });
}

// --- quick note ---
const quickNote = ref("");
async function addNote() {
  if (!quickNote.value.trim()) return;
  busy.value = true;
  const { error } = await addRow({ lead_id: props.leadId, type: "note", content: quickNote.value.trim() });
  busy.value = false;
  if (error) return fail(error);
  quickNote.value = "";
  refresh();
}

// --- log a call that just happened ---
const callOpen = ref(false);
const callOutcome = ref<Outcome | undefined>();
const callNote = ref("");
function openCall() {
  callOutcome.value = undefined;
  callNote.value = "";
  callOpen.value = true;
}
async function saveCall() {
  if (!callOutcome.value) return;
  busy.value = true;
  const outcome = callOutcome.value;
  const { error } = await addRow({
    lead_id: props.leadId,
    type: "call",
    content: callNote.value.trim() || null,
    completed_at: new Date().toISOString(),
    metadata: { outcome },
  });
  busy.value = false;
  if (error) return fail(error);
  toast.add({ title: t("crm.telesales.callLogged"), color: "success" });
  callOpen.value = false;
  await refresh();
  // an interested lead goes straight to the hand-over step
  if (outcome === "interested" && canHandoff.value) openHandoff();
}

// --- schedule the next activity ---
const schedOpen = ref(false);
const schedType = ref("call");
const schedAt = ref("");
function openSchedule() {
  schedType.value = typeItems.value.find((x) => x.value === "call") ? "call" : (typeItems.value[0]?.value ?? "call");
  schedAt.value = tomorrowNine();
  schedOpen.value = true;
}
async function saveSchedule() {
  if (!schedType.value || !schedAt.value) return;
  busy.value = true;
  const { error } = await addRow({ lead_id: props.leadId, type: schedType.value, scheduled_at: new Date(schedAt.value).toISOString() });
  busy.value = false;
  if (error) {
    if (error.message.includes("lead_activities_one_open_per_lead")) {
      toast.add({ title: t("crm.telesales.openExists"), color: "warning" });
      schedOpen.value = false;
      refresh();
      return;
    }
    return fail(error);
  }
  toast.add({ title: t("crm.telesales.scheduled"), color: "success" });
  schedOpen.value = false;
  refresh();
}

// --- finish the scheduled one ---
const doneOpen = ref(false);
const doneOutcome = ref<Outcome | undefined>();
const doneNote = ref("");
const nextType = ref<string | undefined>();
const nextAt = ref("");
function openDone() {
  doneOutcome.value = undefined;
  doneNote.value = "";
  nextType.value = undefined;
  nextAt.value = tomorrowNine();
  doneOpen.value = true;
}
const doneIsCall = computed(() => open.value?.type === "call");
async function saveDone() {
  if (!open.value || !doneNote.value.trim() || (doneIsCall.value && !doneOutcome.value)) return;
  busy.value = true;
  const outcome = doneOutcome.value;
  const { error } = await rpc("complete_lead_activity", {
    p_activity_id: open.value.id,
    p_content: doneNote.value.trim(),
    p_outcome: doneIsCall.value ? outcome : null,
    p_next_type: nextType.value ?? null,
    p_next_scheduled_at: nextType.value ? new Date(nextAt.value).toISOString() : null,
  });
  busy.value = false;
  if (error) return fail(error);
  toast.add({ title: t("crm.telesales.completed"), color: "success" });
  doneOpen.value = false;
  await refresh();
  if (outcome === "interested" && canHandoff.value) openHandoff();
}

async function remove(a: Activity) {
  const { error } = await supabase.from("lead_activities").delete().eq("id", a.id);
  if (error) return fail(error);
  refresh();
}

// --- hand over to sales ---
const handOpen = ref(false);
const repId = ref<string | undefined>();
const productIds = ref<string[]>([]);
const handNote = ref("");
function openHandoff() {
  repId.value = undefined;
  productIds.value = [];
  handNote.value = "";
  handOpen.value = true;
}
async function saveHandoff() {
  if (!repId.value || !productIds.value.length) return;
  busy.value = true;
  const { error } = await rpc("crm_handoff_lead", {
    p_lead_id: props.leadId,
    p_to: repId.value,
    p_pipeline_id: null,
    p_category_ids: productIds.value,
    p_note: handNote.value,
  });
  busy.value = false;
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
  <div class="space-y-4">
    <div class="flex flex-wrap items-center gap-2">
      <h3 class="me-auto text-lg font-semibold">{{ t("crm.telesales.activities") }}</h3>
      <template v-if="canEdit">
        <UButton size="sm" icon="i-lucide-phone" :label="t('crm.telesales.logCall')" @click="openCall" />
        <UButton
          size="sm"
          color="neutral"
          variant="outline"
          icon="i-lucide-calendar-plus"
          :label="t('crm.telesales.schedule')"
          :disabled="!!open"
          @click="openSchedule"
        />
        <UButton v-if="canHandoff" size="sm" color="success" variant="soft" icon="i-lucide-send" :label="t('crm.telesales.handoff')" @click="openHandoff" />
      </template>
    </div>

    <div v-if="open" class="flex flex-wrap items-center gap-3 rounded-lg border border-default bg-elevated/40 p-3">
      <UIcon :name="typeIcon(open.type)" class="size-5" />
      <div class="min-w-0 flex-1">
        <div class="font-medium">{{ t("crm.telesales.upcoming") }}: {{ typeName(open.type) }}</div>
        <div class="text-sm text-muted">{{ when(open.scheduled_at!) }}</div>
      </div>
      <UButton v-if="canEdit" size="sm" :label="t('crm.telesales.complete')" @click="openDone" />
    </div>

    <div v-if="canEdit" class="flex gap-2">
      <UInput v-model="quickNote" :placeholder="t('crm.telesales.quickNote')" class="flex-1" @keyup.enter="addNote" />
      <UButton color="neutral" variant="outline" icon="i-lucide-plus" :loading="busy" :disabled="!quickNote.trim()" @click="addNote" />
    </div>

    <p v-if="!data?.activities.length" class="py-6 text-center text-muted">{{ t("crm.telesales.noActivities") }}</p>
    <ul v-else class="space-y-3">
      <li v-for="a in data!.activities" :key="a.id" class="flex gap-3">
        <UIcon :name="typeIcon(a.type)" class="mt-1 size-4 shrink-0 text-muted" />
        <div class="min-w-0 flex-1">
          <div class="flex flex-wrap items-center gap-2 text-sm">
            <span class="font-medium">{{ typeName(a.type) }}</span>
            <UBadge v-if="outcomeOf(a)" :color="outcomeColor[outcomeOf(a)]" variant="subtle" size="sm">
              {{ t(`crm.telesales.outcomes.${outcomeOf(a)}`) }}
            </UBadge>
            <UBadge v-if="a.scheduled_at && !a.completed_at" color="info" variant="subtle" size="sm">{{ t("crm.telesales.upcoming") }}</UBadge>
            <span class="text-muted">{{ who(a.created_by) }} · {{ when(a.completed_at ?? a.created_at) }}</span>
          </div>
          <p v-if="a.content" class="whitespace-pre-wrap text-sm">{{ a.content }}</p>
        </div>
        <UButton v-if="canEdit" size="xs" color="neutral" variant="ghost" icon="i-lucide-trash" @click="remove(a)" />
      </li>
    </ul>

    <UModal v-model:open="callOpen" :title="t('crm.telesales.logCall')" :description="leadName">
      <template #body>
        <div class="space-y-4">
          <UFormField :label="t('crm.telesales.outcome')" required>
            <USelect v-model="callOutcome" :items="outcomeItems" class="w-full" />
          </UFormField>
          <UFormField :label="t('crm.telesales.note')">
            <UTextarea v-model="callNote" class="w-full" />
          </UFormField>
        </div>
      </template>
      <template #footer>
        <UButton :label="t('common.save')" :loading="busy" :disabled="!callOutcome" @click="saveCall" />
      </template>
    </UModal>

    <UModal v-model:open="schedOpen" :title="t('crm.telesales.schedule')" :description="leadName">
      <template #body>
        <div class="space-y-4">
          <UFormField :label="t('crm.telesales.activityType')" required>
            <USelect v-model="schedType" :items="typeItems" class="w-full" />
          </UFormField>
          <UFormField :label="t('crm.telesales.when')" required>
            <UInput v-model="schedAt" type="datetime-local" class="w-full" />
          </UFormField>
        </div>
      </template>
      <template #footer>
        <UButton :label="t('common.save')" :loading="busy" :disabled="!schedType || !schedAt" @click="saveSchedule" />
      </template>
    </UModal>

    <UModal v-model:open="doneOpen" :title="t('crm.telesales.complete')" :description="leadName">
      <template #body>
        <div class="space-y-4">
          <UFormField v-if="doneIsCall" :label="t('crm.telesales.outcome')" required>
            <USelect v-model="doneOutcome" :items="outcomeItems" class="w-full" />
          </UFormField>
          <UFormField :label="t('crm.telesales.note')" required>
            <UTextarea v-model="doneNote" class="w-full" />
          </UFormField>
          <UFormField :label="t('crm.telesales.nextOptional')">
            <USelect v-model="nextType" :items="typeItems" :placeholder="t('crm.telesales.noNext')" class="w-full" />
          </UFormField>
          <UFormField v-if="nextType" :label="t('crm.telesales.when')">
            <UInput v-model="nextAt" type="datetime-local" class="w-full" />
          </UFormField>
        </div>
      </template>
      <template #footer>
        <UButton :label="t('common.save')" :loading="busy" :disabled="!doneNote.trim() || (doneIsCall && !doneOutcome)" @click="saveDone" />
      </template>
    </UModal>

    <UModal v-model:open="handOpen" :title="t('crm.telesales.handoff')" :description="leadName">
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
        <UButton :label="t('crm.telesales.handoff')" :loading="busy" :disabled="!repId || !productIds.length" @click="saveHandoff" />
      </template>
    </UModal>
  </div>
</template>
