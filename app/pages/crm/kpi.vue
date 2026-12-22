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

// one KPI of one person: what he did, the target, and how far he is (ratio 1 = on target; for "lower is better" ones the target over the actual)
interface Cell { key: string; value: string; target: string; tone: Tone; sub: string; a: number | null; tg: number | null; ratio: number | null }
function mk(c: { key: string; value: string; target: string; tone: Tone; sub: string }, a: number | null, tg: number | null, higher = true): Cell {
  let ratio: number | null = null;
  if (a !== null && tg !== null && tg > 0) ratio = higher ? a / tg : a > 0 ? tg / a : 1;
  return { ...c, a, tg, ratio };
}

// a count KPI: the total of the period against its share of the quarter's target, or the average per unit.
// A "daily" target (new customers per day) is turned into the quarter's by its working days.
function countCell(uid: string, type: GoalType, key: string, targetKey: string, actual: number, sub = "", opts: { daily?: boolean; money?: boolean } = {}): Cell {
  const raw = tgtFor(uid, type, targetKey);
  const quarterTarget = raw === null ? null : opts.daily ? raw * quarterUnits.value.day : raw;
  const show = (n: number | null) => (n === null ? "—" : opts.money ? money(Math.round(n)) : fmt(n));
  if (unit.value === "total") {
    const target = quarterTarget === null ? null : Math.round(quarterTarget * periodShare.value * 10) / 10;
    return mk({ key, value: show(actual), target: show(target), tone: tone(actual, target), sub }, actual, target);
  }
  const u = unit.value;
  const avg = Math.round((actual / elapsedUnits.value[u]) * 10) / 10;
  const targetAvg = quarterTarget === null ? null : Math.round((quarterTarget / quarterUnits.value[u]) * 10) / 10;
  return mk({ key, value: show(avg), target: show(targetAvg), tone: tone(avg, targetAvg), sub }, avg, targetAvg);
}

// the average of how far each KPI is from its target (a KPI past its target counts up to 150%)
const overall = (cells: Cell[]) => {
  const r = cells.map((c) => c.ratio).filter((x): x is number => x !== null);
  return r.length ? Math.round((r.reduce((a, b) => a + Math.min(b, 1.5), 0) / r.length) * 100) : null;
};

const teleRows = computed(() =>
  (data.value?.tele ?? []).map((r) => {
    const tgt = (k: string) => tgtFor(r.user_id, "telesales", k);
    const accept = pct(r.accepted, r.handoffs);
    const progress = pct(r.progressed, r.accepted);
    const cells: Cell[] = [
      countCell(r.user_id, "telesales", "calls", "tele_calls", r.calls),
      countCell(r.user_id, "telesales", "handoffs", "tele_handoffs", r.handoffs),
      mk({ key: "acceptance", value: fmt(accept, "%"), target: fmt(tgt("tele_acceptance"), "%"), tone: tone(accept, tgt("tele_acceptance")), sub: t("crm.kpi.acceptSub", { a: r.accepted, rj: r.rejected, p: r.pending }) }, accept, tgt("tele_acceptance")),
      mk({ key: "quality", value: fmt(r.quality_avg), target: fmt(tgt("tele_quality")), tone: tone(r.quality_avg, tgt("tele_quality")), sub: t("crm.kpi.qualitySub", { n: r.quality_n }) }, r.quality_avg, tgt("tele_quality")),
      mk({ key: "progression", value: fmt(progress, "%"), target: fmt(tgt("tele_progression"), "%"), tone: tone(progress, tgt("tele_progression")), sub: t("crm.kpi.progressSub", { a: r.progressed, b: r.accepted }) }, progress, tgt("tele_progression")),
    ];
    return { r, cells, score: overall(cells) };
  }),
);
const salesRows = computed(() =>
  (data.value?.sales ?? []).map((r) => {
    const tgt = (k: string) => tgtFor(r.user_id, "seller", k);
    const within = pct(r.within_target, r.received);
    const close = pct(r.won, r.quotes);
    const hours = r.avg_hours === null ? null : Number(r.avg_hours);
    const cells: Cell[] = [
      mk({ key: "firstContact", value: hours === null ? "—" : `${fmt(hours)} ${t("crm.kpi.hours")}`, target: `${fmt(tgt("sales_first_contact_hours"))} ${t("crm.kpi.hours")}`, tone: tone(hours, tgt("sales_first_contact_hours"), false), sub: t("crm.kpi.firstSub", { w: within ?? 0, n: r.received }) }, hours, tgt("sales_first_contact_hours"), false),
      countCell(r.user_id, "seller", "newCustomers", "sales_new_per_day", r.new_customers, "", { daily: true }),
      countCell(r.user_id, "seller", "meetings", "sales_meetings", r.meetings),
      countCell(r.user_id, "seller", "quotes", "sales_quotes", r.quotes),
      countCell(r.user_id, "seller", "salesValue", "sales_value", Number(r.contract_value), t("crm.kpi.dealsSub", { n: r.won }), { money: true }),
      mk({ key: "closeRate", value: fmt(close, "%"), target: fmt(tgt("sales_close_rate"), "%"), tone: tone(close, tgt("sales_close_rate")), sub: "" }, close, tgt("sales_close_rate")),
    ];
    return { r, cells, score: overall(cells) };
  }),
);
const toneClass: Record<Tone, string> = { success: "text-success", error: "text-error", neutral: "text-highlighted" };

const barClass: Record<Tone, string> = { success: "bg-success", error: "bg-error", neutral: "bg-primary" };
const ringTone = (score: number | null) => (score === null ? "neutral" : score >= 100 ? "success" : score >= 70 ? "warning" : "error");

// where the period stands: how much of it has passed (a tick on the bars: being at the tick means being on pace)
const elapsed = computed(() => Math.min(1, Math.max(0, (Date.now() - range.value.from.getTime()) / (range.value.to.getTime() - range.value.from.getTime()))));
const dmy = new Intl.DateTimeFormat("en-GB", { day: "2-digit", month: "2-digit", year: "2-digit" });
const rangeLabel = computed(() => `${dmy.format(range.value.from)} – ${dmy.format(new Date(range.value.to.getTime() - 1))}`);

const sortBy = ref<"perf" | "name">("perf");
const sortItems = computed(() => [{ label: t("crm.kpi.sortPerf"), value: "perf" }, { label: t("crm.kpi.sortName"), value: "name" }]);
function ordered<T extends { r: { full_name: string }; score: number | null }>(rows: T[]): T[] {
  return [...rows].sort((a, b) => (sortBy.value === "name" ? a.r.full_name.localeCompare(b.r.full_name) : (b.score ?? -1) - (a.score ?? -1)));
}
type Shown = { r: { user_id: string; full_name: string }; cells: Cell[]; score: number | null };
const shownRows = computed<Shown[]>(() => ordered<Shown>((tab.value === "tele" ? teleRows.value : salesRows.value) as Shown[]));
const isMe = (uid: string) => uid === me.value?.sub;

// the team at a glance: the sum of what everyone did against the sum of their targets
interface Summary { key: string; value: string; target: string; ratio: number | null; tone: Tone; sub?: string }
function sumItem(rows: { cells: Cell[] }[], key: string, opts: { money?: boolean } = {}): Summary {
  let a = 0;
  let tg: number | null = null;
  for (const r of rows) {
    const c = r.cells.find((x) => x.key === key);
    if (!c) continue;
    a += c.a ?? 0;
    if (c.tg !== null) tg = (tg ?? 0) + c.tg;
  }
  const show = (n: number | null) => (n === null ? "—" : opts.money ? money(Math.round(n)) : fmt(n));
  return { key, value: show(a), target: show(tg), ratio: tg ? a / tg : null, tone: tone(a, tg) };
}
function rateItem(key: string, num: number, den: number, targets: (number | null)[], suffix = "%"): Summary {
  const v = den > 0 ? Math.round((num / den) * 100) : null;
  const known = targets.filter((x): x is number => x !== null);
  const tg = known.length ? Math.round((known.reduce((a, b) => a + b, 0) / known.length) * 10) / 10 : null;
  return { key, value: fmt(v, suffix), target: fmt(tg, suffix), ratio: v !== null && tg ? v / tg : null, tone: tone(v, tg) };
}
const summary = computed<Summary[]>(() => {
  if (tab.value === "tele") {
    const rows = teleRows.value;
    const d = data.value?.tele ?? [];
    const q = d.reduce((a, r) => a + (r.quality_avg ?? 0) * r.quality_n, 0);
    const qn = d.reduce((a, r) => a + r.quality_n, 0);
    const qTargets = rows.map((x) => x.cells.find((c) => c.key === "quality")!.tg);
    const qv = qn ? Math.round((q / qn) * 10) / 10 : null;
    const qt = qTargets.filter((x): x is number => x !== null);
    const qtg = qt.length ? qt.reduce((a, b) => a + b, 0) / qt.length : null;
    return [
      sumItem(rows, "calls"),
      sumItem(rows, "handoffs"),
      rateItem("acceptance", d.reduce((a, r) => a + r.accepted, 0), d.reduce((a, r) => a + r.handoffs, 0), rows.map((x) => x.cells.find((c) => c.key === "acceptance")!.tg)),
      { key: "quality", value: fmt(qv), target: fmt(qtg), ratio: qv !== null && qtg ? qv / qtg : null, tone: tone(qv, qtg) },
    ];
  }
  const rows = salesRows.value;
  const d = data.value?.sales ?? [];
  return [
    sumItem(rows, "salesValue", { money: true }),
    sumItem(rows, "quotes"),
    sumItem(rows, "meetings"),
    sumItem(rows, "newCustomers"),
    rateItem("closeRate", d.reduce((a, r) => a + r.won, 0), d.reduce((a, r) => a + r.quotes, 0), rows.map((x) => x.cells.find((c) => c.key === "closeRate")!.tg)),
  ];
});
const summaryIcon: Record<string, string> = { calls: "i-lucide-phone", handoffs: "i-lucide-send", acceptance: "i-lucide-check-check", quality: "i-lucide-star", salesValue: "i-lucide-banknote", quotes: "i-lucide-file-text", meetings: "i-lucide-calendar-check", newCustomers: "i-lucide-user-plus", closeRate: "i-lucide-target" };

// --- CRM hygiene: how well each seller keeps his open deals up to date ---
interface HygieneRow {
  user_id: string; full_name: string; open_deals: number; no_next: number; overdue: number; stale: number;
  no_value: number; clean: number; untouched_leads: number; open_value: number;
}
interface HygieneDeal { deal_id: string; title: string | null; party: string | null; stage: string; issue: string; days: number | null; value: number | null }
const { data: hygiene, status: hygStatus } = useAsyncData("kpi-hygiene", async () => ((await rpc("kpi_hygiene")).data ?? []) as HygieneRow[], { lazy: true });
const score = (r: HygieneRow) => (r.open_deals ? Math.round((r.clean / r.open_deals) * 100) : null);
const scoreColor = (v: number | null) => (v === null ? "neutral" : v >= 70 ? "success" : v >= 40 ? "warning" : "error");
const hygTotals = computed(() => {
  const rows = hygiene.value ?? [];
  const sum = (k: keyof HygieneRow) => rows.reduce((n, r) => n + Number(r[k] ?? 0), 0);
  const open = sum("open_deals");
  return { open, clean: sum("clean"), noNext: sum("no_next"), overdue: sum("overdue"), stale: sum("stale"), score: open ? Math.round((sum("clean") / open) * 100) : null };
});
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
      <div class="space-y-5">
        <!-- the page's controls: what to look at, for which period -->
        <div class="flex flex-wrap items-center justify-between gap-3">
          <UTabs v-model="tab" :items="[{ label: t('crm.kpi.tele'), value: 'tele', icon: 'i-lucide-headset' }, { label: t('crm.kpi.sales'), value: 'sales', icon: 'i-lucide-banknote' }, { label: t('crm.kpi.hygiene.tab'), value: 'hygiene', icon: 'i-lucide-sparkles' }]" :content="false" />
          <div v-if="tab !== 'hygiene'" class="flex flex-wrap items-center gap-2">
            <USelect v-model="period" :items="periodItems" class="w-40" />
            <USelect v-model="unit" :items="unitItems" class="w-40" />
            <USelect v-model="sortBy" :items="sortItems" class="w-40" />
          </div>
        </div>
        <p v-if="tab !== 'hygiene'" class="flex flex-wrap items-center gap-x-3 gap-y-1 text-xs text-muted">
          <span class="inline-flex items-center gap-1"><UIcon name="i-lucide-calendar-range" class="size-3.5" /><bdi dir="ltr">{{ rangeLabel }}</bdi></span>
          <span v-if="elapsed < 1">{{ t("crm.kpi.elapsed", { n: Math.round(elapsed * 100) }) }}</span>
          <span class="inline-flex items-center gap-1"><span class="inline-block h-3 w-0.5 bg-inverted/70" />{{ t("crm.kpi.paceHint") }}</span>
        </p>

        <!-- CRM hygiene -->
        <template v-if="tab === 'hygiene'">
          <div v-if="hygStatus === 'pending'" class="flex justify-center py-10"><UIcon name="i-lucide-loader-2" class="size-6 animate-spin text-muted" /></div>
          <p v-else-if="!hygiene?.length" class="py-10 text-center text-muted">{{ t("crm.kpi.empty") }}</p>
          <template v-else>
            <div class="grid grid-cols-2 gap-4 lg:grid-cols-4">
              <KStatsCard :title="t('crm.kpi.hygiene.teamScore')" :value="hygTotals.score === null ? '—' : `${hygTotals.score}%`" icon="i-lucide-sparkles" :tone="hygTotals.score === null ? 'default' : hygTotals.score >= 70 ? 'success' : hygTotals.score >= 40 ? 'warning' : 'error'" />
              <KStatsCard :title="t('crm.kpi.hygiene.open')" :value="fmt(hygTotals.open)" icon="i-lucide-handshake" />
              <KStatsCard :title="t('crm.kpi.hygiene.noNext')" :value="fmt(hygTotals.noNext)" icon="i-lucide-calendar-x" :tone="hygTotals.noNext ? 'error' : 'success'" />
              <KStatsCard :title="t('crm.kpi.hygiene.overdue')" :value="fmt(hygTotals.overdue)" icon="i-lucide-alarm-clock" :tone="hygTotals.overdue ? 'error' : 'success'" />
            </div>
            <div class="overflow-x-auto rounded-lg border border-default">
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
                  <tr v-for="r in [...hygiene].sort((a, b) => (score(a) ?? 101) - (score(b) ?? 101))" :key="r.user_id" :class="isMe(r.user_id) ? 'bg-primary/5' : ''">
                    <td class="p-3 font-medium">{{ r.full_name }} <KBadge v-if="isMe(r.user_id)" tone="primary" :label="t('crm.kpi.you')" /></td>
                    <td class="min-w-36 p-3">
                      <template v-if="score(r) !== null">
                        <div class="flex items-center gap-2">
                          <span class="w-10 font-semibold" :class="{ success: 'text-success', warning: 'text-warning', error: 'text-error', neutral: '' }[scoreColor(score(r))]">{{ score(r) }}%</span>
                          <div class="h-1.5 w-20 overflow-hidden rounded-full bg-elevated"><div class="h-full rounded-full" :class="{ success: 'bg-success', warning: 'bg-warning', error: 'bg-error', neutral: 'bg-primary' }[scoreColor(score(r))]" :style="{ width: `${score(r)}%` }" /></div>
                        </div>
                      </template>
                      <span v-else class="text-muted">—</span>
                    </td>
                    <td class="p-3">{{ fmt(r.open_deals) }}<div v-if="r.open_value" class="text-xs text-muted">{{ money(Math.round(Number(r.open_value))) }}</div></td>
                    <td class="p-3" :class="r.no_next ? 'font-medium text-error' : 'text-muted'">{{ fmt(r.no_next) }}</td>
                    <td class="p-3" :class="r.overdue ? 'font-medium text-error' : 'text-muted'">{{ fmt(r.overdue) }}</td>
                    <td class="p-3" :class="r.stale ? 'font-medium text-warning' : 'text-muted'">{{ fmt(r.stale) }}</td>
                    <td class="p-3 text-muted">{{ fmt(r.no_value) }}</td>
                    <td class="p-3" :class="r.untouched_leads ? 'font-medium text-warning' : 'text-muted'">{{ fmt(r.untouched_leads) }}</td>
                    <td class="p-3"><UButton size="xs" color="neutral" variant="outline" :label="t('crm.kpi.hygiene.details')" :disabled="!r.open_deals" @click="showHygiene(r)" /></td>
                  </tr>
                </tbody>
              </table>
            </div>
            <p class="text-xs text-muted">{{ t("crm.kpi.hygiene.note") }}</p>
          </template>
        </template>

        <div v-if="tab !== 'hygiene' && status === 'pending'" class="flex justify-center py-10"><UIcon name="i-lucide-loader-2" class="size-6 animate-spin text-muted" /></div>

        <template v-else-if="tab !== 'hygiene'">
          <p v-if="!shownRows.length" class="py-10 text-center text-muted">{{ t("crm.kpi.empty") }}</p>

          <template v-else>
            <!-- the team at a glance -->
            <div class="grid grid-cols-2 gap-4 lg:grid-cols-4 xl:grid-cols-5">
              <UPageCard v-for="c in summary" :key="c.key" class="kords-card" :ui="{ container: 'gap-y-2 p-4 sm:p-4' }">
                <div class="flex items-center gap-2 text-xs text-muted"><UIcon :name="summaryIcon[c.key] ?? 'i-lucide-gauge'" class="size-4" />{{ t(`crm.kpi.cols.${c.key}`) }}</div>
                <div class="text-2xl font-bold" :class="toneClass[c.tone]">{{ c.value }}</div>
                <div class="relative h-1.5 w-full overflow-hidden rounded-full bg-elevated">
                  <div class="h-full rounded-full" :class="barClass[c.tone]" :style="{ width: `${Math.min(100, (c.ratio ?? 0) * 100)}%` }" />
                  <span v-if="unit === 'total' && elapsed < 1 && c.ratio !== null" class="absolute inset-y-0 w-0.5 bg-inverted/70" :style="{ insetInlineStart: `${elapsed * 100}%` }" />
                </div>
                <div class="flex justify-between text-xs text-muted"><span>{{ t("crm.kpi.target") }}: {{ c.target }}</span><span v-if="c.ratio !== null">{{ Math.round(c.ratio * 100) }}%</span></div>
              </UPageCard>
            </div>

            <!-- every person against their targets -->
            <div class="overflow-x-auto rounded-lg border border-default">
              <table class="w-full min-w-[760px] text-sm">
                <thead class="bg-elevated/60 text-start text-xs text-muted">
                  <tr>
                    <th class="p-3 text-start">{{ t("crm.kpi.person") }}</th>
                    <th v-for="c in shownRows[0]!.cells" :key="c.key" class="p-3 text-start">{{ t(`crm.kpi.cols.${c.key}`) }}</th>
                    <th v-if="tab === 'tele' && canScore" class="p-3" />
                  </tr>
                </thead>
                <tbody class="divide-y divide-default">
                  <tr v-for="(row, i) in shownRows" :key="row.r.user_id" :class="isMe(row.r.user_id) ? 'bg-primary/5' : ''">
                    <td class="min-w-44 p-3 align-top">
                      <div class="flex items-center gap-2">
                        <span class="flex size-6 shrink-0 items-center justify-center rounded-full text-xs font-bold" :class="sortBy === 'perf' && i < 3 && row.score !== null ? 'bg-warning/15 text-warning' : 'bg-elevated text-muted'">{{ i + 1 }}</span>
                        <span class="font-medium">{{ row.r.full_name }}</span>
                        <KBadge v-if="isMe(row.r.user_id)" tone="primary" :label="t('crm.kpi.you')" />
                      </div>
                      <div v-if="row.score !== null" class="mt-1 text-xs" :class="{ success: 'text-success', warning: 'text-warning', error: 'text-error', neutral: 'text-muted' }[ringTone(row.score)]">{{ t("crm.kpi.overall", { n: row.score }) }}</div>
                    </td>
                    <td v-for="c in row.cells" :key="c.key" class="min-w-32 p-3 align-top">
                      <div class="text-lg font-semibold leading-tight" :class="toneClass[c.tone]">{{ c.value }}</div>
                      <div class="relative mt-1 h-1.5 w-full overflow-hidden rounded-full bg-elevated">
                        <div class="h-full rounded-full" :class="barClass[c.tone]" :style="{ width: `${Math.min(100, (c.ratio ?? 0) * 100)}%` }" />
                        <span v-if="unit === 'total' && elapsed < 1 && c.ratio !== null && c.key !== 'firstContact'" class="absolute inset-y-0 w-0.5 bg-inverted/70" :style="{ insetInlineStart: `${elapsed * 100}%` }" />
                      </div>
                      <div class="mt-1 text-xs text-muted">{{ t("crm.kpi.target") }}: {{ c.target }}<span v-if="c.ratio !== null"> · {{ Math.round(c.ratio * 100) }}%</span></div>
                      <div v-if="c.sub" class="text-xs text-muted">{{ c.sub }}</div>
                    </td>
                    <td v-if="tab === 'tele' && canScore" class="p-3 align-top">
                      <UButton size="xs" color="neutral" variant="outline" icon="i-lucide-clipboard-check" :label="t('crm.kpi.addScore')" @click="openScore(row.r as unknown as TeleRow)" />
                    </td>
                  </tr>
                </tbody>
              </table>
            </div>

            <p class="text-xs text-muted">{{ t(tab === "tele" ? "crm.kpi.noteTele" : "crm.kpi.noteSales") }}</p>
          </template>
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
