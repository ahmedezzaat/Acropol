<script setup lang="ts">
import type { NavigationMenuItem } from "@nuxt/ui";

const supabase = useSupabaseClient();
const user = useSupabaseUser();
const { isAdmin, hasAnyModulePermission, hasPermission, loaded } = usePermissions();
// Carbon is the base for every screen; Kords adds the brand on top (app/assets/css/kords.css).
useHead({ htmlAttrs: { class: "carbon kords" } });
const { t } = useI18n();

const resourceRoutes: Record<string, string> = {
  crm_leads: "/crm/leads",
  crm_telesales: "/crm/telesales",
  crm_deals: "/crm/deals",
  crm_quotes: "/crm/quotes",
  crm_offers: "/crm/offers",
  crm_customers: "/crm/contracts",
  crm_visits: "/crm/visits",
  crm_chats: "/crm/chats",
  cs_customers: "/cs/customers",
  cs_maintenance: "/cs/maintenance",
};

// leads, deals, contracts, visits; anything else keeps its place after them
const CRM_MENU_ORDER = ["crm_telesales", "crm_leads", "crm_deals", "crm_customers", "crm_visits"];

const route = useRoute();

// The boards of the sub-workflows (e.g. the technical office), as links in the Technical office menu.
const workBoards = useState<{ id: string; name: string }[]>("work-boards", () => []);
async function loadWorkBoards() {
  if (!hasAnyModulePermission("crm_work")) {
    workBoards.value = [];
    return;
  }
  const { data } = await supabase.from("work_pipelines").select("id, name").order("sort_order");
  workBoards.value = data ?? [];
}
watch(loaded, (ready) => ready && loadWorkBoards(), { immediate: true });

// Loads this user's notifications and listens for new ones (toasts + panel).
useNotificationsRealtime();

// The sidebar is contextual: inside /crm it lists only CRM's pages, inside
// /admin only the settings pages, and on the home hub one link per area.
// The way back to Home is the app name in the sidebar header.
const accessibleModules = computed(() =>
  MODULES.filter((m) => m.key !== "settings" && m.key !== "tasks" && m.key !== "leave" && m.resources.some((r) => hasAnyModulePermission(r.key))),
);
const canSettings = computed(() => isAdmin.value || hasAnyModulePermission("settings"));

function moduleLinks(m: (typeof MODULES)[number]): NavigationMenuItem[] {
  // Quotes is temporarily hidden from navigation — see crm/deals/[id].vue
  // for the matching hide on the deal page. Price offers have their own tile on
  // the home page instead of a place in the CRM menu.
  const resourceLinks = m.resources
    // Leads has its own "view" permission for the tab.
    .filter((r) => (r.key === "crm_leads" ? hasPermission("crm_leads", "view") : hasAnyModulePermission(r.key)) && r.key !== "crm_quotes" && r.key !== "crm_offers" && r.key !== "crm_chats")
    // the order of the CRM menu: contracts, then visits (the others keep the order they have)
    .sort((x, y) => CRM_MENU_ORDER.indexOf(x.key) - CRM_MENU_ORDER.indexOf(y.key))
    // the customers permission now opens the contracts page, named "العقود" in the menu
    .map((r) => ({ label: r.key === "crm_customers" ? t("crm.contracts.title") : t(r.labelKey), to: resourceRoutes[r.key] }));
  if (m.key === "customer_service") {
    const customers = hasAnyModulePermission("cs_customers");
    return [
      ...(customers
        ? [
            { label: t("crm.dashboard.title"), to: "/cs/dashboard" },
            { label: t("cs.customers.title"), to: "/cs/customers" },
            { label: t("cs.installations.title"), to: "/cs/installations" },
            { label: t("cs.quotations.title"), to: "/cs/quotations" },
          ]
        : []),
      ...(MAINTENANCE_FULL_ACTIONS.some((a) => hasPermission("cs_maintenance", a)) ? [{ label: t("cs.maintenance.title"), to: "/cs/maintenance" }] : []),
      ...(CONFIRMED_VISIT_ACTIONS.some((a) => hasPermission("cs_maintenance", a))
        ? [{ label: t("cs.confirmedVisits.title"), to: "/cs/confirmed-visits" }]
        : []),
      ...([...CONFIRMED_VISIT_ACTIONS, "complete"].some((a) => hasPermission("cs_maintenance", a)) ? [{ label: t("cs.workOrders.list"), to: "/cs/work-orders" }] : []),
      ...(hasAnyModulePermission("cs_spare_parts") ? [{ label: t("cs.spareParts.title"), to: "/cs/spare-parts" }] : []),
      ...(hasAnyModulePermission("cs_visit_costs") ? [{ label: t("cs.visitCosts.title"), to: "/cs/visit-costs" }] : []),
      ...(REPORTS.some((r) => hasPermission("reports", r.key)) ? [{ label: t("reports.title"), to: "/cs/reports" }] : []),
    ];
  }
  if (m.key === "technical_office") {
    return workBoards.value
      .filter((b) => hasPermission("crm_work", "view") || hasPermission("crm_work", b.id))
      .map((b) => ({ label: b.name, to: `/technical-office/${b.id}` }));
  }
  if (m.key !== "crm") return resourceLinks;
  // the follow-up list sits under the deals it is about
  const at = resourceLinks.findIndex((l) => l.to === "/crm/deals");
  if (at >= 0) resourceLinks.splice(at + 1, 0, { label: t("followUp.title"), to: "/crm/follow-up" });
  return [
    { label: t("crm.dashboard.title"), to: "/crm/dashboard" },
    ...resourceLinks,
    ...(hasAnyModulePermission("crm_deals") ? [{ label: t("crm.calendar.title"), to: "/crm/calendar" }] : []),
  ];
}

const settingsLinks = computed<NavigationMenuItem[]>(() =>
  SETTINGS_ITEMS.filter((i) => hasPermission("settings", i.key)).map((i) => ({ label: t(i.titleKey), icon: i.icon, to: i.path })),
);

const items = computed<NavigationMenuItem[][]>(() => {
  // Permissions load asynchronously — render nothing until they have, so the
  // home-hub fallback below doesn't flash on a hard load of a CRM page.
  if (!loaded.value) return [[]];
  const path = route.path;

  if (path === "/admin" || path.startsWith("/admin/")) return [settingsLinks.value];

  const activeModule = accessibleModules.value.find((m) => path === m.route || path.startsWith(`${m.route}/`));
  // leave is for everyone: its link stays in the menu of every module (tasks are reached from the home page)
  if (activeModule) return [[...moduleLinks(activeModule), { label: t("leave.title"), icon: "i-lucide-calendar-heart", to: "/leave" }]];

  return [
    [
      { label: t("nav.home"), icon: "i-lucide-house", to: "/" },
      { label: t("leave.title"), icon: "i-lucide-calendar-heart", to: "/leave" },
      ...accessibleModules.value.map((m) => ({ label: t(m.labelKey), icon: m.icon, to: m.route })),
      ...(canSettings.value ? [{ label: t("nav.settings"), icon: "i-lucide-settings", to: "/admin" }] : []),
    ],
  ];
});

async function signOut() {
  await supabase.auth.signOut();
  await navigateTo("/login");
}
</script>

<template>
  <UDashboardGroup>
    <UDashboardSidebar collapsible resizable>
      <template #header="{ collapsed }">
        <div class="flex w-full items-center justify-between gap-2">
          <NuxtLink to="/" class="truncate font-semibold text-highlighted">
            {{ collapsed ? t("nav.appName").charAt(0) : t("nav.appName") }}
          </NuxtLink>
          <div v-if="!collapsed" class="flex items-center">
            <NotificationBell />
            <UButton
              v-if="hasAnyModulePermission('crm_deals')"
              icon="i-lucide-calendar"
              :aria-label="t('crm.calendar.title')"
              color="neutral"
              variant="ghost"
              to="/crm/calendar"
            />
          </div>
        </div>
      </template>

      <template #default="{ collapsed }">
        <UNavigationMenu
          :collapsed="collapsed"
          :items="items"
          orientation="vertical"
        />
      </template>

      <template #footer="{ collapsed }">
        <div class="w-full space-y-2">
          <div class="flex w-full items-center gap-2" :class="collapsed && 'justify-center'">
            <UAvatar :alt="user?.email ?? ''" size="sm" />
            <span v-if="!collapsed" class="truncate text-sm text-muted">{{ user?.email }}</span>
          </div>
          <!-- Always visible at the bottom of the menu, a full-width button with its label -->
          <UButton
            icon="i-lucide-log-out"
            :label="collapsed ? undefined : t('nav.signOut')"
            :aria-label="t('nav.signOut')"
            :title="t('nav.signOut')"
            color="error"
            variant="soft"
            size="lg"
            block
            @click="signOut"
          />
        </div>
      </template>
    </UDashboardSidebar>

    <slot />

    <!-- On phones the sidebar is tucked behind the menu button, so the bell
    also floats in the corner. -->
    <div class="fixed bottom-4 end-4 z-40 flex items-center border border-default bg-default shadow-md lg:hidden">
      <NotificationBell />
      <UButton icon="i-lucide-log-out" color="error" variant="ghost" size="lg" :aria-label="t('nav.signOut')" :title="t('nav.signOut')" @click="signOut" />
    </div>
    <NotificationPanel />
  </UDashboardGroup>
</template>
