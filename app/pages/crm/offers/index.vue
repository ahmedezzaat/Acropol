<script setup lang="ts">
definePageMeta({ layout: "dashboard", crmPermission: { module: "crm_offers" } });

const { t } = useI18n();
const supabase = useSupabaseClient<any>();
const { hasPermission } = usePermissions();
const { canMakeAny } = useOfferTypes();
useHead({ title: computed(() => t("offers.title")) });

interface Row {
  id: string;
  seq: number;
  revision: number;
  category: string;
  deal_id: string;
  client_name: string;
  system_kwp: number;
  total: number;
  offer_date: string;
  created_by: string;
}
// row level security gives each person their own offers, a team leader the team's, "view all" everything
const { data: rows, error, status } = await useAsyncData("solar-offers", () =>
  fetchAll<Row>((from, to) =>
    supabase.from("solar_quotations").select("id, seq, revision, category, deal_id, client_name, system_kwp, total, offer_date, created_by").order("seq", { ascending: false }).order("revision", { ascending: false }).range(from, to),
  ),
);
const { data: people } = await useAsyncData("solar-offers-people", async () => (await supabase.from("profiles").select("id, full_name, email")).data ?? []);
const personName = (id: string) => {
  const p = (people.value as { id: string; full_name: string | null; email: string }[] | null)?.find((x) => x.id === id);
  return p?.full_name || p?.email || "—";
};

const search = ref("");
const shown = computed(() => {
  const q = search.value.trim().toLowerCase();
  if (!q) return rows.value ?? [];
  return (rows.value ?? []).filter((r) => r.client_name.toLowerCase().includes(q) || solarRef(r.seq, r.revision, r.category).toLowerCase().includes(q));
});
</script>

<template>
  <UDashboardPanel :ui="{ body: 'kords-canvas !p-3 sm:!p-6' }">
    <template #header>
      <UDashboardNavbar :title="t('offers.title')">
        <template #leading>
          <UDashboardSidebarCollapse />
        </template>
        <template #right>
          <UButton v-if="hasPermission('crm_offers', 'view_cost')" to="/crm/offers/catalog" color="neutral" variant="outline" icon="i-lucide-boxes" :label="t('offers.catalog.title')" />
          <UButton v-if="hasPermission('crm_offers', 'configure')" to="/crm/offers/heater-prices" color="neutral" variant="outline" icon="i-lucide-flame" :label="t('offers.heater.prices')" />
          <UButton v-if="hasPermission('crm_offers', 'configure')" to="/crm/offers/settings" color="neutral" variant="outline" icon="i-lucide-sliders-horizontal" :label="t('offers.settings')" />
          <UButton v-if="canMakeAny" to="/crm/offers/new" icon="i-lucide-plus" :label="t('offers.new')" />
        </template>
      </UDashboardNavbar>
    </template>

    <template #body>
      <UInput v-model="search" icon="i-lucide-search" :placeholder="t('offers.search')" class="mb-4 w-full sm:max-w-md" />
      <UAlert v-if="error" color="error" variant="subtle" icon="i-lucide-triangle-alert" :title="t('offers.loadFailed')" :description="error.message" class="mb-4" />
      <div v-else-if="status === 'pending'" class="flex justify-center py-16"><UIcon name="i-lucide-loader-2" class="size-6 animate-spin text-muted" /></div>
      <p v-else-if="!shown.length" class="py-16 text-center text-muted">{{ t("offers.empty") }}</p>
      <div v-else class="kords-card overflow-x-auto">
        <table class="w-full text-sm">
          <thead class="text-xs text-muted">
            <tr class="border-b border-default">
              <th class="p-3 text-start">{{ t("offers.number") }}</th>
              <th class="p-3 text-start">{{ t("offers.client") }}</th>
              <th class="p-3 text-start">{{ t("offers.system") }}</th>
              <th class="p-3 text-start">{{ t("offers.total") }}</th>
              <th class="p-3 text-start">{{ t("offers.date") }}</th>
              <th class="p-3 text-start">{{ t("offers.by") }}</th>
              <th class="p-3" />
            </tr>
          </thead>
          <tbody>
            <tr v-for="r in shown" :key="r.id" class="border-b border-default last:border-0">
              <td class="p-3 font-semibold"><ULink :to="`/print/solar-offer/${r.id}`" class="text-primary"><bdi dir="ltr">{{ solarRef(r.seq, r.revision, r.category) }}</bdi></ULink></td>
              <td class="p-3">{{ r.client_name }}</td>
              <td class="p-3">
                <span v-if="r.category === 'water_heater'">{{ t("offers.heater.summary", { litres: r.system_kwp }) }}</span>
                <bdi v-else dir="ltr">On-Grid {{ r.system_kwp }} kWp</bdi>
              </td>
              <td class="p-3"><bdi dir="ltr">{{ Number(r.total).toLocaleString("en-US") }}</bdi></td>
              <td class="p-3">{{ formatDMY(r.offer_date) }}</td>
              <td class="p-3">{{ personName(r.created_by) }}</td>
              <td class="p-3">
                <div class="flex justify-end gap-2">
                  <SaveOfferTemplate v-if="r.category !== 'water_heater'" :offer-id="r.id" size="xs" icon-only />
                  <UButton :to="`/print/solar-offer/${r.id}`" size="xs" color="neutral" variant="outline" icon="i-lucide-printer" :label="t('offers.open')" />
                  <UButton :to="`/crm/deals/${r.deal_id}`" size="xs" color="neutral" variant="ghost" icon="i-lucide-external-link" :aria-label="t('offers.deal')" />
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </template>
  </UDashboardPanel>
</template>
