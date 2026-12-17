<script setup lang="ts">
// "A deal withdrawn from a sales agent cannot be given to the same agent again": the admin decides how the rule works.
// The database enforces it (deals trigger), these are its settings.
const supabase = useSupabaseClient();
const toast = useToast();
const { t } = useI18n();

interface Settings { enabled: boolean; include_manual: boolean; scope: "deal" | "contact"; admin_override: boolean; override_users: string[]; count_from: string | null }
const { data: saved, refresh } = useAsyncData<Settings | null>("admin-withdraw-settings", async () => {
  const { data } = await supabase.from("deal_withdraw_settings").select("enabled, include_manual, scope, admin_override, override_users, count_from").eq("id", true).maybeSingle();
  return (data as Settings | null) ?? null;
});
const form = reactive({ enabled: true, include_manual: false, scope: "deal" as "deal" | "contact", admin_override: false, override_users: [] as string[], includePast: true });
// the people who may assign a withdrawn deal back without being admins
const { data: people } = useAsyncData("admin-withdraw-people", async () => {
  const { data } = await supabase.from("profiles").select("id, full_name, email").eq("is_active", true).order("full_name");
  return (data ?? []) as { id: string; full_name: string | null; email: string }[];
});
const peopleItems = computed(() => (people.value ?? []).map((p) => ({ label: p.full_name || p.email, value: p.id })));
watch(
  saved,
  (s) => {
    if (!s) return;
    Object.assign(form, { enabled: s.enabled, include_manual: s.include_manual, scope: s.scope, admin_override: s.admin_override, override_users: [...s.override_users], includePast: s.count_from === null });
  },
  { immediate: true },
);
const countsItems = computed(() => [
  { label: t("admin.withdraw.autoOnly"), value: false },
  { label: t("admin.withdraw.autoAndManual"), value: true },
]);
const scopeItems = computed(() => [
  { label: t("admin.withdraw.scopeDeal"), value: "deal" },
  { label: t("admin.withdraw.scopeContact"), value: "contact" },
]);

const saving = ref(false);
async function save() {
  if (!saved.value) return;
  saving.value = true;
  const { data, error } = await supabase
    .from("deal_withdraw_settings")
    .update({
      enabled: form.enabled,
      include_manual: form.include_manual,
      scope: form.scope,
      admin_override: form.admin_override,
      override_users: form.override_users,
      // "past ones too": no starting point. Switching it off starts counting now (an earlier start is kept).
      count_from: form.includePast ? null : (saved.value.count_from ?? new Date().toISOString()),
      updated_at: new Date().toISOString(),
    })
    .eq("id", true)
    .select("id");
  saving.value = false;
  if (error || !data?.length) {
    toast.add({ title: t("admin.withdraw.saveFailed"), description: error?.message, color: "error" });
    return;
  }
  toast.add({ title: t("admin.withdraw.saved"), color: "success" });
  await refresh();
}
</script>

<template>
  <UPageCard v-if="saved" :title="t('admin.withdraw.title')" :description="t('admin.withdraw.description')">
    <div class="space-y-4">
      <USwitch v-model="form.enabled" :label="t('admin.withdraw.enabled')" />
      <div class="space-y-4" :class="!form.enabled && 'pointer-events-none opacity-50'">
        <UFormField :label="t('admin.withdraw.counts')" :help="t('admin.withdraw.countsHelp')">
          <USelect v-model="form.include_manual" :items="countsItems" value-key="value" class="w-full" />
        </UFormField>
        <UFormField :label="t('admin.withdraw.scope')">
          <USelect v-model="form.scope" :items="scopeItems" value-key="value" class="w-full" />
        </UFormField>
        <USwitch v-model="form.admin_override" :label="t('admin.withdraw.adminOverride')" :description="t('admin.withdraw.adminOverrideHelp')" />
        <UFormField :label="t('admin.withdraw.overrideUsers')" :help="t('admin.withdraw.overrideUsersHelp')">
          <USelectMenu v-model="form.override_users" :items="peopleItems" value-key="value" multiple :placeholder="t('admin.withdraw.noOverrideUsers')" class="w-full" />
        </UFormField>
        <USwitch v-model="form.includePast" :label="t('admin.withdraw.includePast')" :description="t('admin.withdraw.includePastHelp')" />
        <p v-if="!form.includePast && saved.count_from" class="text-xs text-muted">{{ t("admin.withdraw.countingSince", { date: formatDMYTime(saved.count_from, "ar") }) }}</p>
      </div>
      <UButton :label="t('common.save')" :loading="saving" @click="save" />
    </div>
  </UPageCard>
</template>
