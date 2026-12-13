<script setup lang="ts">
definePageMeta({ layout: "dashboard" });

const { t } = useI18n();
const { hasAnyModulePermission, hasPermission, loaded, load } = usePermissions();
if (!loaded.value) await load();

const routeByResource: Record<string, string> = {
  crm_leads: "/crm/leads",
  crm_deals: "/crm/deals",
  crm_quotes: "/crm/quotes",
  crm_offers: "/crm/offers",
  crm_customers: "/crm/contracts",
  crm_chats: "/crm/chats",
};

const crmModule = findModule("crm")!;
// Deals is the CRM landing page; anyone without access to it lands on the
// first CRM section they can open.
const firstAccessible =
  crmModule.resources.find((r) => r.key === "crm_deals" && hasAnyModulePermission(r.key)) ??
  crmModule.resources.find((r) => (r.key === "crm_leads" ? hasPermission("crm_leads", "view") : hasAnyModulePermission(r.key)));

if (firstAccessible) {
  await navigateTo(routeByResource[firstAccessible.key], { replace: true });
}
</script>

<template>
  <UDashboardPanel>
    <template #header>
      <UDashboardNavbar :title="t('modules.crm.label')">
        <template #leading>
          <UDashboardSidebarCollapse />
        </template>
      </UDashboardNavbar>
    </template>
    <template #body>
      <div class="py-16 text-center text-muted">
        {{ t("crm.noAccess") }}
      </div>
    </template>
  </UDashboardPanel>
</template>
