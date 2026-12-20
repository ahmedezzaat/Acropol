<script setup lang="ts">
definePageMeta({ layout: "dashboard", crmPermission: { module: "crm_kpi", action: "view" } });
useHead({ htmlAttrs: { class: "carbon" } });

const supabase = useSupabaseClient();
const toast = useToast();
const me = useSupabaseUser();
const { t } = useI18n();
const { hasPermission } = usePermissions();
const canManage = computed(() => hasPermission("crm_kpi", "manage"));

// the functions and tables of migration 0206 are not in the generated types
type Res = PromiseLike<{ data: unknown; error: { message: string } | null }>;
const rpc = supabase.rpc.bind(supabase) as unknown as (fn: string, args?: Record<string, unknown>) => Res;
const table = (name: string) => supabase.from(name as never) as unknown as {
  select: (c: string) => Res & { eq: (k: string, v: unknown) => Res };
  upsert: (v: unknown) => Res;
  insert: (v: Record<string, unknown> | Record<string, unknown>[]) => Res;
  delete: () => { eq: (k: string, v: unknown) => Res };
};

interface TeleRow {
  user_id: string; full_name: string; calls: number; handoffs: number; accepted: number;
  rejected: number; pending: number; progressed: number; quality_avg: number | null; quality_n: number;
}
interface SalesRow {
  user_id: string; full_name: string; received: number; contacted: number; within_target: number;
  avg_hours: number | null; meetings: number; quotes: number; won: number; won_value: number;
}

const tab = ref<"tele" | "sales">("tele");
// the KPIs are quarterly: the quarter is the default, the shorter periods are for a closer look
const period = ref("thisQuarter");
// how the count KPIs are shown: the total of the period, or its average per day / week / month
const unit = ref<"total" | "day" | "week" | "month">("total");

// the week starts on Saturday
function startOfWeek(d: Date) {
  const x = new Date(d.getFullYear(), d.getMonth(), d.getDate());
  x.setDate(x.getDate() - ((x.getDay() + 1) % 7));
  return x;
}
const DAY = 86400000;
const range = computed(() => {
  const now = new Date();
  const day = (d: Date) => new Date(d.getFullYear(), d.getMonth(), d.getDate());
  const addDays = (d: Date, n: number) => {
    const x = new Date(d);
    x.setDate(x.getDate() + n);
    return x;
  };
  const w = startOfWeek(now);
  const q = Math.floor(now.getMonth() / 3) * 3;
  switch (period.value) {
    case "lastQuarter": return { from: new Date(now.getFullYear(), q - 3, 1), to: new Date(now.getFullYear(), q, 1) };
    case "thisMonth": return { from: new Date(now.getFullYear(), now.getMonth(), 1), to: addDays(day(now), 1) };
    case "lastMonth": return { from: new Date(now.getFullYear(), now.getMonth() - 1, 1), to: new Date(now.getFullYear(), now.getMonth(), 1) };
    case "thisWeek": return { from: w, to: addDays(day(now), 1) };
    case "lastWeek": return { from: addDays(w, -7), to: w };
    default: return { from: new Date(now.getFullYear(), q, 1), to: new Date(now.getFullYear(), q + 3, 1) };
  }
});
const periodItems = computed(() =>
  ["thisQuarter", "lastQuarter", "thisMonth", "lastMonth", "thisWeek", "lastWeek"].map((v) => ({ value: v, label: t(`crm.kpi.periods.${v}`) })),
);
const unitItems = computed(() => ["total", "day", "week", "month"].map((v) => ({ value: v, label: t(`crm.kpi.units.${v}`) })));

// the quarter the period sits in (the count targets are for a whole quarter)
const quarter = computed(() => {
  const f = range.value.from;
  const from = new Date(f.getFullYear(), Math.floor(f.getMonth() / 3) * 3, 1);
  return { from, to: new Date(from.getFullYear(), from.getMonth() + 3, 1) };
});
function workDaysBetween(from: Date, to: Date) {
  let n = 0;
  for (const d = new Date(from); d.getTime() < to.getTime(); d.setDate(d.getDate() + 1)) if (d.getDay() !== 5) n++;
  return n;
}
// elapsed part of the period (up to now), and the whole quarter, in each unit
const elapsedEnd = computed(() => new Date(Math.min(range.value.to.getTime(), Date.now())));
const elapsedUnits = computed(() => {
  const days = Math.max((elapsedEnd.value.getTime() - range.value.from.getTime()) / DAY, 1);
  return { day: Math.max(workDaysBetween(range.value.from, elapsedEnd.value), 1), week: Math.max(days / 7, 1 / 7), month: Math.max(days / 30.44, 1 / 30.44) };
});
const quarterUnits = computed(() => {
  const days = (quarter.value.to.getTime() - quarter.value.from.getTime()) / DAY;
  return { day: workDaysBetween(quarter.value.from, quarter.value.to), week: days / 7, month: 3 };
});
// the share of the quarter's target that belongs to the period: all of it for a quarter
const periodShare = computed(() => Math.min((range.value.to.getTime() - range.value.from.getTime()) / (quarter.value.to.getTime() - quarter.value.from.getTime()), 1));

const { data, refresh, status } = useAsyncData(
  "kpi-data",
  async () => {
    const args = { p_from: range.value.from.toISOString(), p_to: range.value.to.toISOString() };
    const [tele, sales, targets, own] = await Promise.all([
      rpc("kpi_telesales", args),
      rpc("kpi_sales", args),
      table("kpi_targets").select("key, value"),
      table("kpi_user_targets").select("user_id, key, value"),
    ]);
    const mine: Record<string, Record<string, number>> = {};
    for (const r of (own.data ?? []) as { user_id: string; key: string; value: number }[]) (mine[r.user_id] ||= {})[r.key] = Number(r.value);
    const tg: Record<string, number | null> = {};
    for (const r of (targets.data ?? []) as { key: string; value: number | null }[]) tg[r.key] = r.value === null ? null : Number(r.value);
    return { tele: (tele.data ?? []) as TeleRow[], sales: (sales.data ?? []) as SalesRow[], tg, mine };
  },
  { watch: [period] },
);

type Tone = "success" | "error" | "neutral";
// higherIsBetter: reaching the target is green; otherwise at or under it is green
function tone(actual: number | null, target: number | null | undefined, higherIsBetter = true): Tone {
  if (actual === null || target === null || target === undefined) return "neutral";
  return (higherIsBetter ? actual >= target : actual <= target) ? "success" : "error";
}
const pct = (a: number, b: number) => (b > 0 ? Math.round((a / b) * 100) : null);
const fmt = (n: number | null, suffix = "") => (n === null ? "—" : `${Number.isInteger(n) ? n : n.toFixed(1)}${suffix}`);
const money = (n: number) => new Intl.NumberFormat("ar-EG").format(n);
// a person's own target, else the general one
const tgtFor = (uid: string, k: string) => data.value?.mine[uid]?.[k] ?? data.value?.tg[k] ?? null;

// a count KPI: the total of the period against its share of the quarter's target, or the average per unit
function countCell(uid: string, key: string, targetKey: string, actual: number, sub = "") {
  const quarterTarget = tgtFor(uid, targetKey);
  if (unit.value === "total") {
    const target = quarterTarget === null ? null : Math.round(quarterTarget * periodShare.value * 10) / 10;
    return { key, value: fmt(actual), target: fmt(target), tone: tone(actual, target), sub };
  }
  const u = unit.value;
  const avg = Math.round((actual / elapsedUnits.value[u]) * 10) / 10;
  const targetAvg = quarterTarget === null ? null : Math.round((quarterTarget / quarterUnits.value[u]) * 10) / 10;
  return { key, value: fmt(avg), target: fmt(targetAvg), tone: tone(avg, targetAvg), sub };
}

const teleRows = computed(() =>
  (data.value?.tele ?? []).map((r) => {
    const tgt = (k: string) => tgtFor(r.user_id, k);
    const accept = pct(r.accepted, r.handoffs);
    const progress = pct(r.progressed, r.accepted);
    return {
      r,
      cells: [
        countCell(r.user_id, "calls", "tele_calls", r.calls),
        countCell(r.user_id, "handoffs", "tele_handoffs", r.handoffs),
        { key: "acceptance", value: fmt(accept, "%"), target: fmt(tgt("tele_acceptance"), "%"), tone: tone(accept, tgt("tele_acceptance")), sub: t("crm.kpi.acceptSub", { a: r.accepted, rj: r.rejected, p: r.pending }) },
        { key: "quality", value: fmt(r.quality_avg), target: fmt(tgt("tele_quality")), tone: tone(r.quality_avg, tgt("tele_quality")), sub: t("crm.kpi.qualitySub", { n: r.quality_n }) },
        { key: "progression", value: fmt(progress, "%"), target: fmt(tgt("tele_progression"), "%"), tone: tone(progress, tgt("tele_progression")), sub: t("crm.kpi.progressSub", { a: r.progressed, b: r.accepted }) },
      ],
    };
  }),
);
const salesRows = computed(() =>
  (data.value?.sales ?? []).map((r) => {
    const tgt = (k: string) => tgtFor(r.user_id, k);
    const within = pct(r.within_target, r.received);
    const close = pct(r.won, r.quotes);
    return {
      r,
      cells: [
        { key: "firstContact", value: r.avg_hours === null ? "—" : `${fmt(Number(r.avg_hours))} ${t("crm.kpi.hours")}`, target: `${fmt(tgt("sales_first_contact_hours"))} ${t("crm.kpi.hours")}`, tone: tone(r.avg_hours === null ? null : Number(r.avg_hours), tgt("sales_first_contact_hours"), false), sub: t("crm.kpi.firstSub", { w: within ?? 0, n: r.received }) },
        countCell(r.user_id, "meetings", "sales_meetings", r.meetings),
        countCell(r.user_id, "quotes", "sales_quotes", r.quotes),
        countCell(r.user_id, "deals", "sales_deals", r.won, r.won ? money(Number(r.won_value)) : ""),
        { key: "closeRate", value: fmt(close, "%"), target: fmt(tgt("sales_close_rate"), "%"), tone: tone(close, tgt("sales_close_rate")), sub: "" },
      ],
    };
  }),
);
const toneClass: Record<Tone, string> = { success: "text-success", error: "text-error", neutral: "text-highlighted" };

// --- targets: the general ones, or one person's own ---
const TARGET_KEYS = [
  "tele_calls", "tele_handoffs", "tele_acceptance", "tele_quality", "tele_progression",
  "sales_first_contact_hours", "sales_meetings", "sales_quotes", "sales_deals", "sales_close_rate",
];
const targetsOpen = ref(false);
const draft = ref<Record<string, string>>({});
const saving = ref(false);
const GENERAL = "__general__";
const targetFor = ref<string>(GENERAL);
// people with a row in either table; the keys of their team only
const peopleItems = computed(() => {
  const seen = new Map<string, string>();
  for (const r of [...(data.value?.tele ?? []), ...(data.value?.sales ?? [])]) seen.set(r.user_id, r.full_name);
  return [{ value: GENERAL, label: t("crm.kpi.general") }, ...[...seen].map(([value, label]) => ({ value, label }))];
});
const shownKeys = computed(() => {
  if (targetFor.value === GENERAL) return TARGET_KEYS;
  const isTele = (data.value?.tele ?? []).some((r) => r.user_id === targetFor.value);
  const isSales = (data.value?.sales ?? []).some((r) => r.user_id === targetFor.value);
  return TARGET_KEYS.filter((k) => (k.startsWith("tele_") && isTele) || (k.startsWith("sales_") && isSales));
});
function fillDraft() {
  const uid = targetFor.value;
  draft.value = Object.fromEntries(
    TARGET_KEYS.map((k) => {
      const v = uid === GENERAL ? (data.value?.tg[k] ?? null) : (data.value?.mine[uid]?.[k] ?? null);
      return [k, v === null ? "" : String(v)];
    }),
  );
}
watch(targetFor, fillDraft);
function openTargets() {
  targetFor.value = GENERAL;
  fillDraft();
  targetsOpen.value = true;
}
async function saveTargets() {
  saving.value = true;
  let error: { message: string } | null = null;
  if (targetFor.value === GENERAL) {
    const rows = TARGET_KEYS.map((k) => ({ key: k, value: draft.value[k] === "" ? null : Number(draft.value[k]), updated_at: new Date().toISOString() }));
    ({ error } = await table("kpi_targets").upsert(rows));
  } else {
    // the person's own targets: what is filled in replaces the general one, an empty field goes back to it
    const uid = targetFor.value;
    ({ error } = await table("kpi_user_targets").delete().eq("user_id", uid));
    const rows = shownKeys.value.filter((k) => draft.value[k] !== "").map((k) => ({ user_id: uid, key: k, value: Number(draft.value[k]) }));
    if (!error && rows.length) ({ error } = await table("kpi_user_targets").insert(rows));
  }
  saving.value = false;
  if (error) {
    toast.add({ title: t("crm.kpi.saveFailed"), description: error.message, color: "error" });
    return;
  }
  targetsOpen.value = false;
  refresh();
}

// --- a quality score for a sampled call ---
const { data: ledTeams } = useAsyncData("kpi-led-teams", async () => {
  const { data: rows } = await supabase.from("teams").select("id").eq("leader_id", (me.value?.id ?? me.value?.sub) as string);
  return rows?.length ?? 0;
});
const canScore = computed(() => canManage.value || (ledTeams.value ?? 0) > 0);
const scoreOpen = ref(false);
const scoreUser = ref<{ id: string; name: string } | null>(null);
const scoreValue = ref<number | null>(null);
const scoreNote = ref("");
function openScore(r: TeleRow) {
  scoreUser.value = { id: r.user_id, name: r.full_name };
  scoreValue.value = null;
  scoreNote.value = "";
  scoreOpen.value = true;
}
async function saveScore() {
  if (!scoreUser.value || scoreValue.value === null) return;
  saving.value = true;
  const { error } = await table("kpi_call_scores").insert({ user_id: scoreUser.value.id, score: scoreValue.value, note: scoreNote.value.trim() || null });
  saving.value = false;
  if (error) {
    toast.add({ title: t("crm.kpi.saveFailed"), description: error.message, color: "error" });
    return;
  }
  toast.add({ title: t("crm.kpi.scoreSaved"), color: "success" });
  scoreOpen.value = false;
  refresh();
}
</script>

<template>
  <UDashboardPanel>
    <template #header>
      <UDashboardNavbar :title="t('crm.kpi.title')">
        <template #leading><UDashboardSidebarCollapse /></template>
        <template #right>
          <UButton v-if="canManage" icon="i-lucide-target" color="neutral" variant="outline" :label="t('crm.kpi.targets')" @click="openTargets" />
        </template>
      </UDashboardNavbar>
    </template>
    <template #body>
      <div class="space-y-4">
        <div class="flex flex-wrap items-center gap-3">
          <UTabs v-model="tab" :items="[{ label: t('crm.kpi.tele'), value: 'tele' }, { label: t('crm.kpi.sales'), value: 'sales' }]" :content="false" />
          <USelect v-model="period" :items="periodItems" class="w-44" />
          <USelect v-model="unit" :items="unitItems" class="w-44" />
        </div>

        <div v-if="status === 'pending'" class="flex justify-center py-10"><UIcon name="i-lucide-loader-2" class="size-6 animate-spin text-muted" /></div>

        <template v-else>
          <p v-if="tab === 'tele' ? !teleRows.length : !salesRows.length" class="py-10 text-center text-muted">{{ t("crm.kpi.empty") }}</p>

          <div v-else class="overflow-x-auto rounded-lg border border-default">
            <table class="w-full min-w-[720px] text-sm">
              <thead class="bg-elevated/60 text-start text-xs text-muted">
                <tr>
                  <th class="p-3 text-start">{{ t("crm.kpi.person") }}</th>
                  <th v-for="c in (tab === 'tele' ? teleRows[0] : salesRows[0])!.cells" :key="c.key" class="p-3 text-start">
                    {{ t(`crm.kpi.cols.${c.key}`) }}
                  </th>
                  <th v-if="tab === 'tele' && canScore" class="p-3" />
                </tr>
              </thead>
              <tbody class="divide-y divide-default">
                <tr v-for="row in tab === 'tele' ? teleRows : salesRows" :key="row.r.user_id">
                  <td class="p-3 font-medium">{{ row.r.full_name }}</td>
                  <td v-for="c in row.cells" :key="c.key" class="p-3">
                    <div class="text-lg font-semibold" :class="toneClass[c.tone]">{{ c.value }}</div>
                    <div class="text-xs text-muted">{{ t("crm.kpi.target") }}: {{ c.target }}</div>
                    <div v-if="c.sub" class="text-xs text-muted">{{ c.sub }}</div>
                  </td>
                  <td v-if="tab === 'tele' && canScore" class="p-3">
                    <UButton size="xs" color="neutral" variant="outline" icon="i-lucide-clipboard-check" :label="t('crm.kpi.addScore')" @click="openScore(row.r as TeleRow)" />
                  </td>
                </tr>
              </tbody>
            </table>
          </div>

          <p class="text-xs text-muted">{{ t(tab === "tele" ? "crm.kpi.noteTele" : "crm.kpi.noteSales") }}</p>
        </template>
      </div>

      <UModal v-model:open="targetsOpen" :title="t('crm.kpi.targets')" :description="targetFor === GENERAL ? t('crm.kpi.targetsHelp') : t('crm.kpi.targetsPersonHelp')">
        <template #body>
          <div class="space-y-3">
            <UFormField :label="t('crm.kpi.targetsFor')">
              <USelect v-model="targetFor" :items="peopleItems" class="w-full" />
            </UFormField>
            <UFormField v-for="k in shownKeys" :key="k" :label="t(`crm.kpi.targetNames.${k}`)">
              <UInput
                v-model="draft[k]"
                type="number"
                inputmode="decimal"
                :placeholder="targetFor === GENERAL ? t('crm.kpi.notSet') : t('crm.kpi.useGeneral', { v: data?.tg[k] ?? '—' })"
                class="w-full"
              />
            </UFormField>
          </div>
        </template>
        <template #footer><UButton :label="t('common.save')" :loading="saving" @click="saveTargets" /></template>
      </UModal>

      <UModal v-model:open="scoreOpen" :title="t('crm.kpi.addScore')" :description="scoreUser?.name">
        <template #body>
          <div class="space-y-4">
            <UFormField :label="t('crm.kpi.score')" required>
              <UInput v-model="scoreValue" type="number" min="0" max="100" class="w-full" />
            </UFormField>
            <UFormField :label="t('crm.telesales.note')">
              <UTextarea v-model="scoreNote" class="w-full" />
            </UFormField>
          </div>
        </template>
        <template #footer>
          <UButton :label="t('common.save')" :loading="saving" :disabled="scoreValue === null || scoreValue < 0 || scoreValue > 100" @click="saveScore" />
        </template>
      </UModal>
    </template>
  </UDashboardPanel>
</template>
