<script setup lang="ts">
// Correct a recorded installation / operation / inspection work order: its date, technician, the instructions (notes)
// and, once done, the technician's notes. The kind, who it is for and the customer's signature stay as recorded.
const props = defineProps<{
  order: { id: string; kind: SimpleWorkOrderKind; number: string; subject_name: string; status: "pending" | "done"; work_date: string; done_on: string | null; technician_id: string | null; note: string | null; done_note: string | null } | null;
  technicians: { id: string; full_name: string | null; email: string }[];
}>();
const open = defineModel<boolean>("open", { default: false });
const emit = defineEmits<{ saved: [] }>();

const supabase = useSupabaseClient();
const toast = useToast();
const { t } = useI18n();

const date = ref("");
const technicianId = ref<string | null>(null);
const note = ref("");
const doneNote = ref("");
const saving = ref(false);
const NO_TECH = "none";
const technicianItems = computed(() => [{ label: t("cs.workOrders.noTechnician"), value: NO_TECH }, ...props.technicians.map((u) => ({ label: u.full_name || u.email, value: u.id }))]);

watch(open, (isOpen) => {
  const o = props.order;
  if (!isOpen || !o) return;
  date.value = (o.status === "done" ? (o.done_on ?? o.work_date) : o.work_date).slice(0, 10);
  technicianId.value = o.technician_id;
  note.value = o.note ?? "";
  doneNote.value = o.done_note ?? "";
});

async function save() {
  if (!props.order || !date.value) return;
  saving.value = true;
  const { error } = await supabase.rpc("cs_update_work_order", { p_id: props.order.id, p_date: date.value, p_technician: technicianId.value, p_note: note.value, p_done_note: doneNote.value });
  saving.value = false;
  if (error) {
    toast.add({ title: t("cs.maintenance.saveFailed"), description: error.message, color: "error" });
    return;
  }
  toast.add({ title: t("cs.workOrders.edited"), color: "success" });
  open.value = false;
  emit("saved");
}
</script>

<template>
  <UModal v-model:open="open" :title="t('cs.workOrders.editTitle')">
    <template #body>
      <div v-if="order" class="space-y-4">
        <p class="flex flex-wrap items-center gap-2 text-sm font-semibold text-highlighted">
          <KBadge :label="t(`cs.workOrders.kind.${order.kind}`)" :tone="WORK_ORDER_TONES[order.kind]" :icon="WORK_ORDER_ICONS[order.kind]" />
          <bdi dir="ltr" class="text-xs font-normal text-muted">{{ order.number }}</bdi>{{ order.subject_name }}
        </p>
        <div class="grid gap-3 sm:grid-cols-2">
          <UFormField :label="order.status === 'done' ? t('cs.workOrders.doneOn') : t('cs.workOrders.plannedDate')" required>
            <UInput v-model="date" type="date" class="w-full" />
          </UFormField>
          <UFormField :label="t('cs.workOrders.technician')">
            <USelect :model-value="technicianId ?? NO_TECH" :items="technicianItems" value-key="value" class="w-full" @update:model-value="(v: string) => (technicianId = v === NO_TECH ? null : v)" />
          </UFormField>
        </div>
        <UFormField :label="order.status === 'done' ? t('cs.workOrders.notes') : t('cs.workOrders.instructions')">
          <UTextarea v-model="note" :rows="3" class="w-full" />
        </UFormField>
        <UFormField v-if="order.status === 'done'" :label="t('cs.workOrders.doneNote')">
          <UTextarea v-model="doneNote" :rows="3" class="w-full" />
        </UFormField>
        <UButton :label="t('common.save')" :loading="saving" :disabled="!date" size="lg" block @click="save" />
      </div>
    </template>
  </UModal>
</template>
