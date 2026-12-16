<script setup lang="ts">
definePageMeta({ layout: "dashboard" });

const { hasAnyModulePermission, hasPermission, isAdmin, loaded, loadFailed } = usePermissions();
const supabase = useSupabaseClient();

async function signInAgain() {
  await supabase.auth.signOut();
  await navigateTo("/login");
}
const { t } = useI18n();

const visibleModules = computed(() =>
  MODULES.filter((m) => m.key !== "settings" && m.key !== "tasks" && m.key !== "leave" && m.resources.some((r) => hasAnyModulePermission(r.key))),
);
// A technician lands straight on their work orders instead of the module picker.
const me = useSupabaseUser();
const hasWorkOrders = computed(() => CONFIRMED_VISIT_ACTIONS.some((a) => hasPermission("cs_maintenance", a)));
watch(
  loaded,
  async (isLoaded) => {
    if (!isLoaded || !me.value || isAdmin.value || !hasWorkOrders.value) return;
    const { data } = await supabase.from("profiles").select("is_technician").eq("id", me.value.sub).maybeSingle();
    if (data?.is_technician) await navigateTo("/cs/confirmed-visits", { replace: true });
  },
  { immediate: true },
);
// the WhatsApp inbox: a tile with how many chats are unread
const canInbox = computed(() => isAdmin.value || hasAnyModulePermission("crm_chats"));
const { data: unread } = await useAsyncData("home-unread-chats", async () => {
  if (!canInbox.value) return 0;
  const { count } = await supabase.from("whatsapp_conversations").select("id", { count: "exact", head: true }).eq("unread", true);
  return count ?? 0;
});
const canOffers = computed(() => hasAnyModulePermission("crm_offers"));
const canSettings = computed(() => isAdmin.value || hasAnyModulePermission("settings"));
</script>

<template>
  <UDashboardPanel>
    <template #header>
      <UDashboardNavbar :title="t('home.title')">
        <template #leading>
          <UDashboardSidebarCollapse />
        </template>
      </UDashboardNavbar>
    </template>

    <template #body>
      <!-- drawn in the browser only: the server does not know the permissions, and the two would not match -->
      <ClientOnly>
      <div v-if="!loaded" class="flex justify-center py-16">
        <UIcon name="i-lucide-loader-2" class="size-6 animate-spin text-muted" />
      </div>

      <!-- The lookup itself failed (usually an expired session) — different from
      having no role, so say so and offer the fix. -->
      <div v-else-if="loadFailed" class="mx-auto max-w-md space-y-4 py-16 text-center">
        <p class="text-muted">{{ t("home.loadFailed") }}</p>
        <UButton icon="i-lucide-log-in" :label="t('home.signInAgain')" @click="signInAgain" />
      </div>

      <div v-else-if="visibleModules.length === 0 && !canSettings" class="py-16 text-center text-muted">
        {{ t("home.noAccess") }}
      </div>

      <div v-else class="grid grid-cols-2 gap-4 sm:grid-cols-3 md:grid-cols-4">
        <ULink
          v-for="module in visibleModules"
          :key="module.key"
          :to="module.route"
          class="flex flex-col items-center gap-3 rounded-lg border border-default p-6 text-center transition hover:border-primary hover:bg-elevated"
        >
          <UIcon :name="module.icon" class="size-8 text-primary" />
          <span class="font-medium text-highlighted">{{ t(module.labelKey) }}</span>
        </ULink>
        <ULink
          v-if="canOffers"
          to="/crm/offers"
          class="flex flex-col items-center gap-3 rounded-lg border border-default p-6 text-center transition hover:border-primary hover:bg-elevated"
        >
          <UIcon name="i-lucide-receipt-text" class="size-8 text-primary" />
          <span class="font-medium text-highlighted">{{ t("offers.title") }}</span>
        </ULink>
        <ULink
          v-if="canInbox"
          to="/crm/chats"
          class="relative flex flex-col items-center gap-3 rounded-lg border border-default p-6 text-center transition hover:border-primary hover:bg-elevated"
        >
          <UIcon name="i-simple-icons-whatsapp" class="size-8 text-primary" />
          <span class="font-medium text-highlighted">{{ t("chats.title") }}</span>
          <KBadge v-if="unread" :label="t('chats.unreadCount', { count: unread })" tone="primary" class="absolute end-3 top-3" />
        </ULink>
        <ULink
          to="/tasks"
          class="flex flex-col items-center gap-3 rounded-lg border border-default p-6 text-center transition hover:border-primary hover:bg-elevated"
        >
          <UIcon name="i-lucide-list-checks" class="size-8 text-primary" />
          <span class="font-medium text-highlighted">{{ t("tasks.title") }}</span>
        </ULink>
        <ULink
          to="/leave"
          class="flex flex-col items-center gap-3 rounded-lg border border-default p-6 text-center transition hover:border-primary hover:bg-elevated"
        >
          <UIcon name="i-lucide-calendar-heart" class="size-8 text-primary" />
          <span class="font-medium text-highlighted">{{ t("leave.title") }}</span>
        </ULink>
        <ULink
          v-if="canSettings"
          to="/admin"
          class="flex flex-col items-center gap-3 rounded-lg border border-default p-6 text-center transition hover:border-primary hover:bg-elevated"
        >
          <UIcon name="i-lucide-settings" class="size-8 text-primary" />
          <span class="font-medium text-highlighted">{{ t("nav.settings") }}</span>
        </ULink>
      </div>
        <template #fallback>
          <div class="flex justify-center py-16"><UIcon name="i-lucide-loader-2" class="size-6 animate-spin text-muted" /></div>
        </template>
      </ClientOnly>
    </template>
  </UDashboardPanel>
</template>
