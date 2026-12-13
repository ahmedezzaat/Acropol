<script setup lang="ts">
// The chats between the staff's linked company numbers and registered clients. Administrators only (the database
// refuses anyone else); not listed in any menu, reached by its address.
definePageMeta({
  layout: "dashboard",
  middleware: async () => {
    const { isAdmin, loaded, load } = usePermissions();
    if (!loaded.value) await load();
    if (!isAdmin.value) return navigateTo("/403");
  },
});

const { t, locale } = useI18n();
const supabase = useSupabaseClient<any>();
useHead({ title: computed(() => t("staffChats.title")) });

interface Chat { user_id: string; staff: string; digits: string; contact: string; lead_id: string | null; customer_id: string | null; total: number; last_at: string; last_body: string }
interface Message { id: number; out: boolean; body: string; media_path: string | null; media_type: string | null; media_name: string | null; sent_at: string; url?: string }

const { data: chats, status, refresh } = await useAsyncData("staff-chats", () =>
  fetchAll<Chat>((a, b) => supabase.rpc("wa_staff_chats").range(a, b) as never),
);
const staff = ref("all");
const search = ref("");
const staffItems = computed(() => [
  { value: "all", label: t("staffChats.allStaff") },
  ...[...new Map((chats.value ?? []).map((c) => [c.user_id, c.staff])).entries()].map(([value, label]) => ({ value, label })),
]);
const shown = computed(() => {
  const q = search.value.trim().toLowerCase();
  return (chats.value ?? []).filter((c) => (staff.value === "all" || c.user_id === staff.value) && (!q || c.contact.toLowerCase().includes(q) || c.digits.includes(q)));
});

const PAGE = 100;
const open = shallowRef<Chat | null>(null);
const messages = ref<Message[]>([]);
const more = ref(false);
const loading = ref(false);
const scroller = ref<HTMLElement | null>(null);

// newest first from the database, shown oldest at the top
async function loadMessages(chat: Chat, from: number) {
  loading.value = true;
  const { data } = await supabase
    .from("wa_staff_messages")
    .select("id, out, body, media_path, media_type, media_name, sent_at")
    .eq("user_id", chat.user_id)
    .eq("digits", chat.digits)
    .order("sent_at", { ascending: false })
    .order("id", { ascending: false })
    .range(from, from + PAGE - 1);
  const rows = ((data ?? []) as Message[]).reverse();
  const paths = rows.map((r) => r.media_path).filter(Boolean) as string[];
  if (paths.length) {
    const { data: signed } = await supabase.storage.from("wa-staff").createSignedUrls(paths, 3600);
    for (const r of rows) r.url = signed?.find((s) => s.path === r.media_path)?.signedUrl ?? undefined;
  }
  loading.value = false;
  // another chat was picked meanwhile
  if (open.value !== chat) return;
  more.value = rows.length === PAGE;
  messages.value = from ? [...rows, ...messages.value] : rows;
}
async function pick(chat: Chat) {
  open.value = chat;
  messages.value = [];
  await loadMessages(chat, 0);
  await nextTick();
  scroller.value?.scrollTo({ top: scroller.value.scrollHeight });
}
const kind = (m: Message) => (m.media_type ?? "").split("/")[0];
</script>

<template>
  <UDashboardPanel :ui="{ body: 'kords-canvas !p-3 sm:!p-6' }">
    <template #header>
      <UDashboardNavbar :title="t('staffChats.title')">
        <template #leading>
          <UDashboardSidebarCollapse />
        </template>
        <template #right>
          <UButton icon="i-lucide-refresh-cw" color="neutral" variant="ghost" :loading="status === 'pending'" :aria-label="t('staffChats.title')" @click="() => { refresh(); }" />
        </template>
      </UDashboardNavbar>
    </template>
    <template #body>
      <div class="grid gap-4 lg:grid-cols-[22rem_1fr]">
        <div class="space-y-2" :class="open ? 'hidden lg:block' : ''">
          <USelect v-model="staff" :items="staffItems" class="w-full" />
          <UInput v-model="search" icon="i-lucide-search" :placeholder="t('staffChats.search')" class="w-full" />
          <p v-if="!shown.length" class="py-6 text-center text-sm text-muted">{{ t("staffChats.empty") }}</p>
          <div class="max-h-[70vh] space-y-2 overflow-y-auto">
            <button
              v-for="c in shown"
              :key="c.user_id + c.digits"
              type="button"
              class="block w-full rounded-lg border bg-default p-3 text-start"
              :class="open?.user_id === c.user_id && open?.digits === c.digits ? 'border-primary' : 'border-default'"
              @click="() => { pick(c); }"
            >
              <span class="flex items-center justify-between gap-2">
                <span class="truncate font-medium text-highlighted">{{ c.contact }}</span>
                <span class="shrink-0 text-xs text-muted">{{ formatDMY(c.last_at) }}</span>
              </span>
              <span class="block truncate text-xs text-muted">{{ c.staff }} · {{ c.total }}</span>
              <span class="block truncate text-sm text-muted">{{ c.last_body }}</span>
            </button>
          </div>
        </div>

        <div v-if="open" class="flex min-w-0 flex-col rounded-lg border border-default bg-default">
          <div class="flex items-center gap-2 border-b border-default p-3">
            <UButton class="lg:hidden" icon="i-lucide-arrow-right" color="neutral" variant="ghost" :aria-label="t('staffChats.pick')" @click="() => { open = null; }" />
            <div class="min-w-0 flex-1">
              <p class="truncate font-medium text-highlighted">{{ open.contact }} <bdi dir="ltr" class="text-xs text-muted">+{{ open.digits }}</bdi></p>
              <p class="text-xs text-muted">{{ open.staff }}</p>
            </div>
            <ULink v-if="open.customer_id || open.lead_id" :to="open.customer_id ? `/crm/customers/${open.customer_id}` : `/crm/leads/${open.lead_id}`" class="text-sm text-primary">{{ t("staffChats.openClient") }}</ULink>
          </div>
          <div ref="scroller" class="max-h-[65vh] space-y-2 overflow-y-auto p-3">
            <div v-if="more" class="text-center">
              <UButton size="xs" color="neutral" variant="soft" :loading="loading" :label="t('staffChats.older')" @click="() => { loadMessages(open!, messages.length); }" />
            </div>
            <!-- ours on the right, the client's on the left, in both directions of the page -->
            <div v-for="m in messages" :key="m.id" dir="ltr" class="flex" :class="m.out ? 'justify-end' : 'justify-start'">
              <div class="max-w-[80%] rounded-lg px-3 py-2 text-sm" :class="m.out ? 'bg-primary/10' : 'bg-elevated'">
                <img v-if="m.url && kind(m) === 'image'" :src="m.url" alt="" class="mb-1 max-h-64 rounded" />
                <audio v-else-if="m.url && kind(m) === 'audio'" :src="m.url" controls class="mb-1 max-w-full" />
                <video v-else-if="m.url && kind(m) === 'video'" :src="m.url" controls class="mb-1 max-h-64 rounded" />
                <a v-else-if="m.url" :href="m.url" target="_blank" rel="noopener" class="mb-1 flex items-center gap-1 text-primary">
                  <UIcon name="i-lucide-paperclip" />{{ m.media_name || t("staffChats.file") }}
                </a>
                <p v-if="m.body" dir="auto" class="whitespace-pre-wrap break-words">{{ m.body }}</p>
                <p class="mt-1 text-[11px] text-muted">{{ formatDMYTime(m.sent_at, locale) }}</p>
              </div>
            </div>
          </div>
        </div>
        <p v-else class="hidden self-center text-center text-sm text-muted lg:block">{{ t("staffChats.pick") }}</p>
      </div>
    </template>
  </UDashboardPanel>
</template>
