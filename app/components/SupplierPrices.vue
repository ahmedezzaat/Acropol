<script setup lang="ts">
// Suppliers (add, edit, delete) and one supplier's prices: list price and discount per product, typed here or
// applied to everything listed at once. The database works out the net price and which supplier is cheapest.
interface Item { id: string; line: string; name: string }
interface Price { id: string; component_id: string; supplier_id: string; price: number; list_price: number | null; discount_pct: number; is_primary: boolean; updated_at: string }
interface Supplier { id: string; name: string; phone: string | null; notes: string | null }
const props = defineProps<{ items: Item[]; prices: Price[]; suppliers: Supplier[]; canEdit: boolean }>();
const emit = defineEmits<{ saved: [] }>();

const { t } = useI18n();
const toast = useToast();
const supabase = useSupabaseClient<any>();
const money = (n: number) => n.toLocaleString("en-US", { maximumFractionDigits: 2 });
const fail = (message: string): void => {
  toast.add({ title: t("offers.saveFailed"), description: message, color: "error" });
};

// ---- the suppliers ----
const supplier = ref<string | undefined>(props.suppliers[0]?.id);
const current = computed(() => props.suppliers.find((s) => s.id === supplier.value));
const supplierItems = computed(() => props.suppliers.map((s) => ({ label: s.name, value: s.id })));
const form = ref<{ id: string; name: string; phone: string; notes: string } | null>(null);
const onlyHis = ref(true);
function addSupplier() {
  form.value = { id: "", name: "", phone: "", notes: "" };
}
function editSupplier() {
  const s = current.value;
  if (s) form.value = { id: s.id, name: s.name, phone: s.phone ?? "", notes: s.notes ?? "" };
}
function closeForm() {
  form.value = null;
}
async function saveSupplier() {
  const f = form.value;
  if (!f?.name.trim()) return;
  const values = { name: f.name.trim(), phone: f.phone.trim() || null, notes: f.notes.trim() || null };
  const { data, error } = f.id
    ? await supabase.from("suppliers").update(values).eq("id", f.id).select("id").single()
    : await supabase.from("suppliers").insert(values).select("id").single();
  if (error) return fail(error.message);
  form.value = null;
  emit("saved");
  if (!f.id) onlyHis.value = false;
  await nextTick();
  supplier.value = data.id;
}
const deleteOpen = ref(false);
const deleting = ref(false);
const count = computed(() => props.prices.filter((p) => p.supplier_id === supplier.value).length);
function askDelete() {
  deleteOpen.value = true;
}
async function removeSupplier() {
  deleting.value = true;
  const { error } = await supabase.rpc("supplier_delete", { p_supplier: supplier.value });
  deleting.value = false;
  if (error) return fail(error.message);
  deleteOpen.value = false;
  supplier.value = props.suppliers.find((s) => s.id !== supplier.value)?.id;
  emit("saved");
}

// ---- this supplier's prices ----
const priceOf = (id: string) => props.prices.find((p) => p.component_id === id && p.supplier_id === supplier.value);
const changes = reactive<Record<string, { list?: string; discount?: string }>>({});
function clearChanges() {
  for (const k of Object.keys(changes)) delete changes[k];
}
watch(supplier, clearChanges);
const listOf = (id: string) => changes[id]?.list ?? String(priceOf(id)?.list_price ?? priceOf(id)?.price ?? "");
const discountOf = (id: string) => changes[id]?.discount ?? String(priceOf(id)?.discount_pct ?? "");
const netOf = (id: string) => (listOf(id) === "" ? null : Number(listOf(id)) * (1 - (Number(discountOf(id)) || 0) / 100));
function type(id: string, field: "list" | "discount", v: string | number) {
  changes[id] = { ...changes[id], [field]: String(v) };
}
const changed = computed(() =>
  Object.keys(changes).filter((id) => {
    const p = priceOf(id);
    if (listOf(id) === "") return false;
    return !p || Number(listOf(id)) !== Number(p.list_price ?? p.price) || (Number(discountOf(id)) || 0) !== Number(p.discount_pct);
  }),
);
const invalid = computed(() => changed.value.some((id) => Number(listOf(id)) < 0 || Number(discountOf(id)) < 0 || Number(discountOf(id)) > 100));
const listed = computed(() => props.items.filter((c) => !onlyHis.value || priceOf(c.id) || changes[c.id]));

// the same change on every listed product this supplier has a price for; nothing is saved until "save"
const bulkDiscount = ref("");
const bulkRaise = ref("");
function applyDiscount() {
  if (bulkDiscount.value === "") return;
  for (const c of listed.value) if (listOf(c.id) !== "") type(c.id, "discount", bulkDiscount.value);
}
function applyRaise() {
  const pct = Number(bulkRaise.value);
  if (!pct) return;
  for (const c of listed.value) {
    const p = priceOf(c.id);
    if (p) type(c.id, "list", Math.round(Number(p.list_price ?? p.price) * (1 + pct / 100) * 100) / 100);
  }
}

const saving = ref(false);
async function save() {
  if (!supplier.value || !changed.value.length || invalid.value || saving.value) return;
  saving.value = true;
  const rows = changed.value.map((id) => ({ component_id: id, list_price: Number(listOf(id)), discount_pct: Number(discountOf(id)) || 0 }));
  const { error } = await supabase.rpc("supplier_prices_save", { p_supplier: supplier.value, p_rows: rows });
  saving.value = false;
  if (error) return fail(error.message);
  clearChanges();
  bulkDiscount.value = "";
  bulkRaise.value = "";
  emit("saved");
  toast.add({ title: t("offers.catalog.saved"), color: "success" });
}
</script>

<template>
  <div class="space-y-4">
    <div class="flex flex-wrap items-center gap-2">
      <USelectMenu v-model="supplier" :items="supplierItems" value-key="value" :placeholder="t('offers.catalog.chooseSupplier')" class="w-64" />
      <template v-if="canEdit">
        <UButton color="neutral" variant="outline" icon="i-lucide-plus" :label="t('offers.catalog.addSupplier')" @click="addSupplier" />
        <UButton v-if="current" color="neutral" variant="ghost" icon="i-lucide-pencil" :aria-label="t('offers.catalog.editSupplier')" @click="editSupplier" />
        <UButton v-if="current" color="error" variant="ghost" icon="i-lucide-trash-2" :aria-label="t('offers.catalog.deleteSupplier')" @click="askDelete" />
      </template>
      <span v-if="current?.phone" class="text-sm text-muted" dir="ltr">{{ current.phone }}</span>
      <UCheckbox v-model="onlyHis" :label="t('offers.catalog.onlyHis')" />
    </div>
    <p class="text-sm text-muted">{{ t("offers.catalog.bestRule") }}</p>
    <p v-if="current?.notes" class="text-sm text-muted">{{ current.notes }}</p>

    <div v-if="canEdit && current" class="kords-card flex flex-wrap items-end gap-4 p-4">
      <UFormField :label="t('offers.catalog.bulkDiscount', { n: listed.length })">
        <div class="flex gap-2">
          <UInput v-model="bulkDiscount" type="number" min="0" max="100" step="any" class="w-24" />
          <UButton color="neutral" variant="outline" :label="t('offers.catalog.apply')" :disabled="bulkDiscount === ''" @click="applyDiscount" />
        </div>
      </UFormField>
      <UFormField :label="t('offers.catalog.bulkRaise')">
        <div class="flex gap-2">
          <UInput v-model="bulkRaise" type="number" step="any" class="w-24" />
          <UButton color="neutral" variant="outline" :label="t('offers.catalog.apply')" :disabled="!bulkRaise" @click="applyRaise" />
        </div>
      </UFormField>
      <div class="ms-auto flex flex-wrap items-center gap-3">
        <UButton v-if="changed.length" color="neutral" variant="ghost" :label="t('common.cancel')" @click="clearChanges" />
        <UButton icon="i-lucide-save" :disabled="!changed.length || invalid" :loading="saving" :label="t('offers.catalog.saveChanges', { n: changed.length })" @click="save" />
      </div>
    </div>

    <p v-if="!listed.length" class="py-16 text-center text-muted">{{ t("offers.catalog.empty") }}</p>
    <div v-else class="kords-card overflow-x-auto">
      <table class="w-full text-sm">
        <thead class="text-xs text-muted">
          <tr class="border-b border-default">
            <th class="p-3 text-start">{{ t("offers.catalog.line") }}</th>
            <th class="p-3 text-start">{{ t("offers.catalog.item") }}</th>
            <th class="p-3 text-start">{{ t("offers.catalog.listPrice") }}</th>
            <th class="p-3 text-start">{{ t("offers.catalog.discount") }}</th>
            <th class="p-3 text-start">{{ t("offers.catalog.netPrice") }}</th>
            <th class="p-3 text-start">{{ t("offers.date") }}</th>
            <th class="p-3 text-start">{{ t("offers.catalog.primary") }}</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="c in listed" :key="c.id" class="border-b border-default last:border-0" :class="{ 'bg-warning/5': changed.includes(c.id) }">
            <td class="p-3"><bdi dir="ltr">{{ c.line }}</bdi></td>
            <td class="min-w-48 p-3 font-medium"><bdi dir="ltr">{{ c.name }}</bdi></td>
            <td class="p-3"><UInput :model-value="listOf(c.id) as never" type="number" min="0" step="any" :disabled="!canEdit || !supplier" class="w-32" @update:model-value="(v: string | number) => type(c.id, 'list', v)" /></td>
            <td class="p-3"><UInput :model-value="discountOf(c.id) as never" type="number" min="0" max="100" step="any" :disabled="!canEdit || !supplier" class="w-20" @update:model-value="(v: string | number) => type(c.id, 'discount', v)" /></td>
            <td class="p-3 font-semibold"><bdi dir="ltr">{{ netOf(c.id) === null ? "—" : money(netOf(c.id)!) }}</bdi></td>
            <td class="p-3 text-muted">{{ priceOf(c.id) ? formatDMY(priceOf(c.id)!.updated_at) : "—" }}</td>
            <td class="p-3">
              <UBadge v-if="priceOf(c.id)?.is_primary" color="success" variant="subtle" :label="t('offers.catalog.primary')" />
              <span v-else class="text-muted">—</span>
            </td>
          </tr>
        </tbody>
      </table>
    </div>

    <UModal :open="!!form" :title="form?.id ? t('offers.catalog.editSupplier') : t('offers.catalog.addSupplier')" @update:open="(v: boolean) => { if (!v) closeForm(); }">
      <template #body>
        <div v-if="form" class="space-y-3">
          <UFormField :label="t('offers.catalog.supplierName')" required><UInput v-model="form.name" class="w-full" /></UFormField>
          <UFormField :label="t('offers.catalog.phone')"><UInput v-model="form.phone" class="w-full" dir="ltr" /></UFormField>
          <UFormField :label="t('offers.catalog.notes')"><UTextarea v-model="form.notes" class="w-full" /></UFormField>
        </div>
      </template>
      <template #footer>
        <div class="flex w-full justify-end gap-2">
          <UButton color="neutral" variant="ghost" :label="t('common.cancel')" @click="closeForm" />
          <UButton icon="i-lucide-save" :label="t('common.save')" :disabled="!form?.name.trim()" @click="saveSupplier" />
        </div>
      </template>
    </UModal>

    <KDeleteConfirmation
      v-model:open="deleteOpen"
      :title="t('offers.catalog.deleteSupplier')"
      :message="t('offers.catalog.deleteSupplierConfirm', { name: current?.name ?? '', n: count })"
      :loading="deleting"
      @confirm="removeSupplier"
    />
  </div>
</template>
