<script setup lang="ts">
definePageMeta({ layout: "dashboard" });

const supabase = useSupabaseClient();
const { hasAnyModulePermission, hasPermission, loaded, load } = usePermissions();
const { t } = useI18n();

// This page isn't gated by a single crmPermission meta (it's open to
// anyone with access to any CRM resource), so the global middleware never
// triggers usePermissions().load() for it — load explicitly, same as
// crm/index.vue.
if (!loaded.value) await load();

const canLeads = computed(() => hasPermission("crm_leads", "view"));
const canDeals = computed(() => hasAnyModulePermission("crm_deals"));
const canCustomers = computed(() => hasAnyModulePermission("crm_customers"));
const canQuotes = computed(() => hasAnyModulePermission("crm_quotes"));
const canVisits = computed(() => hasAnyModulePermission("crm_visits"));
const canOffers = computed(() => hasAnyModulePermission("crm_offers"));
const hasAnyAccess = computed(
  () => canLeads.value || canDeals.value || canCustomers.value || canQuotes.value || canVisits.value || canOffers.value,
);

// --- Date range (scopes every count below to created_at within it) ---
// the date as the person's own calendar has it (toISOString would give the day in UTC: the first of the month came out as the last day of the one before)
function isoDate(d: Date) {
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
}
function rangeStartIso(d: string) {
  return new Date(`${d}T00:00:00`).toISOString();
}
function rangeEndIso(d: string) {
  return new Date(`${d}T23:59:59.999`).toISOString();
}

const monthAgo = new Date();
monthAgo.setDate(monthAgo.getDate() - 30);
const fromDate = ref(isoDate(monthAgo));
const toDate = ref(isoDate(new Date()));

function setPreset(preset: "7d" | "30d" | "month" | "all") {
  const now = new Date();
  if (preset === "all") {
    fromDate.value = "2000-01-01";
    toDate.value = isoDate(now);
    return;
  }
  if (preset === "month") {
    fromDate.value = isoDate(new Date(now.getFullYear(), now.getMonth(), 1));
    toDate.value = isoDate(now);
    return;
  }
  const days = preset === "7d" ? 7 : 30;
  const start = new Date();
  start.setDate(start.getDate() - days);
  fromDate.value = isoDate(start);
  toDate.value = isoDate(now);
}

// --- Data (RLS scopes every query to what the current user can see —
// including team visibility, same as everywhere else in the app) ---
interface LeadRow {
  id: string;
  lead_type: "individual" | "company";
}
interface DealRow {
  id: string;
  stage_id: string;
  pipeline_id: string;
  assigned_to: string | null;
}
interface Profile {
  id: string;
  full_name: string | null;
  email: string;
  team_id: string | null;
}
interface Team {
  id: string;
  name: string;
}
interface Stage {
  id: string;
  name: string;
  pipeline_id: string;
  sort_order: number;
}
interface Pipeline {
  id: string;
  name: string;
  sort_order: number;
}

const __ad1 = useAsyncData<LeadRow[]>(
  "dashboard-leads",
  async () => {
    if (!canLeads.value) return [];
    // read in pages: the API gives at most 1000 rows per request
    return fetchAll<any>((from, to) => supabase
      .from("leads")
      .select("id, lead_type")
      .gte("created_at", rangeStartIso(fromDate.value))
      .lte("created_at", rangeEndIso(toDate.value)).order("id").range(from, to) as never);
  },
  { watch: [fromDate, toDate] },
);
const { data: leadsData, status: leadsStatus } = __ad1;

const __ad2 = useAsyncData<DealRow[]>(
  "dashboard-deals",
  async () => {
    if (!canDeals.value) return [];
    // read in pages: the API gives at most 1000 rows per request
    return fetchAll<any>((from, to) => supabase
      .from("deals")
      .select("id, stage_id, pipeline_id, assigned_to")
      .gte("created_at", rangeStartIso(fromDate.value))
      .lte("created_at", rangeEndIso(toDate.value)).order("id").range(from, to) as never);
  },
  { watch: [fromDate, toDate] },
);
const { data: dealsData, status: dealsStatus } = __ad2;

const __ad3 = useAsyncData<number>(
  "dashboard-customers-count",
  async () => {
    if (!canCustomers.value) return 0;
    const { count, error } = await supabase
      .from("customers")
      .select("id", { count: "exact", head: true })
      .gte("created_at", rangeStartIso(fromDate.value))
      .lte("created_at", rangeEndIso(toDate.value));
    if (error) throw error;
    return count ?? 0;
  },
  { watch: [fromDate, toDate] },
);
const { data: customersCount } = __ad3;

const __ad4 = useAsyncData<number>(
  "dashboard-quotes-count",
  async () => {
    if (!canQuotes.value) return 0;
    const { count, error } = await supabase
      .from("quotes")
      .select("id", { count: "exact", head: true })
      .gte("created_at", rangeStartIso(fromDate.value))
      .lte("created_at", rangeEndIso(toDate.value));
    if (error) throw error;
    return count ?? 0;
  },
  { watch: [fromDate, toDate] },
);
const { data: quotesCount } = __ad4;

// Reference data — not date-filtered, just used to label the breakdowns.
const __ad5 = useAsyncData<Pipeline[]>("dashboard-pipelines", async () => {
  if (!canDeals.value) return [];
  const { data, error } = await supabase.from("pipelines").select("id, name, sort_order").order("sort_order");
  if (error) throw error;
  return data ?? [];
});
const { data: pipelines } = __ad5;
const __ad6 = useAsyncData<Stage[]>("dashboard-stages", async () => {
  if (!canDeals.value) return [];
  const { data, error } = await supabase
    .from("pipeline_stages")
    .select("id, name, pipeline_id, sort_order")
    .order("sort_order");
  if (error) throw error;
  return data ?? [];
});
const { data: stages } = __ad6;
const __ad7 = useAsyncData<Profile[]>("dashboard-profiles", async () => {
  if (!canDeals.value && !canCustomers.value) return [];
  const { data, error } = await supabase
    .from("profiles")
    .select("id, full_name, email, team_id")
    .eq("is_active", true);
  if (error) throw error;
  return data ?? [];
});
const { data: profiles } = __ad7;
const __ad8 = useAsyncData<Team[]>("dashboard-teams", async () => {
  if (!canDeals.value && !canCustomers.value) return [];
  const { data, error } = await supabase.from("teams").select("id, name");
  if (error) throw error;
  return data ?? [];
});
const { data: teams } = __ad8;

// Sales volume: the value of the contracts made in the period (by the contract's own date, else when it was made).
// A contract's value is its own, else its deal's.
interface ContractRow {
  id: string;
  signed_on: string | null;
  created_at: string;
  value: number | null;
  sales_person_id: string | null;
  deal: { value: number | null; assigned_to: string | null } | null;
  products: { sales_person_id: string | null }[] | null;
}
const __ad9 = useAsyncData<ContractRow[]>(
  "dashboard-contracts",
  async () => {
    if (!canCustomers.value) return [];
    const a = fromDate.value;
    const b = toDate.value;
    return fetchAll<ContractRow>((from, to) =>
      supabase
        .from("contracts")
        .select("id, signed_on, created_at, value, sales_person_id, deal:deals(value, assigned_to), products:customer_products(sales_person_id)")
        .or(`and(signed_on.gte.${a},signed_on.lte.${b}),and(signed_on.is.null,created_at.gte.${rangeStartIso(a)},created_at.lte.${rangeEndIso(b)})`)
        .order("id")
        .range(from, to) as never,
    );
  },
  { watch: [fromDate, toDate] },
);
const { data: contractsData } = __ad9;

// --- "Needs attention": overdue tasks, visits (مأموريات), price offers. Tasks and visits are what is open NOW; offers follow the period. ---
const sb = supabase as any;
const user = useSupabaseUser();
const me = computed(() => user.value?.sub as string | undefined);
const { isAdmin } = usePermissions();
const { visitSubject, kindLabel, kindIcon, formatDate, timeRange, loadDeals, loadTypes } = useVisits();

// tasks: the person's own (those who may see everyone's can switch)
const canAllTasks = computed(() => isAdmin.value || hasPermission("tasks", "view_all"));
const taskScope = ref<"mine" | "all">("mine");
interface TaskRow {
  id: string;
  title: string;
  priority: "low" | "medium" | "high" | "urgent";
  deadline: string;
  assigned_to: string;
}
const __ad10 = useAsyncData<TaskRow[]>(
  "dashboard-tasks",
  async () => {
    const endOfToday = new Date();
    endOfToday.setHours(23, 59, 59, 999);
    let q = sb.from("tasks").select("id, title, priority, deadline, assigned_to").neq("status", "done").not("deadline", "is", null).lte("deadline", endOfToday.toISOString()).order("deadline").limit(500);
    // those who may not see everyone's get only their own; the others get all of them and choose below
    if (!canAllTasks.value && me.value) q = q.eq("assigned_to", me.value);
    const { data, error } = await q;
    if (error) throw error;
    return (data ?? []) as TaskRow[];
  },
);
const { data: allTaskRows } = __ad10;
const taskRows = computed(() => (taskScope.value === "mine" && me.value ? (allTaskRows.value ?? []).filter((x) => x.assigned_to === me.value) : (allTaskRows.value ?? [])));
// per person: how many are late and how many are due today (always everyone's, for those who may see them)
const tasksTab = ref<"list" | "users">("list");
const tasksTabs = computed(() => [
  { label: t("crm.dashboard.tasksTabList"), value: "list" },
  { label: t("crm.dashboard.tasksTabUsers"), value: "users" },
]);
const tasksByUser = computed(() => {
  const m = new Map<string, { name: string; late: number; today: number }>();
  for (const x of allTaskRows.value ?? []) {
    let r = m.get(x.assigned_to);
    if (!r) m.set(x.assigned_to, (r = { name: profileLabel(x.assigned_to), late: 0, today: 0 }));
    if (new Date(x.deadline).getTime() < Date.now()) r.late++;
    else r.today++;
  }
  return [...m.values()].sort((a, b) => b.late - a.late || b.today - a.today);
});
const overdueTasks = computed(() => (taskRows.value ?? []).filter((x) => new Date(x.deadline).getTime() < Date.now()));
const todayTasks = computed(() => (taskRows.value ?? []).filter((x) => new Date(x.deadline).getTime() >= Date.now()));
const PRIORITY_RANK = { urgent: 0, high: 1, medium: 2, low: 3 } as const;
const priorityTone = { urgent: "error", high: "warning", medium: "primary", low: "neutral" } as const;
const taskList = computed(() => [...overdueTasks.value].sort((a, b) => PRIORITY_RANK[a.priority] - PRIORITY_RANK[b.priority] || a.deadline.localeCompare(b.deadline)).concat(todayTasks.value).slice(0, 6));
const overdueDays = (iso: string) => Math.max(1, Math.floor((Date.now() - new Date(iso).getTime()) / 86400000));

// visits: what is waiting for this person's decision, today's and the coming week's, and approved ones never closed
interface VisitRow {
  id: string;
  kind: string;
  deal_id: string | null;
  requested_by: string;
  visit_date: string;
  time_from: string;
  time_to: string;
  address: string;
  status: "pending_leader" | "pending_final" | "approved";
}
const todayIso = isoDate(new Date());
const weekIso = isoDate(new Date(Date.now() + 7 * 86400000));
const __ad11 = useAsyncData<{ visits: VisitRow[]; profiles: { id: string; team_id: string | null }[]; teams: { id: string; leader_id: string }[] }>(
  "dashboard-visits",
  async () => {
    if (!canVisits.value) return { visits: [], profiles: [], teams: [] };
    await Promise.all([loadDeals(), loadTypes()]);
    const [{ data: visits }, { data: profs }, { data: tms }] = await Promise.all([
      sb.from("field_visits").select("id, kind, deal_id, requested_by, visit_date, time_from, time_to, address, status").in("status", ["pending_leader", "pending_final", "approved"]).order("visit_date").order("time_from").limit(500),
      supabase.from("profiles").select("id, team_id"),
      supabase.from("teams").select("id, leader_id"),
    ]);
    return { visits: (visits ?? []) as VisitRow[], profiles: profs ?? [], teams: (tms ?? []) as { id: string; leader_id: string }[] };
  },
);
const { data: visitData } = __ad11;
const isFinalApprover = computed(() => isAdmin.value || hasPermission("crm_visits", "approve") || hasPermission("crm_visits", "view_all"));
function awaitsMe(v: VisitRow) {
  if (v.requested_by === me.value) return false;
  const leader = (() => {
    const teamId = visitData.value?.profiles.find((x) => x.id === v.requested_by)?.team_id;
    return visitData.value?.teams.find((x) => x.id === teamId)?.leader_id ?? null;
  })();
  return (v.status === "pending_leader" && (isAdmin.value || (!!leader && leader === me.value))) || (v.status === "pending_final" && isFinalApprover.value);
}
const visitsAwaiting = computed(() => (visitData.value?.visits ?? []).filter(awaitsMe));
const visitsToday = computed(() => (visitData.value?.visits ?? []).filter((v) => v.status === "approved" && v.visit_date === todayIso));
const visitsWeek = computed(() => (visitData.value?.visits ?? []).filter((v) => v.status === "approved" && v.visit_date > todayIso && v.visit_date <= weekIso));
const visitsUnclosed = computed(() => (visitData.value?.visits ?? []).filter((v) => v.status === "approved" && v.visit_date < todayIso));
// per person who asked for the visit: what is open (waiting for a decision, approved and not closed, today, within the week)
const visitsTab = ref<"list" | "users">("list");
const visitsTabs = computed(() => [
  { label: t("crm.dashboard.visitsTabList"), value: "list" },
  { label: t("crm.dashboard.visitsTabUsers"), value: "users" },
]);
const visitsByUser = computed(() => {
  const m = new Map<string, { name: string; awaiting: number; unclosed: number; soon: number; total: number }>();
  const row = (id: string | null) => {
    const k = id ?? "";
    let r = m.get(k);
    if (!r) m.set(k, (r = { name: id ? profileLabel(id) : t("common.unassigned"), awaiting: 0, unclosed: 0, soon: 0, total: 0 }));
    return r;
  };
  for (const v of visitData.value?.visits ?? []) {
    const r = row(v.requested_by);
    r.total++;
    if (v.status !== "approved") r.awaiting++;
    else if (v.visit_date < todayIso) r.unclosed++;
    else if (v.visit_date <= weekIso) r.soon++;
  }
  return [...m.values()].sort((a, b) => b.total - a.total);
});
const visitList = computed(() => [...visitsAwaiting.value.map((v) => ({ v, tag: "awaiting" as const })), ...[...visitsUnclosed.value].reverse().map((v) => ({ v, tag: "unclosed" as const })), ...visitsToday.value.map((v) => ({ v, tag: "today" as const })), ...visitsWeek.value.map((v) => ({ v, tag: "soon" as const }))].slice(0, 6));

// price offers made in the period (the latest revision of each offer counts once)
interface OfferRow {
  id: string;
  seq: number;
  revision: number;
  category: string;
  client_name: string;
  system_kwp: number;
  total: number;
  created_at: string;
}
const __ad12 = useAsyncData<OfferRow[]>(
  "dashboard-offers",
  async () => {
    if (!canOffers.value) return [];
    return fetchAll<OfferRow>((from, to) =>
      sb.from("solar_quotations").select("id, seq, revision, category, client_name, system_kwp, total, created_at").gte("created_at", rangeStartIso(fromDate.value)).lte("created_at", rangeEndIso(toDate.value)).order("id").range(from, to),
    );
  },
  { watch: [fromDate, toDate] },
);
const { data: offerRows } = __ad12;
const offersLatest = computed(() => {
  const m = new Map<number, OfferRow>();
  for (const o of offerRows.value ?? []) {
    const cur = m.get(o.seq);
    if (!cur || o.revision > cur.revision) m.set(o.seq, o);
  }
  return [...m.values()].sort((a, b) => b.created_at.localeCompare(a.created_at));
});
const offersValue = computed(() => offersLatest.value.reduce((n, o) => n + Number(o.total), 0));
const offerRef = (o: OfferRow) => solarRef(o.seq, o.revision, o.category);

// every price offer, from the system or filed by the technical office: a deal counts once, on the day of its first offer, for the agent of the deal
const __ad13 = useAsyncData<{ deal_id: string; at: string; seller: string | null; title: string | null; value: number | null }[]>("dashboard-offer-firsts", async () => {
  if (!canOffers.value) return [];
  const [made, filed] = await Promise.all([
    fetchAll<{ deal_id: string | null; created_at: string; total?: number; revision?: number }>((from, to) => sb.from("solar_quotations").select("deal_id, created_at, total, revision").order("id").range(from, to)),
    fetchAll<{ deal_id: string | null; created_at: string }>((from, to) => sb.from("deal_attachments").select("deal_id, created_at").eq("kind", "quote").order("id").range(from, to)),
  ]);
  // the value of an offer: the total of the system's latest revision for the deal, else the deal's own value (the files of the technical office carry none)
  const sysValue = new Map<string, { rev: number; total: number }>();
  for (const r of made) {
    if (!r.deal_id || r.total == null) continue;
    const cur = sysValue.get(r.deal_id);
    if (!cur || (r.revision ?? 0) > cur.rev) sysValue.set(r.deal_id, { rev: r.revision ?? 0, total: Number(r.total) });
  }
  const first = new Map<string, string>();
  for (const r of [...made, ...filed]) {
    if (!r.deal_id) continue;
    const cur = first.get(r.deal_id);
    if (!cur || r.created_at < cur) first.set(r.deal_id, r.created_at);
  }
  const ids = [...first.keys()];
  const seller = new Map<string, string | null>();
  const titles = new Map<string, string | null>();
  const dealValue = new Map<string, number | null>();
  for (let i = 0; i < ids.length; i += 150) {
    const { data } = await sb.from("deals").select("id, assigned_to, title, value").in("id", ids.slice(i, i + 150));
    for (const d of (data ?? []) as { id: string; assigned_to: string | null; title: string | null; value: number | null }[]) {
      dealValue.set(d.id, d.value != null && Number(d.value) > 0 ? Number(d.value) : null);
      seller.set(d.id, d.assigned_to);
      titles.set(d.id, d.title);
    }
  }
  return ids.map((id) => ({ deal_id: id, at: first.get(id)!, seller: seller.get(id) ?? null, title: titles.get(id) ?? null, value: sysValue.get(id)?.total ?? dealValue.get(id) ?? null }));
});
const { data: offerFirsts } = __ad13;
const offersInPeriod = computed(() => (offerFirsts.value ?? []).filter((x) => x.at >= rangeStartIso(fromDate.value) && x.at <= rangeEndIso(toDate.value)));
const offersBySeller = computed(() => {
  const m = new Map<string, { n: number; value: number }>();
  for (const x of offersInPeriod.value) {
    const r = m.get(x.seller ?? "") ?? { n: 0, value: 0 };
    r.n++;
    r.value += x.value ?? 0;
    m.set(x.seller ?? "", r);
  }
  return [...m.entries()].map(([id, r]) => ({ name: id ? profileLabel(id) : t("common.unassigned"), ...r })).sort((a, b) => b.n - a.n);
});
// by product: the deal's title is its products, joined by "،"; a deal with several counts under each
const offersByProduct = computed(() => {
  const m = new Map<string, { n: number; value: number }>();
  for (const x of offersInPeriod.value) {
    const names = [...new Set((x.title ?? "").split(/[،,]\s*/).map((n) => n.trim()).filter(Boolean))];
    for (const n of names.length ? names : [t("crm.dashboard.offersNoProduct")]) {
      const r = m.get(n) ?? { n: 0, value: 0 };
      r.n++;
      r.value += x.value ?? 0;
      m.set(n, r);
    }
  }
  return [...m.entries()].map(([name, r]) => ({ name, ...r })).sort((a, b) => b.n - a.n);
});
const offersByProductMax = computed(() => Math.max(1, ...offersByProduct.value.map((r) => r.n)));
const offersTab = ref<"seller" | "latest" | "product">("seller");
const offersTabs = computed(() => [
  { label: t("crm.dashboard.offersTabSeller"), value: "seller" },
  { label: t("crm.dashboard.offersTabLatest"), value: "latest" },
  { label: t("crm.dashboard.offersTabProduct"), value: "product" },
]);
const offersTotalValue = computed(() => offersInPeriod.value.reduce((n, x) => n + (x.value ?? 0), 0));
const offersNoValue = computed(() => offersInPeriod.value.filter((x) => x.value == null).length);
const offersBySellerMax = computed(() => Math.max(1, ...offersBySeller.value.map((r) => r.n)));

// the three attention cards: content from the top, long names shrink instead of spilling out
const attnUi = { container: "justify-start gap-y-3", wrapper: "w-full min-w-0", body: "w-full min-w-0" };

// the page's two groups of detail
const tab = ref<"sales" | "pipeline">(canCustomers.value ? "sales" : "pipeline");
const tabItems = computed(() => [
  ...(canCustomers.value ? [{ label: t("crm.dashboard.tabSales"), value: "sales", icon: "i-lucide-banknote" }] : []),
  ...(canLeads.value || canDeals.value ? [{ label: t("crm.dashboard.tabPipeline"), value: "pipeline", icon: "i-lucide-kanban" }] : []),
]);

// Load everything at once instead of one request after another.
await Promise.all([__ad1, __ad2, __ad3, __ad4, __ad5, __ad6, __ad7, __ad8, __ad9, __ad10, __ad11, __ad12, __ad13]);

const isLoading = computed(
  () => !loaded.value || leadsStatus.value === "pending" || dealsStatus.value === "pending",
);

// --- Aggregates (small datasets — aggregating client-side is simpler than
// a bespoke RPC per breakdown, and RLS already did the real filtering) ---
const leadsIndividualCount = computed(
  () => (leadsData.value ?? []).filter((l) => l.lead_type === "individual").length,
);
const leadsCompanyCount = computed(
  () => (leadsData.value ?? []).filter((l) => l.lead_type === "company").length,
);

function profileLabel(id: string | null) {
  if (!id) return t("common.unassigned");
  const p = profiles.value?.find((p) => p.id === id);
  return p?.full_name || p?.email || "?";
}
function teamName(id: string | null) {
  if (!id) return t("crm.dashboard.noTeam");
  return teams.value?.find((tm) => tm.id === id)?.name ?? "—";
}

// --- Sales volume (from contracts) ---
const { locale } = useI18n();
const money = (v: number) => formatReportMoney(v, t("common.currency"));
const contractValue = (c: ContractRow) => (c.value != null ? Number(c.value) : c.deal?.value != null ? Number(c.deal.value) : 0);
const salesTotal = computed(() => (contractsData.value ?? []).reduce((n, c) => n + contractValue(c), 0));
const salesCount = computed(() => contractsData.value?.length ?? 0);
const salesAverage = computed(() => (salesCount.value ? Math.round(salesTotal.value / salesCount.value) : 0));

interface SalesRow {
  label: string;
  value: number;
  count: number;
}
const monthFmt = computed(() => new Intl.DateTimeFormat(locale.value, { month: "long", year: "numeric" }));
const salesByMonth = computed<SalesRow[]>(() => {
  const m = new Map<string, SalesRow>();
  for (const c of contractsData.value ?? []) {
    const key = (c.signed_on ?? c.created_at).slice(0, 7);
    const row = m.get(key) ?? { label: key, value: 0, count: 0 };
    row.value += contractValue(c);
    row.count += 1;
    m.set(key, row);
  }
  return [...m.values()]
    .sort((a, b) => a.label.localeCompare(b.label))
    .map((r) => ({ ...r, label: monthFmt.value.format(new Date(`${r.label}-01T12:00:00`)) }));
});
const salesByMonthMax = computed(() => Math.max(1, ...salesByMonth.value.map((r) => r.value)));

// the salespeople recorded on a contract's products share its value; none recorded: its deal's agent; none: unassigned
function contractAgents(c: ContractRow): (string | null)[] {
  if (c.sales_person_id) return [c.sales_person_id];
  const ids = [...new Set((c.products ?? []).map((p) => p.sales_person_id).filter((x): x is string => !!x))];
  if (ids.length) return ids;
  return [c.deal?.assigned_to ?? null];
}
const salesByAgent = computed<(SalesRow & { share: number })[]>(() => {
  const m = new Map<string, SalesRow>();
  for (const c of contractsData.value ?? []) {
    const agents = contractAgents(c);
    for (const id of agents) {
      const key = id ?? "unassigned";
      const row = m.get(key) ?? { label: id ? profileLabel(id) : t("common.unassigned"), value: 0, count: 0 };
      row.value += contractValue(c) / agents.length;
      row.count += 1 / agents.length;
      m.set(key, row);
    }
  }
  return [...m.values()].sort((a, b) => b.value - a.value).map((r) => ({ ...r, share: salesTotal.value ? r.value / salesTotal.value : 0 }));
});
const salesByTeam = computed<(SalesRow & { share: number })[]>(() => {
  const m = new Map<string, SalesRow>();
  for (const c of contractsData.value ?? []) {
    const agents = contractAgents(c);
    for (const id of agents) {
      const teamId = id ? profiles.value?.find((p) => p.id === id)?.team_id ?? null : null;
      const key = teamId ?? "no-team";
      const row = m.get(key) ?? { label: teamId ? teamName(teamId) : t("crm.dashboard.noTeam"), value: 0, count: 0 };
      row.value += contractValue(c) / agents.length;
      row.count += 1 / agents.length;
      m.set(key, row);
    }
  }
  return [...m.values()].sort((a, b) => b.value - a.value).map((r) => ({ ...r, share: salesTotal.value ? r.value / salesTotal.value : 0 }));
});

interface StageCount {
  pipeline: string;
  stage: string;
  pipelineSort: number;
  stageSort: number;
  // Position within its own pipeline's stage order (0-based) — a stage is
  // ordinal, not nominal: swapping two stages changes the funnel's meaning,
  // so its color should encode "how far along", not just "which one".
  stageRank: number;
  count: number;
}
const dealsByStage = computed<StageCount[]>(() => {
  const counts = new Map<string, number>();
  for (const d of dealsData.value ?? []) {
    counts.set(d.stage_id, (counts.get(d.stage_id) ?? 0) + 1);
  }
  const rows: StageCount[] = [];
  for (const [stageId, count] of counts) {
    const stage = stages.value?.find((s) => s.id === stageId);
    const pipeline = pipelines.value?.find((p) => p.id === stage?.pipeline_id);
    const pipelineStages = (stages.value ?? [])
      .filter((s) => s.pipeline_id === stage?.pipeline_id)
      .sort((a, b) => a.sort_order - b.sort_order);
    rows.push({
      pipeline: pipeline?.name ?? "—",
      stage: stage?.name ?? "—",
      pipelineSort: pipeline?.sort_order ?? 0,
      stageSort: stage?.sort_order ?? 0,
      stageRank: Math.max(0, pipelineStages.findIndex((s) => s.id === stageId)),
      count,
    });
  }
  return rows.sort((a, b) => a.pipelineSort - b.pipelineSort || a.stageSort - b.stageSort);
});

const dealsByStageMax = computed(() => Math.max(1, ...dealsByStage.value.map((r) => r.count)));

// Ordinal ramp: one hue (the app's own brand primary), monotone lightness
// per stage position — light/dark pairs so each mode independently reads
// as a clear light->dark progression against its own surface.
const stageOrdinalSteps = [
  "bg-kords-primary-200 dark:bg-kords-primary-900",
  "bg-kords-primary-300 dark:bg-kords-primary-800",
  "bg-kords-primary-400 dark:bg-kords-primary-700",
  "bg-kords-primary-500 dark:bg-kords-primary-600",
  "bg-kords-primary-600 dark:bg-kords-primary-500",
  "bg-kords-primary-700 dark:bg-kords-primary-400",
  "bg-kords-primary-800 dark:bg-kords-primary-300",
  "bg-kords-primary-900 dark:bg-kords-primary-200",
  "bg-kords-primary-950 dark:bg-kords-primary-100",
];
function stageBarClass(rank: number) {
  return stageOrdinalSteps[Math.min(rank, stageOrdinalSteps.length - 1)];
}

interface AgentCount {
  agent: string;
  count: number;
}
const dealsByAgent = computed<AgentCount[]>(() => {
  const counts = new Map<string, number>();
  for (const d of dealsData.value ?? []) {
    const key = d.assigned_to ?? "unassigned";
    counts.set(key, (counts.get(key) ?? 0) + 1);
  }
  return [...counts.entries()]
    .map(([id, count]) => ({
      agent: id === "unassigned" ? t("common.unassigned") : profileLabel(id),
      count,
    }))
    .sort((a, b) => b.count - a.count);
});

interface TeamCount {
  team: string;
  count: number;
}
const dealsByTeam = computed<TeamCount[]>(() => {
  const counts = new Map<string, number>();
  for (const d of dealsData.value ?? []) {
    const profile = d.assigned_to ? profiles.value?.find((p) => p.id === d.assigned_to) : null;
    const key = profile?.team_id ?? "no-team";
    counts.set(key, (counts.get(key) ?? 0) + 1);
  }
  return [...counts.entries()]
    .map(([id, count]) => ({ team: id === "no-team" ? t("crm.dashboard.noTeam") : teamName(id), count }))
    .sort((a, b) => b.count - a.count);
});
</script>

<template>
  <UDashboardPanel>
    <template #header>
      <UDashboardNavbar :title="t('crm.dashboard.title')">
        <template #leading>
          <UDashboardSidebarCollapse />
        </template>
      </UDashboardNavbar>

      <UDashboardToolbar v-if="hasAnyAccess">
        <template #left>
          <UFormField :label="t('crm.dashboard.fromDate')">
            <DateInput v-model="fromDate" />
          </UFormField>
          <UFormField :label="t('crm.dashboard.toDate')">
            <DateInput v-model="toDate" />
          </UFormField>
        </template>
        <template #right>
          <UButton
            :label="t('crm.dashboard.last7Days')"
            color="neutral"
            variant="soft"
            size="sm"
            @click="setPreset('7d')"
          />
          <UButton
            :label="t('crm.dashboard.last30Days')"
            color="neutral"
            variant="soft"
            size="sm"
            @click="setPreset('30d')"
          />
          <UButton
            :label="t('crm.dashboard.thisMonth')"
            color="neutral"
            variant="soft"
            size="sm"
            @click="setPreset('month')"
          />
          <UButton
            :label="t('crm.dashboard.allTime')"
            color="neutral"
            variant="soft"
            size="sm"
            @click="setPreset('all')"
          />
        </template>
      </UDashboardToolbar>
    </template>

    <template #body>
      <div v-if="!hasAnyAccess" class="py-16 text-center text-muted">{{ t("crm.noAccess") }}</div>

      <div v-else-if="isLoading" class="flex justify-center py-16">
        <UIcon name="i-lucide-loader-2" class="size-6 animate-spin text-muted" />
      </div>

      <div v-else class="space-y-6">
        <!-- Needs attention: what is open now -->
        <section class="space-y-3">
          <div class="flex items-baseline justify-between gap-3">
            <h2 class="text-base font-semibold text-highlighted">{{ t("crm.dashboard.attention") }}</h2>
            <span class="text-xs text-muted">{{ t("crm.dashboard.attentionHint") }}</span>
          </div>
          <div class="grid grid-cols-1 gap-4 lg:grid-cols-3">
            <!-- overdue tasks -->
            <UPageCard class="kords-card" :ui="attnUi">
              <div class="flex items-start justify-between gap-2">
                <div class="flex items-center gap-2">
                  <span class="flex size-9 items-center justify-center rounded-md" :class="overdueTasks.length ? 'bg-error/10 text-error' : 'bg-success/10 text-success'"><UIcon name="i-lucide-alarm-clock" class="size-5" /></span>
                  <div>
                    <div class="text-sm font-semibold text-highlighted">{{ t("crm.dashboard.tasksTitle") }}</div>
                    <div class="text-xs text-muted">{{ t("crm.dashboard.tasksSummary", { late: overdueTasks.length, today: todayTasks.length }) }}</div>
                  </div>
                </div>
                <div class="text-2xl font-bold" :class="overdueTasks.length ? 'text-error' : 'text-success'">{{ overdueTasks.length }}</div>
              </div>
              <USelect v-if="canAllTasks && tasksTab === 'list'" v-model="taskScope" :items="[{ label: t('crm.dashboard.taskScopeMine'), value: 'mine' }, { label: t('crm.dashboard.taskScopeAll'), value: 'all' }]" value-key="value" size="xs" class="w-40 self-start" />
              <UTabs v-if="canAllTasks" v-model="tasksTab" :items="tasksTabs" :content="false" size="xs" class="w-full" />
              <template v-if="canAllTasks && tasksTab === 'users'">
                <p v-if="!tasksByUser.length" class="py-3 text-sm text-muted">{{ t("crm.dashboard.tasksNone") }}</p>
                <ul v-else class="divide-y divide-default">
                  <li v-for="r in tasksByUser.slice(0, 10)" :key="r.name" class="flex items-center justify-between gap-2 py-2 text-sm">
                    <span class="min-w-0 truncate text-highlighted">{{ r.name }}</span>
                    <span class="flex shrink-0 items-center gap-1">
                      <KBadge v-if="r.late" tone="error" :label="t('crm.dashboard.tasksLateN', { n: r.late })" />
                      <KBadge v-if="r.today" tone="warning" :label="t('crm.dashboard.tasksTodayN', { n: r.today })" />
                    </span>
                  </li>
                </ul>
              </template>
              <p v-else-if="!taskList.length" class="py-3 text-sm text-muted">{{ t("crm.dashboard.tasksNone") }}</p>
              <ul v-else class="divide-y divide-default">
                <li v-for="x in taskList" :key="x.id" class="flex items-center justify-between gap-2 py-2 text-sm">
                  <div class="min-w-0">
                    <div class="truncate text-highlighted">{{ x.title }}</div>
                    <div class="text-xs" :class="new Date(x.deadline).getTime() < Date.now() ? 'font-medium text-error' : 'text-muted'">
                      {{ new Date(x.deadline).getTime() < Date.now() ? t("crm.dashboard.lateBy", { n: overdueDays(x.deadline) }) : t("crm.dashboard.dueToday") }} · {{ formatDMYTime(x.deadline, locale) }}
                    </div>
                  </div>
                  <KBadge :label="t(`tasks.priority.${x.priority}`)" :tone="priorityTone[x.priority]" class="shrink-0" />
                </li>
              </ul>
              <UButton to="/tasks" :label="t('crm.dashboard.viewAll')" color="neutral" variant="link" size="sm" trailing-icon="i-lucide-arrow-left" class="self-start px-0" />
            </UPageCard>

            <!-- visits -->
            <UPageCard v-if="canVisits" class="kords-card" :ui="attnUi">
              <div class="flex items-start justify-between gap-2">
                <div class="flex items-center gap-2">
                  <span class="flex size-9 items-center justify-center rounded-md" :class="visitsAwaiting.length || visitsUnclosed.length ? 'bg-warning/10 text-warning' : 'bg-primary/10 text-primary'"><UIcon name="i-lucide-map-pin" class="size-5" /></span>
                  <div>
                    <div class="text-sm font-semibold text-highlighted">{{ t("crm.dashboard.visitsTitle") }}</div>
                    <div class="text-xs text-muted">{{ t("crm.dashboard.visitsSummary", { today: visitsToday.length, week: visitsWeek.length }) }}</div>
                  </div>
                </div>
                <div class="text-2xl font-bold" :class="visitsAwaiting.length + visitsUnclosed.length ? 'text-warning' : 'text-highlighted'">{{ visitsAwaiting.length + visitsUnclosed.length }}</div>
              </div>
              <div class="flex flex-wrap gap-1.5">
                <KBadge v-if="visitsAwaiting.length" tone="warning" :label="t('crm.dashboard.visitsAwaiting', { n: visitsAwaiting.length })" />
                <KBadge v-if="visitsUnclosed.length" tone="error" :label="t('crm.dashboard.visitsUnclosed', { n: visitsUnclosed.length })" />
              </div>
              <UTabs v-model="visitsTab" :items="visitsTabs" :content="false" size="xs" class="w-full" />
              <template v-if="visitsTab === 'users'">
                <p v-if="!visitsByUser.length" class="py-3 text-sm text-muted">{{ t("crm.dashboard.visitsNone") }}</p>
                <ul v-else class="divide-y divide-default">
                  <li v-for="r in visitsByUser.slice(0, 10)" :key="r.name" class="flex items-center justify-between gap-2 py-2 text-sm">
                    <span class="min-w-0 truncate text-highlighted">{{ r.name }}</span>
                    <span class="flex shrink-0 items-center gap-1">
                      <KBadge v-if="r.awaiting" tone="warning" :label="t('crm.dashboard.visitsAwaiting', { n: r.awaiting })" />
                      <KBadge v-if="r.unclosed" tone="error" :label="t('crm.dashboard.visitsUnclosed', { n: r.unclosed })" />
                      <KBadge v-if="r.soon" tone="neutral" :label="t('crm.dashboard.visitsSoon', { n: r.soon })" />
                      <span class="ms-1 w-6 text-end font-semibold text-highlighted">{{ r.total }}</span>
                    </span>
                  </li>
                </ul>
              </template>
              <p v-else-if="!visitList.length" class="py-3 text-sm text-muted">{{ t("crm.dashboard.visitsNone") }}</p>
              <ul v-else class="divide-y divide-default">
                <li v-for="x in visitList" :key="x.v.id" class="flex items-center justify-between gap-2 py-2 text-sm">
                  <div class="flex min-w-0 items-center gap-2">
                    <UIcon :name="kindIcon(x.v.kind)" class="size-4 shrink-0 text-muted" />
                    <div class="min-w-0">
                      <div class="truncate text-highlighted">{{ visitSubject(x.v) }}</div>
                      <div class="text-xs text-muted">{{ kindLabel(x.v.kind) }} · {{ formatDate(x.v.visit_date) }} · <bdi dir="ltr">{{ timeRange(x.v) }}</bdi></div>
                    </div>
                  </div>
                  <KBadge :tone="x.tag === 'awaiting' ? 'warning' : x.tag === 'unclosed' ? 'error' : x.tag === 'today' ? 'primary' : 'neutral'" :label="t(`crm.dashboard.visitTag.${x.tag}`)" class="shrink-0" />
                </li>
              </ul>
              <UButton to="/crm/visits" :label="t('crm.dashboard.viewAll')" color="neutral" variant="link" size="sm" trailing-icon="i-lucide-arrow-left" class="self-start px-0" />
            </UPageCard>

            <!-- price offers -->
            <UPageCard v-if="canOffers" class="kords-card" :ui="attnUi">
              <div class="flex items-start justify-between gap-2">
                <div class="flex items-center gap-2">
                  <span class="flex size-9 items-center justify-center rounded-md bg-primary/10 text-primary"><UIcon name="i-lucide-file-text" class="size-5" /></span>
                  <div>
                    <div class="text-sm font-semibold text-highlighted">{{ t("crm.dashboard.offersTitle") }}</div>
                    <div class="text-xs text-muted">{{ offersTab === "latest" ? t("crm.dashboard.offersLatestSummary", { value: money(offersValue) }) : t("crm.dashboard.offersBySellerHint") }}</div>
                  </div>
                </div>
                <div class="text-2xl font-bold text-highlighted">{{ offersInPeriod.length }}</div>
              </div>
              <UTabs v-model="offersTab" :items="offersTabs" :content="false" size="xs" class="w-full" />
              <template v-if="offersTab === 'latest'">
                <p v-if="!offersLatest.length" class="py-3 text-sm text-muted">{{ t("crm.dashboard.offersNone") }}</p>
                <ul v-else class="divide-y divide-default">
                  <li v-for="o in offersLatest.slice(0, 6)" :key="o.id">
                    <NuxtLink :to="`/print/solar-offer/${o.id}`" class="flex items-center justify-between gap-2 py-2 text-sm hover:text-primary">
                      <div class="min-w-0">
                        <div class="truncate text-highlighted">{{ o.client_name }}</div>
                        <div class="text-xs text-muted"><bdi dir="ltr">{{ offerRef(o) }}</bdi> · <bdi dir="ltr">{{ o.system_kwp }} kWp</bdi></div>
                      </div>
                      <span class="shrink-0 font-medium text-highlighted">{{ money(Number(o.total)) }}</span>
                    </NuxtLink>
                  </li>
                </ul>
              </template>
              <p v-else-if="!offersInPeriod.length" class="py-3 text-sm text-muted">{{ t("crm.dashboard.offersNone") }}</p>
              <ul v-else class="space-y-2">
                <li v-for="r in (offersTab === 'seller' ? offersBySeller : offersByProduct).slice(0, 8)" :key="r.name" class="space-y-1">
                  <div class="flex items-baseline justify-between gap-2 text-sm"><span class="truncate text-highlighted">{{ r.name }}</span><span class="shrink-0 text-highlighted"><span class="font-semibold">{{ r.n }}</span><span v-if="r.value" class="text-xs text-muted"> · {{ money(r.value) }}</span></span></div>
                  <div class="h-1.5 w-full overflow-hidden rounded-full bg-elevated"><div class="h-full rounded-full bg-primary" :style="{ width: `${(r.n / (offersTab === 'seller' ? offersBySellerMax : offersByProductMax)) * 100}%` }" /></div>
                </li>
              </ul>
              <p v-if="offersTab !== 'latest' && offersInPeriod.length" class="text-xs text-muted">{{ t("crm.dashboard.offersValueNote", { total: money(offersTotalValue), none: offersNoValue }) }}</p>
              <UButton to="/crm/offers" :label="t('crm.dashboard.viewAll')" color="neutral" variant="link" size="sm" trailing-icon="i-lucide-arrow-left" class="self-start px-0" />
            </UPageCard>
          </div>
        </section>

        <!-- Key figures of the period -->
        <div class="grid grid-cols-2 gap-4 md:grid-cols-3 xl:grid-cols-6">
          <KStatsCard v-if="canLeads" :title="t('crm.dashboard.totalLeads')" :value="leadsData?.length ?? 0" icon="i-lucide-contact" to="/crm/leads" />
          <KStatsCard v-if="canDeals" :title="t('crm.dashboard.totalDeals')" :value="dealsData?.length ?? 0" icon="i-lucide-handshake" to="/crm/deals?assignee=all" />
          <KStatsCard v-if="canCustomers" :title="t('crm.dashboard.totalCustomers')" :value="customersCount ?? 0" icon="i-lucide-users" to="/crm/customers" />
          <KStatsCard v-if="canCustomers" :title="t('crm.dashboard.contractsCount')" :value="salesCount" icon="i-lucide-file-signature" to="/crm/contracts" />
          <KStatsCard v-if="canCustomers" :title="t('crm.dashboard.salesVolume')" :value="money(salesTotal)" icon="i-lucide-banknote" tone="success" to="/crm/contracts" />
          <KStatsCard v-if="canCustomers" :title="t('crm.dashboard.avgContract')" :value="money(salesAverage)" icon="i-lucide-trending-up" />
        </div>

        <UTabs v-if="tabItems.length > 1" v-model="tab" :items="tabItems" :content="false" class="w-full" />

        <!-- Sales volume: the value of the contracts made in the period -->
        <template v-if="canCustomers && tab === 'sales'">
          <UPageCard class="kords-card" :title="t('crm.dashboard.salesByMonth')" :description="t('crm.dashboard.salesBasis')">
            <div v-if="!salesByMonth.length" class="text-sm text-muted">{{ t("crm.dashboard.noData") }}</div>
            <div v-else class="space-y-3">
              <div v-for="row in salesByMonth" :key="row.label" class="space-y-1">
                <div class="flex items-baseline justify-between gap-2 text-xs">
                  <span class="text-highlighted">{{ row.label }} <span class="text-muted">· {{ t("crm.dashboard.contractsN", { n: row.count }) }}</span></span>
                  <span class="font-medium text-highlighted">{{ money(row.value) }}</span>
                </div>
                <div class="h-2.5 w-full overflow-hidden rounded-full bg-elevated">
                  <div class="h-full rounded-full bg-kords-primary-500" :style="{ width: `${(row.value / salesByMonthMax) * 100}%` }" />
                </div>
              </div>
            </div>
          </UPageCard>

          <div class="grid grid-cols-1 gap-6 lg:grid-cols-2">
            <UPageCard v-for="block in [{ key: 'agent', title: t('crm.dashboard.salesByAgent'), rows: salesByAgent, head: t('crm.dashboard.agent') }, { key: 'team', title: t('crm.dashboard.salesByTeam'), rows: salesByTeam, head: t('crm.dashboard.team') }]" :key="block.key" class="kords-card" :title="block.title">
              <div v-if="!block.rows.length" class="text-sm text-muted">{{ t("crm.dashboard.noData") }}</div>
              <table v-else class="w-full text-sm">
                <thead>
                  <tr class="text-start text-muted">
                    <th class="py-1 text-start font-medium">{{ block.head }}</th>
                    <th class="py-1 text-end font-medium">{{ t("crm.dashboard.contractsCount") }}</th>
                    <th class="py-1 text-end font-medium">{{ t("crm.dashboard.salesVolume") }}</th>
                    <th class="py-1 text-end font-medium">%</th>
                  </tr>
                </thead>
                <tbody>
                  <tr v-for="row in block.rows" :key="row.label" class="border-t border-default">
                    <td class="py-1.5 text-highlighted">{{ row.label }}</td>
                    <td class="py-1.5 text-end">{{ Math.round(row.count * 10) / 10 }}</td>
                    <td class="whitespace-nowrap py-1.5 text-end font-medium text-highlighted">{{ money(row.value) }}</td>
                    <td class="py-1.5 text-end text-muted">{{ Math.round(row.share * 100) }}%</td>
                  </tr>
                </tbody>
              </table>
            </UPageCard>
          </div>
        </template>

        <template v-if="tab === 'pipeline'">
        <UPageCard class="kords-card" v-if="canLeads" :title="t('crm.dashboard.leadsByType')">
          <div v-if="!leadsData?.length" class="text-sm text-muted">{{ t("crm.dashboard.noData") }}</div>
          <div v-else class="flex gap-8">
            <div>
              <div class="text-xl font-semibold text-highlighted">{{ leadsIndividualCount }}</div>
              <div class="text-sm text-muted">{{ t("crm.dashboard.individuals") }}</div>
            </div>
            <div>
              <div class="text-xl font-semibold text-highlighted">{{ leadsCompanyCount }}</div>
              <div class="text-sm text-muted">{{ t("crm.dashboard.companies") }}</div>
            </div>
          </div>
        </UPageCard>

        <UPageCard class="kords-card" v-if="canDeals" :title="t('crm.dashboard.dealsByStage')">
          <div v-if="!dealsByStage.length" class="text-sm text-muted">{{ t("crm.dashboard.noData") }}</div>
          <template v-else>
            <!-- One hue, lightness stepped by position in the funnel (a
                 stage is ordinal, not just "which one") — darker/lighter
                 means further along, not a different category. -->
            <div class="space-y-3">
              <div v-for="row in dealsByStage" :key="`${row.pipeline}-${row.stage}`" class="space-y-1">
                <div class="flex items-baseline justify-between gap-2 text-xs">
                  <span class="text-muted">{{ row.pipeline }} · <span class="text-highlighted">{{ row.stage }}</span></span>
                  <span class="font-medium text-highlighted">{{ row.count }}</span>
                </div>
                <div class="h-2.5 w-full overflow-hidden rounded-full bg-elevated">
                  <div
                    class="h-full rounded-full"
                    :class="stageBarClass(row.stageRank)"
                    :style="{ width: `${(row.count / dealsByStageMax) * 100}%` }"
                  />
                </div>
              </div>
            </div>

            <table class="mt-6 w-full text-sm">
              <thead>
                <tr class="text-start text-muted">
                  <th class="py-1 text-start font-medium">{{ t("crm.dashboard.pipeline") }}</th>
                  <th class="py-1 text-start font-medium">{{ t("crm.dashboard.stage") }}</th>
                  <th class="py-1 text-end font-medium">{{ t("crm.dashboard.count") }}</th>
                </tr>
              </thead>
              <tbody>
                <tr v-for="row in dealsByStage" :key="`table-${row.pipeline}-${row.stage}`" class="border-t border-default">
                  <td class="py-1.5 text-muted">{{ row.pipeline }}</td>
                  <td class="py-1.5 text-highlighted">{{ row.stage }}</td>
                  <td class="py-1.5 text-end font-medium text-highlighted">{{ row.count }}</td>
                </tr>
              </tbody>
            </table>
          </template>
        </UPageCard>

        <div v-if="canDeals" class="grid grid-cols-1 gap-6 lg:grid-cols-2">
          <UPageCard class="kords-card" :title="t('crm.dashboard.dealsByAgent')">
            <div v-if="!dealsByAgent.length" class="text-sm text-muted">{{ t("crm.dashboard.noData") }}</div>
            <table v-else class="w-full text-sm">
              <thead>
                <tr class="text-start text-muted">
                  <th class="py-1 text-start font-medium">{{ t("crm.dashboard.agent") }}</th>
                  <th class="py-1 text-end font-medium">{{ t("crm.dashboard.count") }}</th>
                </tr>
              </thead>
              <tbody>
                <tr v-for="row in dealsByAgent" :key="row.agent" class="border-t border-default">
                  <td class="py-1.5 text-highlighted">{{ row.agent }}</td>
                  <td class="py-1.5 text-end font-medium text-highlighted">{{ row.count }}</td>
                </tr>
              </tbody>
            </table>
          </UPageCard>

          <UPageCard class="kords-card" :title="t('crm.dashboard.dealsByTeam')">
            <div v-if="!dealsByTeam.length" class="text-sm text-muted">{{ t("crm.dashboard.noData") }}</div>
            <table v-else class="w-full text-sm">
              <thead>
                <tr class="text-start text-muted">
                  <th class="py-1 text-start font-medium">{{ t("crm.dashboard.team") }}</th>
                  <th class="py-1 text-end font-medium">{{ t("crm.dashboard.count") }}</th>
                </tr>
              </thead>
              <tbody>
                <tr v-for="row in dealsByTeam" :key="row.team" class="border-t border-default">
                  <td class="py-1.5 text-highlighted">{{ row.team }}</td>
                  <td class="py-1.5 text-end font-medium text-highlighted">{{ row.count }}</td>
                </tr>
              </tbody>
            </table>
          </UPageCard>
        </div>
        </template>
      </div>
    </template>
  </UDashboardPanel>
</template>
