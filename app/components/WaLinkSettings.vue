<script setup lang="ts">
// Settings -> Integrations: which staff must link their own WhatsApp before using the system.
const { t } = useI18n();
const toast = useToast();

interface Person { id: string; name: string; required: boolean; number: string | null; status: string | null }
const { data, status, refresh } = await useFetch<{ me: string; reachable: boolean; people: Person[] }>("/api/admin/wa-links", { server: false, lazy: true });
const search = ref("");
const shown = computed(() => (data.value?.people ?? []).filter((p) => p.name.toLowerCase().includes(search.value.trim().toLowerCase())).sort((a, b) => Number(b.required) - Number(a.required)));
const busy = ref("");
async function set(p: Person, required: boolean) {
  busy.value = p.id;
  try {
    await $fetch("/api/admin/wa-links", { method: "POST", body: { userId: p.id, required } });
    await refresh();
  } catch (e: any) {
    toast.add({ title: t("waLink.saveFailed"), description: e?.data?.statusMessage ?? e?.message, color: "error" });
  }
  busy.value = "";
}
</script>

<template>
  <UPageCard :title="t('waLink.settingsTitle')" :description="t('waLink.settingsHint')">
    <UAlert v-if="data && !data.reachable" color="warning" variant="subtle" :title="t('waLink.unreachable')" />
    <p v-if="status === 'pending' && !data" class="text-sm text-muted">…</p>
    <template v-else>
      <UInput v-model="search" icon="i-lucide-search" :placeholder="t('waLink.search')" class="w-full sm:w-64" />
      <div class="max-h-96 divide-y divide-default overflow-y-auto">
        <div v-for="p in shown" :key="p.id" class="flex items-center gap-3 py-2">
          <USwitch :model-value="p.required" :disabled="busy === p.id || p.id === data?.me" :loading="busy === p.id" :aria-label="p.name" @update:model-value="(v: boolean) => set(p, v)" />
          <span class="min-w-0 flex-1 truncate">{{ p.name }}</span>
          <bdi v-if="p.number" dir="ltr" class="text-xs text-muted">+{{ p.number }}</bdi>
          <UBadge v-if="p.required" :color="p.status === 'WORKING' ? 'success' : 'warning'" variant="subtle" :label="p.status === 'WORKING' ? t('waLink.linked') : t('waLink.notLinked')" />
        </div>
      </div>
    </template>
  </UPageCard>
</template>
