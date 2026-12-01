<script setup lang="ts">
// The work orders history (سجل أوامر الشغل): every work order of the four kinds, with filters and editing.
//   maintenance : a visit marked done in the app (edited through the maintenance log)
//   installation / operation / inspection : cs_work_orders (pending ones too: assign them or mark them done)
definePageMeta({
  layout: "dashboard",
  crmPermission: { module: "cs_maintenance", anyAction: ["complete", "view_confirmed_all", "view_confirmed_own"] },
});

const supabase = useSupabaseClient();
const toast = useToast();
const { t } = useI18n();
const { hasPermission } = usePermissions();
const canComplete = computed(() => hasPermission("cs_maintenance", "complete"));
const canAssign = computed(() => hasPermission("cs_maintenance", "schedule") || hasPermission("cs_maintenance", "complete"));
const canPrintMaintenance = computed(() => hasPermission("reports", "maintenance_done"));
const canDelete = computed(() => hasPermission("cs_maintenance", "delete_work_orders"));

interface Order {
  id: string; number: string; kind: SimpleWorkOrderKind; customer_id: string | null; lead_id: string | null;
  subject_name: string; subject_phone: string | null; work_date: string; note: string | null; done_note: string | null; done_on: string | null;
  status: "pending" | "done"; signature_path: string | null; technician_id: string | null; edited_at?: string | null;
}
type LogRow = CsMaintenanceLog & {
  marked_done?: boolean; signature_path?: string | null;
  product: { name: string; contract_code: string | null; customer_id: string; customer: { name: string; company: string | null; phone: string | null } | null } | null;
};

const { data, refresh, status } = await useAsyncData("cs-work-orders-history", async () => {
  const [orders, logs, technicians] = await Promise.all([
    supabase.from("cs_work_orders").select("*").order("work_date", { ascending: false }).order("created_at", { ascending: false }).limit(1000),
    fetchAll<LogRow>((from, to) =>
      supabase
        .from("product_maintenance_log")
        .select("*, product:customer_products(name, contract_code, customer_id, customer:customers(name, company, phone))")
        .eq("kind", "done")
        .eq("marked_done", true)
        .order("done_on", { ascending: false })
        .order("id")
        .range(from, to) as never,
    ),
    supabase.from("profiles").select("id, full_name, email, is_active").eq("is_technician", true).order("full_name"),
  ]);
  const visitIds = [...new Set(logs.map((l) => l.visit_id).filter((x): x is string => !!x))];
  const visits: CsMaintenanceVisit[] = [];
  // in slices: a very long list of ids would not fit in one request address
  for (let i = 0; i < visitIds.length; i += 100) {
    const { data: v } = await supabase.from("maintenance_visits").select("*").in("id", visitIds.slice(i, i + 100));
    visits.push(...((v ?? []) as CsMaintenanceVisit[]));
  }
  return {
    orders: (orders.data ?? []) as unknown as Order[],
    logs,
    visits,
    technicians: (technicians.data ?? []) as { id: string; full_name: string | null; email: string; is_active: boolean }[],
  };
});
const technicians = computed(() => data.value?.technicians ?? []);
const techName = (id: string | null | undefined) => {
  const u = id ? technicians.value.find((x) => x.id === id) : null;
  return u ? u.full_name || u.email : null;
};

// ---- one row per work order
interface Row {
  key: string;
  kind: WorkOrderKind;
  status: "pending" | "done";
  date: string;
  number: string | null;
  customerId: string | null;
  isLead: boolean;
  name: string;
  phone: string | null;
  technicianId: string | null;
  summary: string[];
  note: string | null;
  doneNote: string | null;
  total: number | null;
  signed: boolean;
  edited: boolean;
  order: Order | null;
  entries: LogRow[];
  visit: CsMaintenanceVisit | null;
}
const rows = computed<Row[]>(() => {
  const out: Row[] = [];
  const groups = new Map<string, LogRow[]>();
  for (const l of data.value?.logs ?? []) {
    const key = l.visit_id ?? l.id;
    groups.set(key, [...(groups.get(key) ?? []), l]);
  }
  for (const [key, entries] of groups) {
    const first = entries[0]!;
    const c = first.product?.customer;
    const visit = data.value?.visits.find((v) => v.id === first.visit_id) ?? null;
    const costs = entries.map((e) => e.cost).filter((x): x is number => x !== null && x !== undefined);
    out.push({
      key, kind: "maintenance", status: "done", date: (first.done_on ?? first.happened_at).slice(0, 10), number: null,
      customerId: first.product?.customer_id ?? null, isLead: false, name: c?.company || c?.name || "—", phone: c?.phone ?? null,
      technicianId: first.technician_id ?? null,
      summary: entries.map((e) => `${e.product?.name ?? "—"}${e.product?.contract_code ? ` #${e.product.contract_code}` : ""}`),
      note: visit?.note ?? null, doneNote: entries.map((e) => e.note).filter(Boolean).join("\n") || null,
      total: costs.length ? costs.reduce((a, b) => a + Number(b), 0) : null,
      signed: entries.some((e) => !!e.signature_path), edited: entries.some((e) => !!e.edited_at), order: null, entries, visit,
    });
  }
  for (const o of data.value?.orders ?? []) {
    out.push({
      key: o.id, kind: o.kind, status: o.status, date: (o.done_on ?? o.work_date).slice(0, 10), number: o.number,
      customerId: o.customer_id, isLead: !!o.lead_id, name: o.subject_name, phone: o.subject_phone, technicianId: o.technician_id,
      summary: [], note: o.note, doneNote: o.done_note, total: null, signed: !!o.signature_path, edited: !!o.edited_at, order: o, entries: [], visit: null,
    });
  }
  return out.sort((a, b) => b.date.localeCompare(a.date));
});

// ---- filters (the past ones, done, are shown first)
const kind = ref<"all" | WorkOrderKind>("all");
const statusFilter = ref<"done" | "pending" | "all">("done");
const techFilter = ref<string>("all");
const from = ref("");
const to = ref("");
const search = ref("");
const passes = (r: Row, skip: "kind" | "status" | "" = "") => {
  if (skip !== "kind" && kind.value !== "all" && r.kind !== kind.value) return false;
  if (skip !== "status" && statusFilter.value !== "all" && r.status !== statusFilter.value) return false;
  if (techFilter.value !== "all" && (techFilter.value === "none" ? !!r.technicianId : r.technicianId !== techFilter.value)) return false;
  if (from.value && r.date < from.value) return false;
  if (to.value && r.date > to.value) return false;
  const q = search.value.trim().toLowerCase();
  if (q && !`${r.name} ${r.phone ?? ""} ${r.number ?? ""} ${r.summary.join(" ")} ${r.note ?? ""} ${r.doneNote ?? ""}`.toLowerCase().includes(q)) return false;
  return true;
};
const shown = computed(() => rows.value.filter((r) => passes(r)));
const kindTabs = computed(() => [
  { value: "all", label: `${t("cs.confirmedVisits.all")} · ${rows.value.filter((r) => passes(r, "kind")).length}` },
  ...WORK_ORDER_KINDS.map((k) => ({ value: k, label: `${t(`cs.workOrders.kind.${k}`)} · ${rows.value.filter((r) => passes(r, "kind") && r.kind === k).length}` })),
]);
const statusChips = computed(() =>
  (["done", "pending", "all"] as const).map((k) => ({
    value: k,
    label: `${k === "all" ? t("cs.confirmedVisits.all") : t(`cs.workOrders.${k}`)} · ${rows.value.filter((r) => passes(r, "status") && (k === "all" || r.status === k)).length}`,
  })),
);
const techItems = computed(() => [
  { label: t("cs.confirmedVisits.allTechnicians"), value: "all" },
  { label: t("cs.maintenance.unassigned"), value: "none" },
  ...technicians.value.map((u) => ({ label: u.full_name || u.email, value: u.id })),
]);
const PAGE = 30;
const page = ref(1);
watch([kind, statusFilter, techFilter, from, to, search], () => (page.value = 1));
const paged = computed(() => shown.value.slice((page.value - 1) * PAGE, page.value * PAGE));
const money = (v: number) => formatReportMoney(v, t("common.currency"));
const tone = (k: WorkOrderKind) => (k === "maintenance" ? ("warning" as const) : WORK_ORDER_TONES[k]);

// ---- actions
const completeOpen = ref(false);
const completing = ref<Order | null>(null);
function openComplete(o: Order) {
  completing.value = o;
  completeOpen.value = true;
}
const editOpen = ref(false);
const editing = ref<Order | null>(null);
const maintenanceOpen = ref(false);
const maintenanceItem = ref<{ type: "done"; entries: CsMaintenanceLog[]; visit: CsMaintenanceVisit | null } | null>(null);
function openEdit(r: Row) {
  if (r.order) {
    editing.value = r.order;
    editOpen.value = true;
  } else {
    maintenanceItem.value = { type: "done", entries: r.entries, visit: r.visit };
    maintenanceOpen.value = true;
  }
}
const productNameOf = (productId: string) => data.value?.logs.find((l) => l.product_id === productId)?.product?.name ?? "—";

// ---- delete (its own permission), after a confirmation that says what goes with it
const deleteTarget = ref<Row | null>(null);
const deleteOpen = computed({ get: () => !!deleteTarget.value, set: (v) => { if (!v) deleteTarget.value = null; } });
const deleting = ref(false);
async function confirmDelete() {
  const r = deleteTarget.value;
  if (!r) return;
  deleting.value = true;
  const { error } = await supabase.rpc("cs_delete_work_order", { p_maintenance: !r.order, p_key: r.key });
  deleting.value = false;
  if (error) return toast.add({ title: t("cs.workOrders.deleteFailed"), description: error.message, color: "error" });
  deleteTarget.value = null;
  toast.add({ title: t("cs.workOrders.deleted"), color: "success" });
  await refresh();
}

const assignMenu = (o: Order) => [
  technicians.value.filter((u) => u.is_active).map((u) => ({
    label: u.full_name || u.email,
    icon: u.id === o.technician_id ? "i-lucide-check" : "i-lucide-hard-hat",
    onSelect: () => assign(o, u.id),
  })),
];
async function assign(o: Order, technicianId: string) {
  const { error } = await supabase.rpc("cs_assign_work_order", { p_id: o.id, p_technician: technicianId });
  if (error) return toast.add({ title: t("cs.maintenance.saveFailed"), description: error.message, color: "error" });
  toast.add({ title: t("cs.workOrders.assigned"), color: "success" });
  await refresh();
}
</script>

<template>
  <UDashboardPanel :ui="{ body: 'kords-canvas' }">
    <template #header>
      <KPageHeader :title="t('cs.workOrders.title')" :count="shown.length">
        <template #right><WorkOrderCreate @saved="refresh()" /></template>
      </KPageHeader>
      <div class="kords-filterbar w-full space-y-3 border-b border-default px-4 py-3 sm:px-6">
        <div class="-mx-4 overflow-x-auto overflow-y-hidden px-4 sm:mx-0 sm:px-0">
          <UTabs v-model="kind" :items="kindTabs" value-key="value" variant="link" size="sm" :content="false" class="kords-pilltabs w-max min-w-full sm:w-auto sm:min-w-0" />
        </div>
        <div class="flex flex-wrap gap-2">
          <button v-for="s in statusChips" :key="s.value" type="button" class="kords-chip" :class="statusFilter === s.value && 'kords-chip-on'" @click="statusFilter = s.value">{{ s.label }}</button>
        </div>
        <div class="flex flex-wrap items-end gap-2">
          <UInput v-model="search" icon="i-lucide-search" :placeholder="t('cs.workOrders.search')" class="min-w-0 flex-1 basis-56" />
          <USelect v-model="techFilter" :items="techItems" value-key="value" icon="i-lucide-hard-hat" class="w-48" />
          <UFormField :label="t('cs.workOrders.from')" size="xs" class="w-40"><UInput v-model="from" type="date" class="w-full" /></UFormField>
          <UFormField :label="t('cs.workOrders.to')" size="xs" class="w-40"><UInput v-model="to" type="date" class="w-full" /></UFormField>
        </div>
      </div>
    </template>

    <template #body>
      <div v-if="status === 'pending'" class="flex justify-center py-16"><UIcon name="i-lucide-loader-2" class="size-6 animate-spin text-muted" /></div>
      <p v-else-if="!shown.length" class="kords-card p-10 text-center text-sm text-muted">{{ t("cs.workOrders.empty") }}</p>
      <div v-else class="mx-auto w-full max-w-4xl space-y-2">
        <ul class="space-y-2">
          <li v-for="r in paged" :key="r.key" class="kords-card flex flex-wrap items-start justify-between gap-3 p-4 text-sm">
            <div class="min-w-0 flex-1 basis-64 space-y-1">
              <div class="flex flex-wrap items-center gap-2">
                <KBadge :label="t(`cs.workOrders.kind.${r.kind}`)" :tone="tone(r.kind)" :icon="WORK_ORDER_ICONS[r.kind]" />
                <bdi v-if="r.number" dir="ltr" class="text-xs text-muted">{{ r.number }}</bdi>
                <KBadge :label="t(`cs.workOrders.${r.status}`)" :tone="r.status === 'done' ? 'success' : 'warning'" :icon="r.status === 'done' ? 'i-lucide-check' : 'i-lucide-clock'" />
                <KBadge v-if="r.status === 'pending' && !r.technicianId" :label="t('cs.workOrders.unassigned')" tone="error" outlined icon="i-lucide-user-x" />
                <KBadge v-if="r.isLead" :label="t('cs.workOrders.forLead')" tone="warning" outlined />
                <KBadge v-if="r.status === 'done' && !r.signed" :label="t('cs.workOrders.unsigned')" tone="neutral" outlined />
                <KBadge v-if="r.edited" :label="t('cs.profile.edited')" tone="neutral" outlined />
              </div>
              <NuxtLink v-if="r.customerId" :to="`/cs/customers/${r.customerId}`" class="block font-semibold text-highlighted hover:text-primary">{{ r.name }}</NuxtLink>
              <p v-else class="font-semibold text-highlighted">{{ r.name }}</p>
              <p class="text-xs text-muted">
                {{ formatDMY(r.date) }}
                <template v-if="r.phone"> · <bdi dir="ltr">{{ r.phone }}</bdi></template>
                <template v-if="techName(r.technicianId)"> · {{ techName(r.technicianId) }}</template>
                <template v-if="r.total !== null"> · <span class="font-semibold text-highlighted">{{ money(r.total) }}</span></template>
              </p>
              <p v-if="r.summary.length" class="text-xs text-toned">{{ r.summary.join("، ") }}</p>
              <p v-if="r.note" class="whitespace-pre-line text-toned">{{ r.note }}</p>
              <p v-if="r.doneNote" class="whitespace-pre-line rounded-[8px] bg-success/10 p-2 text-toned">{{ r.doneNote }}</p>
            </div>
            <div class="flex flex-wrap items-center gap-2">
              <UDropdownMenu v-if="r.order && r.status === 'pending' && canAssign && technicians.length" :items="assignMenu(r.order)">
                <UButton icon="i-lucide-hard-hat" size="sm" color="neutral" variant="outline" :label="r.technicianId ? t('cs.workOrders.changeTechnician') : t('cs.workOrders.assign')" />
              </UDropdownMenu>
              <UButton v-if="r.order && r.status === 'pending' && canComplete" icon="i-lucide-check" size="sm" color="success" variant="soft" :label="t('cs.workOrders.markDone')" @click="openComplete(r.order)" />
              <UButton v-if="canComplete" icon="i-lucide-pencil" size="sm" color="neutral" variant="outline" :label="t('common.edit')" @click="openEdit(r)" />
              <UButton v-if="r.order" :to="`/print/work-order/${r.key}`" target="_blank" icon="i-lucide-printer" size="sm" color="neutral" variant="ghost" :aria-label="t('cs.workOrders.print')" :title="t('cs.workOrders.print')" />
              <UButton v-else-if="canPrintMaintenance" :to="`/cs/reports/work-order-print?visit=${r.key}`" target="_blank" icon="i-lucide-printer" size="sm" color="neutral" variant="ghost" :aria-label="t('cs.workOrders.print')" :title="t('cs.workOrders.print')" />
              <UButton v-if="canDelete" icon="i-lucide-trash" size="sm" color="error" variant="ghost" :aria-label="t('common.delete')" :title="t('common.delete')" @click="deleteTarget = r" />
            </div>
          </li>
        </ul>
        <div class="flex flex-wrap items-center justify-between gap-2 pt-2">
          <span class="text-sm text-muted">{{ t("cs.workOrders.count", { count: shown.length }) }}</span>
          <UPagination v-if="shown.length > PAGE" v-model:page="page" :items-per-page="PAGE" :total="shown.length" :sibling-count="1" />
        </div>
      </div>
    </template>
  </UDashboardPanel>
  <UModal v-model:open="deleteOpen" :title="t('cs.workOrders.deleteTitle')">
    <template #body>
      <div v-if="deleteTarget" class="space-y-4">
        <p class="flex flex-wrap items-center gap-2 text-sm font-semibold text-highlighted">
          <KBadge :label="t(`cs.workOrders.kind.${deleteTarget.kind}`)" :tone="tone(deleteTarget.kind)" :icon="WORK_ORDER_ICONS[deleteTarget.kind]" />
          <bdi v-if="deleteTarget.number" dir="ltr" class="text-xs font-normal text-muted">{{ deleteTarget.number }}</bdi>
          {{ deleteTarget.name }} · {{ formatDMY(deleteTarget.date) }}
        </p>
        <p v-if="deleteTarget.total !== null" class="text-sm text-toned">{{ money(deleteTarget.total) }}</p>
        <UAlert color="error" variant="subtle" icon="i-lucide-triangle-alert" :description="t(deleteTarget.order ? 'cs.workOrders.deleteBody' : 'cs.workOrders.deleteMaintenanceBody')" />
        <div class="flex justify-end gap-2">
          <UButton color="neutral" variant="ghost" :label="t('common.cancel')" @click="deleteTarget = null" />
          <UButton color="error" icon="i-lucide-trash" :label="t('common.delete')" :loading="deleting" @click="confirmDelete" />
        </div>
      </div>
    </template>
  </UModal>
  <WorkOrderCompleteModal v-model:open="completeOpen" :order="completing" @saved="refresh()" />
  <WorkOrderEditModal v-model:open="editOpen" :order="editing" :technicians="technicians" @saved="refresh()" />
  <MaintenanceEntryEditModal v-model:open="maintenanceOpen" :item="maintenanceItem" :product-name="productNameOf" @saved="refresh()" />
</template>
