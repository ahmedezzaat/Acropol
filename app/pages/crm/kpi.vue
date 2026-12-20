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
type Chain = Res & { eq: (k: string, v: unknown) => Chain; is: (k: string, v: null) => Chain; in: (k: string, v: string[]) => Chain };
const table = (name: string) => supabase.from(name as never) as unknown as {
  select: (c: string) => Chain;
  insert: (v: Record<string, unknown> | Record<string, unknown>[]) => Res;
  delete: () => Chain;
};

interface TeleRow {
  user_id: string; full_name: string; calls: number; handoffs: number; accepted: number;
  rejected: number; pending: number; progressed: number; quality_avg: number | null; quality_n: number;
}
interface SalesRow {
  user_id: string; full_name: string; received: number; contacted: number; within_target: number;
  avg_hours: number | null; meetings: number; quotes: number; won: number; won_value: number;
  contract_value: number; new_customers: number;
}

const tab = ref<"tele" | "sales" | "hygiene">("tele");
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

type GoalType = "seller" | "telesales";
const { data, refresh, status } = useAsyncData(
  "kpi-data",
  async () => {
    const args = { p_from: range.value.from.toISOString(), p_to: range.value.to.toISOString() };
    const gy = quarter.value.from.getFullYear();
    const gq = Math.floor(quarter.value.from.getMonth() / 3) + 1;
    const [tele, sales, goals, shared] = await Promise.all([
      rpc("kpi_telesales", args),
      rpc("kpi_sales", args),
      table("kpi_goals").select("scope, user_id, key, value").eq("year", gy).eq("quarter", gq).in("scope", ["seller", "telesales", "user"]),
      rpc("kpi_company_targets", { p_year: gy, p_quarter: gq }),
    ]);
    // the target of the quarter: a person's own, else the one of his type
    const byType: Record<string, Record<string, number>> = { seller: {}, telesales: {} };
    const mine: Record<string, Record<string, number>> = {};
    const own: Record<string, Record<string, number>> = {};
    for (const r of (goals.data ?? []) as { scope: string; user_id: string | null; key: string; value: number }[]) {
      if (r.scope === "user" && r.user_id) (own[r.user_id] ||= {})[r.key] = Number(r.value);
      else if (byType[r.scope]) byType[r.scope]![r.key] = Number(r.value);
    }
    for (const [u, v] of Object.entries(own)) mine[u] = { ...v };
    // the company's sales target, shared between the sellers (their own target first)
    for (const r of (shared.data ?? []) as { user_id: string; key: string; target: number | null }[]) {
      if (r.target !== null) (mine[r.user_id] ||= {})[r.key] = Number(r.target);
    }
    return { tele: (tele.data ?? []) as TeleRow[], sales: (sales.data ?? []) as SalesRow[], byType, mine };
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
// English digits with thousands separators everywhere
const nf = new Intl.NumberFormat("en-US", { maximumFractionDigits: 1 });
const fmt = (n: number | null, suffix = "") => (n === null ? "—" : `${nf.format(n)}${suffix}`);
const money = (n: number) => nf.format(n);
// a person's own target, else the general one
const tgtFor = (uid: string, type: GoalType, k: string) => data.value?.mine[uid]?.[k] ?? data.value?.byType[type]?.[k] ?? null;

// a count KPI: the total of the period against its share of the quarter's target, or the average per unit.
// A "daily" target (new customers per day) is turned into the quarter's by its working days.
function countCell(uid: string, type: GoalType, key: string, targetKey: string, actual: number, sub = "", opts: { daily?: boolean; money?: boolean } = {}) {
  const raw = tgtFor(uid, type, targetKey);
  const quarterTarget = raw === null ? null : opts.daily ? raw * quarterUnits.value.day : raw;
  const show = (n: number | null) => (n === null ? "—" : opts.money ? money(Math.round(n)) : fmt(n));
  if (unit.value === "total") {
    const target = quarterTarget === null ? null : Math.round(quarterTarget * periodShare.value * 10) / 10;
    return { key, value: show(actual), target: show(target), tone: tone(actual, target), sub };
  }
  const u = unit.value;
  const avg = Math.round((actual / elapsedUnits.value[u]) * 10) / 10;
  const targetAvg = quarterTarget === null ? null : Math.round((quarterTarget / quarterUnits.value[u]) * 10) / 10;
  return { key, value: show(avg), target: show(targetAvg), tone: tone(avg, targetAvg), sub };
}

const teleRows = computed(() =>
  (data.value?.tele ?? []).map((r) => {
    const tgt = (k: string) => tgtFor(r.user_id, "telesales", k);
    const accept = pct(r.accepted, r.handoffs);
    const progress = pct(r.progressed, r.accepted);
    return {
      r,
      cells: [
        countCell(r.user_id, "telesales", "calls", "tele_calls", r.calls),
        countCell(r.user_id, "telesales", "handoffs", "tele_handoffs", r.handoffs),
        { key: "acceptance", value: fmt(accept, "%"), target: fmt(tgt("tele_acceptance"), "%"), tone: tone(accept, tgt("tele_acceptance")), sub: t("crm.kpi.acceptSub", { a: r.accepted, rj: r.rejected, p: r.pending }) },
        { key: "quality", value: fmt(r.quality_avg), target: fmt(tgt("tele_quality")), tone: tone(r.quality_avg, tgt("tele_quality")), sub: t("crm.kpi.qualitySub", { n: r.quality_n }) },
        { key: "progression", value: fmt(progress, "%"), target: fmt(tgt("tele_progression"), "%"), tone: tone(progress, tgt("tele_progression")), sub: t("crm.kpi.progressSub", { a: r.progressed, b: r.accepted }) },
      ],
    };
  }),
);
const salesRows = computed(() =>
  (data.value?.sales ?? []).map((r) => {
    const tgt = (k: string) => tgtFor(r.user_id, "seller", k);
    const within = pct(r.within_target, r.received);
    const close = pct(r.won, r.quotes);
    return {
      r,
      cells: [
        { key: "firstContact", value: r.avg_hours === null ? "—" : `${fmt(Number(r.avg_hours))} ${t("crm.kpi.hours")}`, target: `${fmt(tgt("sales_first_contact_hours"))} ${t("crm.kpi.hours")}`, tone: tone(r.avg_hours === null ? null : Number(r.avg_hours), tgt("sales_first_contact_hours"), false), sub: t("crm.kpi.firstSub", { w: within ?? 0, n: r.received }) },
        countCell(r.user_id, "seller", "newCustomers", "sales_new_per_day", r.new_customers, "", { daily: true }),
        countCell(r.user_id, "seller", "meetings", "sales_meetings", r.meetings),
        countCell(r.user_id, "seller", "quotes", "sales_quotes", r.quotes),
        countCell(r.user_id, "seller", "salesValue", "sales_value", Number(r.contract_value), t("crm.kpi.dealsSub", { n: r.won }), { money: true }),
        { key: "closeRate", value: fmt(close, "%"), target: fmt(tgt("sales_close_rate"), "%"), tone: tone(close, tgt("sales_close_rate")), sub: "" },
      ],
    };
  }),
);
const toneClass: Record<Tone, string> = { success: "text-success", error: "text-error", neutral: "text-highlighted" };

// --- CRM hygiene: how well each seller keeps his open deals up to date ---
interface HygieneRow {
  user_id: string; full_name: string; open_deals: number; no_next: number; overdue: number; stale: number;
  no_value: number; clean: number; untouched_leads: number; open_value: number;
}
interface HygieneDeal { deal_id: string; title: string | null; party: string | null; stage: string; issue: string; days: number | null; value: number | null }
const { data: hygiene, status: hygStatus } = useAsyncData("kpi-hygiene", async () => ((await rpc("kpi_hygiene")).data ?? []) as HygieneRow[], { lazy: true });
const score = (r: HygieneRow) => (r.open_deals ? Math.round((r.clean / r.open_deals) * 100) : null);
const scoreColor = (v: number | null) => (v === null ? "neutral" : v >= 70 ? "success" : v >= 40 ? "warning" : "error");
const hygOpen = ref(false);
const hygUser = ref<HygieneRow | null>(null);
const hygDeals = ref<HygieneDeal[]>([]);
const hygLoading = ref(false);
async function showHygiene(r: HygieneRow) {
  hygUser.value = r;
  hygOpen.value = true;
  hygLoading.value = true;
  hygDeals.value = ((await rpc("kpi_hygiene_deals", { p_user: r.user_id })).data ?? []) as HygieneDeal[];
  hygLoading.value = false;
}

// --- targets: one measure at a time; the company's (or everyone's) target on top, people below ---
interface Metric { key: string; group: GoalType; shared: boolean; adds: boolean; money?: boolean }
// shared: the company sets one total for the quarter and it is divided between the people
const METRICS: Metric[] = [
  { key: "sales_value", group: "seller", shared: true, adds: true, money: true },
  { key: "sales_quotes", group: "seller", shared: true, adds: true },
  { key: "sales_new_per_day", group: "seller", shared: false, adds: false },
  { key: "sales_meetings", group: "seller", shared: false, adds: true },
  { key: "sales_first_contact_hours", group: "seller", shared: false, adds: false },
  { key: "sales_close_rate", group: "seller", shared: false, adds: false },
  { key: "tele_calls", group: "telesales", shared: true, adds: true },
  { key: "tele_handoffs", group: "telesales", shared: false, adds: true },
  { key: "tele_acceptance", group: "telesales", shared: false, adds: false },
  { key: "tele_quality", group: "telesales", shared: false, adds: false },
  { key: "tele_progression", group: "telesales", shared: false, adds: false },
];
const targetsOpen = ref(false);
const saving = ref(false);
const goalYear = ref(new Date().getFullYear());
const metricKey = ref("sales_value");
const metric = computed(() => METRICS.find((m) => m.key === metricKey.value)!);
const top = ref<string[]>(["", "", "", ""]); // the company's total, or the same target for everyone
const own = ref<Record<string, string[]>>({}); // people's own targets (what differs)
const yearItems = computed(() => [goalYear.value - 1, goalYear.value, goalYear.value + 1, goalYear.value + 2].filter((v, i, a) => a.indexOf(v) === i).map((v) => ({ value: v, label: String(v) })));
const metricItems = computed(() => [
  { type: "label" as const, label: t("crm.kpi.sales") },
  ...METRICS.filter((m) => m.group === "seller").map((m) => ({ value: m.key, label: t(`crm.kpi.targetNames.${m.key}`) })),
  { type: "label" as const, label: t("crm.kpi.tele") },
  ...METRICS.filter((m) => m.group === "telesales").map((m) => ({ value: m.key, label: t(`crm.kpi.targetNames.${m.key}`) })),
]);
const people = computed(() => ((metric.value.group === "seller" ? data.value?.sales : data.value?.tele) ?? []).map((r) => ({ id: r.user_id, name: r.full_name })));
const topScope = computed(() => (metric.value.shared ? "company" : metric.value.group));
const num = (v: string | undefined) => (v === undefined || v === "" ? null : Number(v));
const unitOf = (k: string) => t(`crm.kpi.targetUnits.${k}`);
// what a person gets in a quarter: his own number, else (shared) his part of what is left of the company's total, else the same for everyone
function effective(uid: string, q: number): number | null {
  const mine = num(own.value[uid]?.[q]);
  if (mine !== null) return mine;
  const total = num(top.value[q]);
  if (total === null) return null;
  if (!metric.value.shared) return total;
  const list = people.value;
  const fixed = list.reduce((a, p) => a + (num(own.value[p.id]?.[q]) ?? 0), 0);
  const free = list.filter((p) => num(own.value[p.id]?.[q]) === null).length;
  return free ? Math.max(total - fixed, 0) / free : null;
}
const fmtN = (n: number | null) => (n === null ? "" : nf.format(metric.value.money ? Math.round(n) : n));
const allocated = (q: number) => people.value.reduce((a, p) => a + (effective(p.id, q) ?? 0), 0);
const yearOf = (arr: string[]) => arr.reduce((a, v) => a + (num(v) ?? 0), 0);
const hasOwn = (uid: string) => (own.value[uid] ?? []).some((v) => v !== "");
async function loadDraft() {
  const { data: rows } = await table("kpi_goals").select("scope, user_id, quarter, value").eq("year", goalYear.value).eq("key", metricKey.value).in("scope", [topScope.value, "user"]);
  const t4 = ["", "", "", ""];
  const tp = [...t4];
  const ow: Record<string, string[]> = {};
  for (const r of (rows ?? []) as { scope: string; user_id: string | null; quarter: number; value: number }[]) {
    if (r.scope === "user" && r.user_id) (ow[r.user_id] ||= [...t4])[r.quarter - 1] = String(r.value);
    else if (r.scope === topScope.value && !r.user_id) tp[r.quarter - 1] = String(r.value);
  }
  top.value = tp;
  own.value = ow;
}
watch([goalYear, metricKey], () => targetsOpen.value && loadDraft());
async function openTargets() {
  await loadDraft();
  targetsOpen.value = true;
}
function setOwn(uid: string, q: number, v: string) {
  const row = own.value[uid] ? [...own.value[uid]!] : ["", "", "", ""];
  row[q] = v;
  own.value = { ...own.value, [uid]: row };
}
const resetPerson = (uid: string) => {
  const { [uid]: _gone, ...rest } = own.value;
  own.value = rest;
};
async function saveTargets() {
  saving.value = true;
  const ids = people.value.map((p) => p.id);
  const delTop = table("kpi_goals").delete().eq("year", goalYear.value).eq("key", metricKey.value).eq("scope", topScope.value).is("user_id", null);
  const delOwn = table("kpi_goals").delete().eq("year", goalYear.value).eq("key", metricKey.value).eq("scope", "user").in("user_id", ids);
  let { error } = (await Promise.all([delTop, delOwn])).find((r) => r.error) ?? { error: null };
  const rows: Record<string, unknown>[] = [];
  top.value.forEach((v, i) => v !== "" && rows.push({ scope: topScope.value, user_id: null, year: goalYear.value, quarter: i + 1, key: metricKey.value, value: Number(v) }));
  for (const id of ids) (own.value[id] ?? []).forEach((v, i) => v !== "" && rows.push({ scope: "user", user_id: id, year: goalYear.value, quarter: i + 1, key: metricKey.value, value: Number(v) }));
  if (!error && rows.length) ({ error } = await table("kpi_goals").insert(rows));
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
          <UTabs v-model="tab" :items="[{ label: t('crm.kpi.tele'), value: 'tele' }, { label: t('crm.kpi.sales'), value: 'sales' }, { label: t('crm.kpi.hygiene.tab'), value: 'hygiene' }]" :content="false" />
          <template v-if="tab !== 'hygiene'">
            <USelect v-model="period" :items="periodItems" class="w-44" />
            <USelect v-model="unit" :items="unitItems" class="w-44" />
          </template>
        </div>

        <template v-if="tab === 'hygiene'">
          <div v-if="hygStatus === 'pending'" class="flex justify-center py-10"><UIcon name="i-lucide-loader-2" class="size-6 animate-spin text-muted" /></div>
          <p v-else-if="!hygiene?.length" class="py-10 text-center text-muted">{{ t("crm.kpi.empty") }}</p>
          <div v-else class="overflow-x-auto rounded-lg border border-default">
            <table class="w-full min-w-[820px] text-sm">
              <thead class="bg-elevated/60 text-start text-xs text-muted">
                <tr>
                  <th class="p-3 text-start">{{ t("crm.kpi.person") }}</th>
                  <th class="p-3 text-start">{{ t("crm.kpi.hygiene.score") }}</th>
                  <th class="p-3 text-start">{{ t("crm.kpi.hygiene.open") }}</th>
                  <th class="p-3 text-start">{{ t("crm.kpi.hygiene.noNext") }}</th>
                  <th class="p-3 text-start">{{ t("crm.kpi.hygiene.overdue") }}</th>
                  <th class="p-3 text-start">{{ t("crm.kpi.hygiene.stale") }}</th>
                  <th class="p-3 text-start">{{ t("crm.kpi.hygiene.noValue") }}</th>
                  <th class="p-3 text-start">{{ t("crm.kpi.hygiene.untouched") }}</th>
                  <th class="p-3" />
                </tr>
              </thead>
              <tbody class="divide-y divide-default">
                <tr v-for="r in hygiene" :key="r.user_id">
                  <td class="p-3 font-medium">{{ r.full_name }}</td>
                  <td class="p-3">
                    <UBadge v-if="score(r) !== null" :color="scoreColor(score(r))" variant="subtle" :label="`${score(r)}%`" />
                    <span v-else class="text-muted">—</span>
                  </td>
                  <td class="p-3">{{ fmt(r.open_deals) }}<div v-if="r.open_value" class="text-xs text-muted">{{ money(Math.round(Number(r.open_value))) }}</div></td>
                  <td class="p-3" :class="r.no_next ? 'text-error' : 'text-muted'">{{ fmt(r.no_next) }}</td>
                  <td class="p-3" :class="r.overdue ? 'text-error' : 'text-muted'">{{ fmt(r.overdue) }}</td>
                  <td class="p-3" :class="r.stale ? 'text-warning' : 'text-muted'">{{ fmt(r.stale) }}</td>
                  <td class="p-3 text-muted">{{ fmt(r.no_value) }}</td>
                  <td class="p-3" :class="r.untouched_leads ? 'text-warning' : 'text-muted'">{{ fmt(r.untouched_leads) }}</td>
                  <td class="p-3"><UButton size="xs" color="neutral" variant="outline" :label="t('crm.kpi.hygiene.details')" :disabled="!r.open_deals" @click="showHygiene(r)" /></td>
                </tr>
              </tbody>
            </table>
          </div>
          <p class="text-xs text-muted">{{ t("crm.kpi.hygiene.note") }}</p>
        </template>

        <div v-if="tab !== 'hygiene' && status === 'pending'" class="flex justify-center py-10"><UIcon name="i-lucide-loader-2" class="size-6 animate-spin text-muted" /></div>

        <template v-else-if="tab !== 'hygiene'">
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

      <UModal v-model:open="targetsOpen" :title="t('crm.kpi.targets')" :description="metric.shared ? t('crm.kpi.help.shared') : t('crm.kpi.help.same')" :ui="{ content: 'max-w-3xl' }">
        <template #body>
          <div class="space-y-4">
            <div class="grid grid-cols-3 gap-3">
              <UFormField :label="t('crm.kpi.measure')" class="col-span-2"><USelect v-model="metricKey" :items="metricItems" class="w-full" /></UFormField>
              <UFormField :label="t('crm.kpi.year')"><USelect v-model="goalYear" :items="yearItems" class="w-full" /></UFormField>
            </div>
            <div class="overflow-x-auto">
              <table class="w-full min-w-[560px] text-sm">
                <thead class="text-xs text-muted">
                  <tr>
                    <th class="p-2 text-start">{{ unitOf(metric.key) }}</th>
                    <th v-for="q in 4" :key="q" class="p-2 text-start">{{ t("crm.kpi.quarterN", { n: q }) }}</th>
                    <th class="p-2 text-start">{{ t("crm.kpi.yearTotal") }}</th>
                  </tr>
                </thead>
                <tbody class="divide-y divide-default">
                  <tr class="bg-elevated/60">
                    <td class="p-2 font-semibold">{{ metric.shared ? t("crm.kpi.companyRow") : t("crm.kpi.everyoneRow") }}</td>
                    <td v-for="(_, i) in 4" :key="i" class="p-1.5"><UInput v-model="top[i]" type="number" inputmode="decimal" size="sm" class="w-28" /></td>
                    <td class="p-2 font-medium">{{ metric.adds && yearOf(top) ? fmtN(yearOf(top)) : "" }}</td>
                  </tr>
                  <tr v-for="p in people" :key="p.id">
                    <td class="p-2">
                      <div class="flex items-center gap-1">
                        <span>{{ p.name }}</span>
                        <UButton v-if="hasOwn(p.id)" size="xs" color="neutral" variant="link" icon="i-lucide-rotate-ccw" :title="t('crm.kpi.resetPerson')" @click="resetPerson(p.id)" />
                      </div>
                    </td>
                    <td v-for="(_, i) in 4" :key="i" class="p-1.5">
                      <UInput
                        :model-value="own[p.id]?.[i] ?? ''"
                        type="number" inputmode="decimal" size="sm" class="w-28"
                        :placeholder="fmtN(effective(p.id, i))"
                        :color="num(own[p.id]?.[i]) !== null ? 'primary' : 'neutral'"
                        @update:model-value="setOwn(p.id, i, String($event ?? ''))"
                      />
                    </td>
                    <td class="p-2 text-muted">{{ metric.adds ? fmtN([0, 1, 2, 3].reduce((a, q) => a + (effective(p.id, q) ?? 0), 0) || null) : "" }}</td>
                  </tr>
                </tbody>
                <tfoot v-if="metric.shared" class="text-xs text-muted">
                  <tr>
                    <td class="p-2">{{ t("crm.kpi.allocated") }}</td>
                    <td v-for="(_, i) in 4" :key="i" class="p-2" :class="num(top[i]) !== null && Math.round(allocated(i)) !== Math.round(num(top[i])!) ? 'text-warning' : ''">{{ fmtN(allocated(i)) }}</td>
                    <td></td>
                  </tr>
                </tfoot>
              </table>
            </div>
          </div>
        </template>
        <template #footer><UButton :label="t('common.save')" :loading="saving" @click="saveTargets" /></template>
      </UModal>

      <UModal v-model:open="hygOpen" :title="hygUser?.full_name" :description="t('crm.kpi.hygiene.detailsHelp')" :ui="{ content: 'max-w-3xl' }">
        <template #body>
          <div v-if="hygLoading" class="flex justify-center py-8"><UIcon name="i-lucide-loader-2" class="size-5 animate-spin text-muted" /></div>
          <div v-else class="max-h-[60vh] overflow-y-auto">
            <table class="w-full text-sm">
              <tbody class="divide-y divide-default">
                <tr v-for="d in hygDeals" :key="d.deal_id">
                  <td class="p-2">
                    <NuxtLink :to="`/crm/deals/${d.deal_id}`" class="font-medium hover:underline">{{ d.title || d.party || "—" }}</NuxtLink>
                    <div class="text-xs text-muted">{{ d.party }} · {{ d.stage }}</div>
                  </td>
                  <td class="p-2"><UBadge :color="d.issue === 'overdue' || d.issue === 'no_next' ? 'error' : 'warning'" variant="subtle" :label="t(`crm.kpi.hygiene.issue.${d.issue}`)" /></td>
                  <td class="p-2 text-muted">{{ d.issue === 'overdue' || d.issue === 'stale' ? t("crm.kpi.hygiene.days", { n: d.days ?? 0 }) : "" }}</td>
                </tr>
              </tbody>
            </table>
          </div>
        </template>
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
