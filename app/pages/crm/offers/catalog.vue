<script setup lang="ts">
// The catalog behind the prices: components (and the categories that use them), their suppliers' prices with one
// primary supplier each, and a margin per component. Only for those who may see costs; changes need "configure".
definePageMeta({ layout: "dashboard", crmPermission: { module: "crm_offers", action: "view_cost" } });

const { t } = useI18n();
const toast = useToast();
const supabase = useSupabaseClient<any>();
const { hasPermission } = usePermissions();
const canEdit = computed(() => hasPermission("crm_offers", "configure"));
useHead({ title: computed(() => t("offers.catalog.title")) });

interface Component {
  id: string;
  slot: string;
  categories: string[];
  brand: string;
  model: string | null;
  spec: string;
  unit: string;
  origin: string;
  warranty: string;
  rating: string | null;
  watts: number | null;
  kw: number | null;
  strings: number | null;
  min_kwp: number | null;
  max_kwp: number | null;
  markup_pct: number | null; // empty: the margin of the station size
  vat_applies: boolean;
  is_default: boolean;
  active: boolean;
}
interface Price {
  id: string;
  component_id: string;
  supplier_id: string;
  price: number;
  includes_vat: boolean;
  is_primary: boolean;
  updated_at: string;
}
interface Supplier {
  id: string;
  name: string;
  phone: string | null;
}

const { data: settings } = await useSolarSettings();
const { data: catalog, refresh, error } = await useAsyncData("solar-catalog", async () => {
  const [components, prices, suppliers] = await Promise.all([
    fetchAll<Component>((a, b) => supabase.from("pricing_components").select("*").order("slot").order("kw").order("created_at").order("id").range(a, b)),
    fetchAll<Price>((a, b) => supabase.from("component_prices").select("id, component_id, supplier_id, price, includes_vat, is_primary, updated_at").order("id").range(a, b)),
    supabase.from("suppliers").select("id, name, phone").order("name"),
  ]);
  if (suppliers.error) throw suppliers.error;
  return { components, prices, suppliers: (suppliers.data ?? []) as Supplier[] };
});

const components = computed(() => catalog.value?.components ?? []);
const prices = computed(() => catalog.value?.prices ?? []);
const suppliers = computed(() => catalog.value?.suppliers ?? []);
const supplierName = (id: string) => suppliers.value.find((s) => s.id === id)?.name ?? "—";
const supplierItems = computed(() => suppliers.value.map((s) => ({ label: s.name, value: s.id })));
const primaryOf = (id: string) => prices.value.find((p) => p.component_id === id && p.is_primary);

// the offer's lines name the slots; two lines may share a printed name
const slots = computed(() => {
  const lines = settings.value?.lines ?? [];
  const own = lines.map((l) => ({ value: l.key, label: lines.filter((x) => x.component === l.component).length > 1 ? `${l.component} (${l.key})` : l.component }));
  return [...own, ...Object.entries(CATALOG_EXTRA_SLOTS).filter(([k]) => !lines.some((l) => l.key === k)).map(([value, label]) => ({ value, label }))];
});
const slotName = (key: string) => slots.value.find((s) => s.value === key)?.label ?? key;
const categories = computed(() => CATALOG_CATEGORIES.map((value) => ({ value, label: t(`offers.catalog.cat.${value}`) })));
const categoryItems = computed(() => [{ value: "all" as const, label: t("offers.catalog.allCategories") }, ...categories.value]);
const title = (c: Component) => [c.brand.replace(/\s*(on-grid )?or equivalent$/i, ""), c.model || c.spec].filter(Boolean).join(" · ");

const tab = ref<"components" | "prices">("components");
const category = ref<CatalogCategory | "all">("on_grid");
function show(which: "components" | "prices") {
  tab.value = which;
}
function toggleAdding() {
  adding.value = !adding.value;
}
const slot = ref("all");
const search = ref("");
const slotItems = computed(() => [{ value: "all", label: t("offers.catalog.all") }, ...slots.value]);
const shown = computed(() => {
  const q = search.value.trim().toLowerCase();
  const order = slots.value.map((s) => s.value);
  return components.value
    .filter((c) => (category.value === "all" || c.categories.includes(category.value)) && (slot.value === "all" || c.slot === slot.value))
    .filter((c) => !q || `${c.brand} ${c.model ?? ""} ${c.spec}`.toLowerCase().includes(q))
    .sort((a, b) => order.indexOf(a.slot) - order.indexOf(b.slot) || Number(a.kw ?? a.min_kwp ?? 0) - Number(b.kw ?? b.min_kwp ?? 0));
});
const range = (c: Component) => (c.min_kwp == null && c.max_kwp == null ? "—" : `${c.min_kwp ?? 0} – ${c.max_kwp ?? "∞"}`);
const vat = computed(() => (settings.value?.vatPct ?? 14) / 100);
function sellOf(c: Component) {
  const p = primaryOf(c.id);
  if (!p || c.markup_pct === null) return null; // by station size: the price depends on the offer
  const cost = c.vat_applies && p.includes_vat ? p.price / (1 + vat.value) : p.price;
  return cost * (1 + c.markup_pct / 100);
}
const money = (n: number) => n.toLocaleString("en-US", { maximumFractionDigits: 2 });
const num = (v: unknown) => (v === "" || v === null || v === undefined ? null : Number(v));

// ---- one component, with its suppliers ----
const open = ref(false);
const form = ref<Component | null>(null);
type PriceRow = { id: string | null; supplier_id: string; price: number | string; includes_vat: boolean; is_primary: boolean };
const rows = ref<PriceRow[]>([]);
const history = ref<{ id: number; supplier_id: string; old_price: number | null; new_price: number; changed_at: string }[]>([]);
const saving = ref(false);

async function edit(c: Component | null) {
  form.value = c
    ? { ...c, categories: [...c.categories] }
    : { id: "", slot: slot.value === "all" ? "" : slot.value, categories: [category.value === "all" ? "on_grid" : category.value], brand: "", model: "", spec: "", unit: "pcs", origin: "", warranty: "1 year", rating: "", watts: null, kw: null, strings: null, min_kwp: null, max_kwp: null, markup_pct: null, vat_applies: true, is_default: false, active: true };
  rows.value = c ? prices.value.filter((p) => p.component_id === c.id).map((p) => ({ id: p.id, supplier_id: p.supplier_id, price: p.price, includes_vat: p.includes_vat, is_primary: p.is_primary })) : [];
  history.value = [];
  open.value = true;
  if (c) {
    const { data } = await supabase.from("component_price_history").select("id, supplier_id, old_price, new_price, changed_at").eq("component_id", c.id).order("changed_at", { ascending: false }).limit(20);
    history.value = data ?? [];
  }
}
function toggleCategory(value: string, on: boolean | "indeterminate") {
  const f = form.value!;
  f.categories = on === true ? [...f.categories, value] : f.categories.filter((x) => x !== value);
}
function addRow() {
  const free = suppliers.value.find((s) => !rows.value.some((r) => r.supplier_id === s.id));
  if (free) rows.value.push({ id: null, supplier_id: free.id, price: "", includes_vat: true, is_primary: rows.value.length === 0 });
}
function makePrimary(row: PriceRow) {
  for (const r of rows.value) r.is_primary = r === row;
}
function removeRow(i: number) {
  rows.value.splice(i, 1);
}
function failedWith(message: string) {
  saving.value = false;
  toast.add({ title: t("offers.saveFailed"), description: message, color: "error" });
}
async function save() {
  const f = form.value;
  if (!f || saving.value) return;
  if (!f.slot || !f.categories.length || !(f.brand.trim() || f.spec.trim())) {
    toast.add({ title: t("offers.catalog.needFields"), color: "error" });
    return;
  }
  saving.value = true;
  const { id, ...rest } = f;
  const values = {
    slot: rest.slot, categories: rest.categories, brand: rest.brand.trim(), model: rest.model?.trim() || null, spec: rest.spec.trim(),
    unit: rest.unit.trim(), origin: rest.origin.trim(), warranty: rest.warranty.trim(), rating: rest.rating?.trim() || null,
    watts: num(rest.watts), kw: num(rest.kw), strings: num(rest.strings), min_kwp: num(rest.min_kwp), max_kwp: num(rest.max_kwp),
    markup_pct: num(rest.markup_pct), vat_applies: rest.vat_applies, is_default: rest.is_default, active: rest.active,
  };
  const saved = id
    ? await supabase.from("pricing_components").update(values).eq("id", id).select("id").single()
    : await supabase.from("pricing_components").insert(values).select("id").single();
  if (saved.error) return failedWith(saved.error.message);
  const componentId = saved.data.id as string;
  f.id = componentId;
  // one default per line
  if (values.is_default) await supabase.from("pricing_components").update({ is_default: false }).eq("slot", values.slot).neq("id", componentId);
  const kept = rows.value.filter((r) => r.price !== "" && r.price !== null);
  const gone = prices.value.filter((p) => p.component_id === componentId && !kept.some((r) => r.id === p.id)).map((p) => p.id);
  if (gone.length) {
    const { error } = await supabase.from("component_prices").delete().in("id", gone);
    if (error) return failedWith(error.message);
  }
  // the primary one last, so that it stays the primary
  for (const r of [...kept].sort((a, b) => Number(a.is_primary) - Number(b.is_primary))) {
    const { error } = await supabase.from("component_prices").upsert({ component_id: componentId, supplier_id: r.supplier_id, price: Number(r.price), includes_vat: r.includes_vat, is_primary: r.is_primary }, { onConflict: "component_id,supplier_id" });
    if (error) return failedWith(error.message);
  }
  await refresh();
  saving.value = false;
  open.value = false;
  toast.add({ title: t("offers.catalog.saved"), color: "success" });
}
function closeModal() {
  open.value = false;
}
async function remove() {
  const f = form.value;
  if (!f?.id || !window.confirm(t("offers.catalog.deleteConfirm"))) return;
  const { error } = await supabase.from("pricing_components").delete().eq("id", f.id);
  if (error) return failedWith(error.message);
  await refresh();
  open.value = false;
}

// ---- a supplier's new price list ----
const supplier = ref<string | undefined>(suppliers.value[0]?.id);
const onlyHis = ref(true);
const changes = reactive<Record<string, string>>({});
const priceOf = (componentId: string) => prices.value.find((p) => p.component_id === componentId && p.supplier_id === supplier.value);
const listed = computed(() => shown.value.filter((c) => !onlyHis.value || priceOf(c.id) || changes[c.id] !== undefined));
const changed = computed(() => Object.entries(changes).filter(([id, v]) => v !== "" && Number(v) !== priceOf(id)?.price));
watch(supplier, () => {
  for (const k of Object.keys(changes)) delete changes[k];
});
function type(componentId: string, v: string | number) {
  changes[componentId] = String(v);
}
async function saveList() {
  if (!supplier.value || !changed.value.length || saving.value) return;
  saving.value = true;
  for (const [componentId, v] of changed.value) {
    const current = priceOf(componentId);
    const { error } = current
      ? await supabase.from("component_prices").update({ price: Number(v) }).eq("id", current.id)
      : await supabase.from("component_prices").insert({ component_id: componentId, supplier_id: supplier.value, price: Number(v) });
    if (error) return failedWith(error.message);
    delete changes[componentId];
  }
  await refresh();
  saving.value = false;
  toast.add({ title: t("offers.catalog.saved"), color: "success" });
}
async function makePrimaryNow(componentId: string) {
  const current = priceOf(componentId);
  if (!current) return;
  const { error } = await supabase.from("component_prices").update({ is_primary: true }).eq("id", current.id);
  if (error) return failedWith(error.message);
  await refresh();
}

const newSupplier = reactive({ name: "", phone: "" });
const adding = ref(false);
async function addSupplier() {
  if (!newSupplier.name.trim()) return;
  const { data, error } = await supabase.from("suppliers").insert({ name: newSupplier.name.trim(), phone: newSupplier.phone.trim() || null }).select("id").single();
  if (error) return failedWith(error.message);
  await refresh();
  supplier.value = data.id;
  onlyHis.value = false;
  newSupplier.name = "";
  newSupplier.phone = "";
  adding.value = false;
}
</script>

<template>
  <UDashboardPanel :ui="{ body: 'kords-canvas !p-3 sm:!p-6' }">
    <template #header>
      <UDashboardNavbar :title="t('offers.catalog.title')">
        <template #leading>
          <UDashboardSidebarCollapse />
        </template>
        <template #right>
          <UButton to="/crm/offers" color="neutral" variant="ghost" :label="t('offers.title')" />
          <UButton v-if="canEdit && tab === 'components'" icon="i-lucide-plus" :label="t('offers.catalog.add')" @click="edit(null)" />
        </template>
      </UDashboardNavbar>
    </template>

    <template #body>
      <UAlert v-if="error" color="error" variant="subtle" icon="i-lucide-triangle-alert" :title="t('offers.loadFailed')" :description="error.message" />
      <div v-else class="space-y-4">
        <div class="flex flex-wrap items-center gap-2">
          <UButton :variant="tab === 'components' ? 'solid' : 'outline'" :label="t('offers.catalog.components')" @click="show('components')" />
          <UButton :variant="tab === 'prices' ? 'solid' : 'outline'" :label="t('offers.catalog.prices')" @click="show('prices')" />
          <span class="mx-1 h-6 w-px bg-(--ui-border)" />
          <USelect v-model="category" :items="categoryItems" value-key="value" class="w-40" />
          <USelect v-model="slot" :items="slotItems" value-key="value" class="w-56" />
          <UInput v-model="search" icon="i-lucide-search" :placeholder="t('offers.catalog.search')" class="w-64" />
        </div>

        <!-- components -->
        <template v-if="tab === 'components'">
          <p v-if="!shown.length" class="py-16 text-center text-muted">{{ t("offers.catalog.empty") }}</p>
          <div v-else class="kords-card overflow-x-auto">
            <table class="w-full text-sm">
              <thead class="text-xs text-muted">
                <tr class="border-b border-default">
                  <th class="p-3 text-start">{{ t("offers.catalog.line") }}</th>
                  <th class="p-3 text-start">{{ t("offers.catalog.item") }}</th>
                  <th class="p-3 text-start">{{ t("offers.catalog.range") }}</th>
                  <th class="p-3 text-start">{{ t("offers.catalog.primary") }}</th>
                  <th class="p-3 text-start">{{ t("offers.catalog.price") }}</th>
                  <th class="p-3 text-start">{{ t("offers.catalog.markup") }}</th>
                  <th class="p-3 text-start">{{ t("offers.catalog.sellPrice") }}</th>
                  <th class="p-3" />
                </tr>
              </thead>
              <tbody>
                <tr v-for="c in shown" :key="c.id" class="border-b border-default last:border-0" :class="{ 'opacity-50': !c.active }">
                  <td class="p-3"><bdi dir="ltr">{{ slotName(c.slot) }}</bdi></td>
                  <td class="min-w-48 p-3 font-medium">
                    <bdi dir="ltr">{{ title(c) }}</bdi>
                    <UBadge v-if="!c.active" color="neutral" variant="subtle" size="sm" class="ms-2" :label="t('offers.catalog.inactive')" />
                  </td>
                  <td class="whitespace-nowrap p-3"><bdi dir="ltr">{{ range(c) }}</bdi></td>
                  <td class="p-3">
                    <span v-if="primaryOf(c.id)">{{ supplierName(primaryOf(c.id)!.supplier_id) }}</span>
                    <UBadge v-else color="warning" variant="subtle" :label="t('offers.catalog.noPrimary')" />
                  </td>
                  <td class="p-3"><bdi dir="ltr">{{ primaryOf(c.id) ? money(primaryOf(c.id)!.price) : "—" }}</bdi></td>
                  <td class="p-3"><bdi v-if="c.markup_pct !== null" dir="ltr">{{ c.markup_pct }}%</bdi><span v-else class="text-muted">{{ t("offers.catalog.bySize") }}</span></td>
                  <td class="p-3"><bdi dir="ltr">{{ sellOf(c) === null ? "—" : money(sellOf(c)!) }}</bdi></td>
                  <td class="p-3 text-end">
                    <UButton size="xs" color="neutral" variant="outline" :icon="canEdit ? 'i-lucide-pencil' : 'i-lucide-eye'" :aria-label="t('offers.catalog.edit')" @click="edit(c)" />
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        </template>

        <!-- a supplier's prices -->
        <template v-else>
          <div class="flex flex-wrap items-center gap-3">
            <USelectMenu v-model="supplier" :items="supplierItems" value-key="value" :placeholder="t('offers.catalog.chooseSupplier')" class="w-64" />
            <UButton v-if="canEdit" color="neutral" variant="outline" icon="i-lucide-plus" :label="t('offers.catalog.addSupplier')" @click="toggleAdding" />
            <UCheckbox v-model="onlyHis" :label="t('offers.catalog.onlyHis')" />
            <UButton v-if="canEdit" class="ms-auto" icon="i-lucide-save" :disabled="!changed.length" :loading="saving" :label="t('offers.catalog.saveChanges', { n: changed.length })" @click="saveList" />
          </div>
          <div v-if="adding" class="kords-card flex flex-wrap items-end gap-2 p-4">
            <UFormField :label="t('offers.catalog.supplierName')"><UInput v-model="newSupplier.name" class="w-56" /></UFormField>
            <UFormField :label="t('offers.catalog.phone')"><UInput v-model="newSupplier.phone" class="w-44" dir="ltr" /></UFormField>
            <UButton :label="t('offers.catalog.addSupplier')" :disabled="!newSupplier.name.trim()" @click="addSupplier" />
          </div>
          <p v-if="!listed.length" class="py-16 text-center text-muted">{{ t("offers.catalog.empty") }}</p>
          <div v-else class="kords-card overflow-x-auto">
            <table class="w-full text-sm">
              <thead class="text-xs text-muted">
                <tr class="border-b border-default">
                  <th class="p-3 text-start">{{ t("offers.catalog.line") }}</th>
                  <th class="p-3 text-start">{{ t("offers.catalog.item") }}</th>
                  <th class="p-3 text-start">{{ t("offers.catalog.price") }}</th>
                  <th class="p-3 text-start">{{ t("offers.date") }}</th>
                  <th class="p-3 text-start">{{ t("offers.catalog.primary") }}</th>
                </tr>
              </thead>
              <tbody>
                <tr v-for="c in listed" :key="c.id" class="border-b border-default last:border-0">
                  <td class="p-3"><bdi dir="ltr">{{ slotName(c.slot) }}</bdi></td>
                  <td class="p-3 font-medium"><bdi dir="ltr">{{ title(c) }}</bdi></td>
                  <td class="p-3">
                    <UInput :model-value="(changes[c.id] ?? priceOf(c.id)?.price ?? '') as never" type="number" min="0" step="any" :disabled="!canEdit || !supplier" class="w-36" :color="changed.some(([id]) => id === c.id) ? 'warning' : undefined" :highlight="changed.some(([id]) => id === c.id)" @update:model-value="(v: string | number) => type(c.id, v)" />
                  </td>
                  <td class="p-3 text-muted">{{ priceOf(c.id) ? formatDMY(priceOf(c.id)!.updated_at) : "—" }}</td>
                  <td class="p-3">
                    <UBadge v-if="priceOf(c.id)?.is_primary" color="success" variant="subtle" :label="t('offers.catalog.primary')" />
                    <UButton v-else-if="canEdit && priceOf(c.id)" size="xs" color="neutral" variant="outline" :label="t('offers.catalog.makePrimary')" @click="makePrimaryNow(c.id)" />
                    <span v-else class="text-muted">—</span>
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        </template>
      </div>

      <UModal v-model:open="open" :title="form?.id ? t('offers.catalog.edit') : t('offers.catalog.add')" :ui="{ content: 'max-w-3xl' }">
        <template #body>
          <div v-if="form" class="space-y-4">
            <div class="grid gap-3 sm:grid-cols-2">
              <UFormField :label="t('offers.catalog.line')" required><USelect v-model="form.slot" :items="slots" value-key="value" :disabled="!canEdit" class="w-full" /></UFormField>
              <UFormField :label="t('offers.catalog.categories')" required>
                <div class="flex flex-wrap gap-4 pt-1.5">
                  <UCheckbox v-for="c in categories" :key="c.value" :model-value="form.categories.includes(c.value)" :label="c.label" :disabled="!canEdit" @update:model-value="(v: boolean | 'indeterminate') => toggleCategory(c.value, v)" />
                </div>
              </UFormField>
              <UFormField :label="t('offers.catalog.brand')"><UInput v-model="form.brand" :disabled="!canEdit" class="w-full" dir="ltr" /></UFormField>
              <UFormField :label="t('offers.catalog.model')"><UInput v-model="form.model as string" :disabled="!canEdit" class="w-full" dir="ltr" /></UFormField>
              <UFormField :label="t('offers.catalog.spec')"><UInput v-model="form.spec" :disabled="!canEdit" class="w-full" dir="ltr" /></UFormField>
              <UFormField :label="t('offers.catalog.unit')"><UInput v-model="form.unit" :disabled="!canEdit" class="w-full" dir="ltr" /></UFormField>
              <UFormField :label="t('offers.catalog.origin')"><UInput v-model="form.origin" :disabled="!canEdit" class="w-full" dir="ltr" /></UFormField>
              <UFormField :label="t('offers.catalog.warrantyText')"><UInput v-model="form.warranty" :disabled="!canEdit" class="w-full" dir="ltr" /></UFormField>
              <UFormField v-if="form.slot === 'panels'" :label="t('offers.catalog.watts')"><UInput v-model.number="form.watts as number" type="number" :disabled="!canEdit" class="w-full" /></UFormField>
              <template v-if="form.slot === 'inverter'">
                <UFormField :label="t('offers.catalog.kw')"><UInput v-model.number="form.kw as number" type="number" step="any" :disabled="!canEdit" class="w-full" /></UFormField>
                <UFormField :label="t('offers.catalog.strings')"><UInput v-model.number="form.strings as number" type="number" :disabled="!canEdit" class="w-full" /></UFormField>
              </template>
              <UFormField v-if="['combiner', 'breaker'].includes(form.slot)" :label="t('offers.catalog.rating')"><UInput v-model="form.rating as string" :disabled="!canEdit" class="w-full" dir="ltr" /></UFormField>
              <UFormField :label="t('offers.catalog.minKwp')"><UInput v-model.number="form.min_kwp as number" type="number" step="any" :disabled="!canEdit" class="w-full" /></UFormField>
              <UFormField :label="t('offers.catalog.maxKwp')"><UInput v-model.number="form.max_kwp as number" type="number" step="any" :disabled="!canEdit" class="w-full" /></UFormField>
              <UFormField :label="t('offers.catalog.markup')" :help="t('offers.catalog.markupHint')"><UInput v-model.number="form.markup_pct as number" type="number" :placeholder="t('offers.catalog.bySize')" min="0" step="any" :disabled="!canEdit" class="w-full" /></UFormField>
            </div>
            <div class="flex flex-wrap gap-4">
              <UCheckbox v-model="form.vat_applies" :label="t('offers.catalog.vatApplies')" :disabled="!canEdit" />
              <UCheckbox v-model="form.is_default" :label="t('offers.catalog.isDefault')" :disabled="!canEdit" />
              <UCheckbox v-model="form.active" :label="t('offers.catalog.active')" :disabled="!canEdit" />
            </div>

            <div class="space-y-2 border-t border-default pt-3">
              <h4 class="text-sm font-semibold text-highlighted">{{ t("offers.catalog.suppliers") }}</h4>
              <div v-for="(r, i) in rows" :key="r.id ?? r.supplier_id" class="flex flex-wrap items-center gap-2">
                <USelect v-model="r.supplier_id" :items="supplierItems" value-key="value" :disabled="!canEdit || !!r.id" class="w-48" />
                <UInput v-model="r.price as number" type="number" min="0" step="any" :placeholder="t('offers.catalog.price')" :disabled="!canEdit" class="w-32" />
                <UCheckbox v-model="r.includes_vat" :label="t('offers.catalog.includesVat')" :disabled="!canEdit" />
                <UBadge v-if="r.is_primary" color="success" variant="subtle" :label="t('offers.catalog.primary')" />
                <UButton v-else-if="canEdit" size="xs" color="neutral" variant="outline" :label="t('offers.catalog.makePrimary')" @click="makePrimary(r)" />
                <UButton v-if="canEdit" color="error" variant="ghost" icon="i-lucide-trash-2" :aria-label="t('common.delete')" @click="removeRow(i)" />
              </div>
              <UButton v-if="canEdit && rows.length < suppliers.length" color="neutral" variant="outline" size="sm" icon="i-lucide-plus" :label="t('offers.catalog.addSupplierPrice')" @click="addRow" />
            </div>

            <div v-if="history.length" class="space-y-1 border-t border-default pt-3 text-xs text-muted">
              <h4 class="text-sm font-semibold text-highlighted">{{ t("offers.catalog.history") }}</h4>
              <p v-for="h in history" :key="h.id">
                {{ formatDMY(h.changed_at) }} · {{ supplierName(h.supplier_id) }} ·
                <bdi dir="ltr">{{ h.old_price === null ? "" : `${money(h.old_price)} → ` }}{{ money(h.new_price) }}</bdi>
              </p>
            </div>
          </div>
        </template>
        <template #footer>
          <div class="flex w-full justify-between gap-2">
            <UButton v-if="canEdit && form?.id" color="error" variant="ghost" icon="i-lucide-trash-2" :label="t('common.delete')" @click="remove" />
            <span v-else />
            <div class="flex gap-2">
              <UButton color="neutral" variant="ghost" :label="t('common.cancel')" @click="closeModal" />
              <UButton v-if="canEdit" icon="i-lucide-save" :label="t('common.save')" :loading="saving" @click="save" />
            </div>
          </div>
        </template>
      </UModal>
    </template>
  </UDashboardPanel>
</template>
