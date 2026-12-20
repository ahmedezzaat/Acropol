<script setup lang="ts">
// The board of a sub-workflow (e.g. the technical office): one column per stage, a
// card per deal handed to it. Cards move between stages and are assigned from here.
definePageMeta({
  layout: "dashboard",
  crmPermission: { module: "crm_work" },
});

useHead({ htmlAttrs: { class: "carbon" } });

const route = useRoute();
const supabase = useSupabaseClient();
const user = useSupabaseUser();
const toast = useToast();
const { t, locale } = useI18n();
const { hasPermission } = usePermissions();
const pipelineId = computed(() => route.params.id as string);
const canEdit = computed(() => hasPermission("crm_work", "edit"));
const canAddFiles = computed(() => canEdit.value && hasPermission("crm_work_files", "create"));
const canSeeWorkFiles = computed(() => hasPermission("crm_work_files", "view"));
// the proposal (عرض السعر) section of the card: seeing it, and uploading to it
const canSeeQuote = computed(() => hasPermission("crm_work_quotes", "view"));
const canUploadQuote = computed(() => canEdit.value && hasPermission("crm_work_quotes", "create"));
// a board is seen with its own permission, or "see every board"
if (!hasPermission("crm_work", "view") && !hasPermission("crm_work", pipelineId.value)) await navigateTo("/403", { replace: true });

interface Stage {
  id: string;
  name: string;
  sort_order: number;
}
interface Item {
  id: string;
  stage_id: string;
  deal_id: string;
  title: string;
  assigned_to: string | null;
  stage_changed_at: string;
  position?: number | null;
  request_note: string | null;
  deadline: string | null;
  product_category_id: string | null;
  created_by: string | null;
  created_at: string;
}
interface FileRow {
  id: string;
  work_item_id: string;
  file_name: string;
  storage_path: string;
  from_work_pipeline_id: string | null;
  kind: string | null;
  uploaded_by?: string | null;
  created_at?: string;
}
interface Person {
  id: string;
  full_name: string | null;
  email: string;
}

const pipelineName = ref("");
const stages = ref<Stage[]>([]);
const items = ref<Item[]>([]);
const people = ref<Person[]>([]);
// the board's own users (declared before load(), which fills it)
const assignees = ref<Person[]>([]);
const files = ref<FileRow[]>([]);
const categories = ref<Record<string, string>>({});
const categoryOf = (i: Item) => (i.product_category_id ? categories.value[i.product_category_id] ?? null : null);
// the deal behind each card: its agent, and the lead's (or customer's) name and phone (the company, other names and
// other numbers come with them once the database gives them)
const contacts = ref<Record<string, { deal_agent_id: string | null; contact_name: string | null; contact_phone: string | null; contact_company?: string | null; contact_names?: string | null; contact_phones?: string[] | null }>>({});
// a failed read must not look like an empty board: say what went wrong
const loadError = ref<string | null>(null);
// notes written on the cards (migration 0207), by card
interface Note { id: string; work_item_id: string; body: string; created_by: string | null; created_at: string }
const notes = ref<Record<string, Note[]>>({});
const notesOf = (id: string) => notes.value[id] ?? [];
const loading = ref(true);

async function load() {
  const id = pipelineId.value;
  const [p, s, i, pr, ct] = await Promise.all([
    supabase.from("work_pipelines").select("name").eq("id", id).maybeSingle(),
    supabase.from("work_pipeline_stages").select("id, name, sort_order").eq("work_pipeline_id", id).order("sort_order"),
    supabase.from("work_items").select("id, stage_id, deal_id, title, assigned_to, stage_changed_at, request_note, deadline, created_by, created_at").eq("work_pipeline_id", id).order("stage_changed_at"),
    supabase.from("profiles").select("id, full_name, email").eq("is_active", true).order("full_name"),
    supabase.rpc("work_item_contacts", { p_pipeline_id: id }),
  ]);
  const { data: cats } = await supabase.from("product_categories").select("id, name");
  categories.value = Object.fromEntries((cats ?? []).map((c) => [c.id, c.name]));
  contacts.value = Object.fromEntries((ct.data ?? []).map((c) => [c.work_item_id, c]));
  loadError.value = p.error?.message ?? s.error?.message ?? i.error?.message ?? (!s.data?.length ? t("crm.work.noStages") : null);
  if (loadError.value) console.error("technical office board", { pipeline: id, board: p.error, stages: s.error, items: i.error });
  pipelineName.value = p.data?.name ?? "";
  stages.value = (s.data ?? []) as Stage[];
  items.value = (i.data ?? []) as Item[];
  // the product category is read on its own, so a board still loads where that column is not there yet
  const { data: itemCats } = await supabase.from("work_items").select("id, product_category_id").eq("work_pipeline_id", id);
  const catOf = new Map((itemCats ?? []).map((r) => [r.id, r.product_category_id]));
  for (const it of items.value) it.product_category_id = catOf.get(it.id) ?? null;
  people.value = (pr.data ?? []) as Person[];
  const { data: boardUsers } = await supabase.rpc("work_board_assignees", { p_pipeline_id: id });
  assignees.value = (boardUsers ?? []) as Person[];
  const { data: positions } = await supabase.from("work_items").select("id, position").eq("work_pipeline_id", id);
  const posOfId = new Map((positions ?? []).map((r) => [r.id as string, (r as { position?: number }).position ?? null]));
  for (const it of items.value) it.position = posOfId.get(it.id) ?? null;
  const ids = items.value.map((x) => x.id);
  files.value = ids.length ? (((await supabase.from("deal_attachments").select("id, work_item_id, file_name, storage_path, from_work_pipeline_id, kind, uploaded_by, created_at").in("work_item_id", ids)).data ?? []) as FileRow[]) : [];
  if (ids.length) {
    // the notes table arrives with its migration: a board still loads without it
    const { data: nt } = await (supabase.from("work_item_notes" as never) as unknown as {
      select: (c: string) => { in: (k: string, v: string[]) => { order: (k: string) => PromiseLike<{ data: Note[] | null }> } };
    }).select("id, work_item_id, body, created_by, created_at").in("work_item_id", ids).order("created_at");
    const by: Record<string, Note[]> = {};
    for (const n of nt ?? []) (by[n.work_item_id] ||= []).push(n);
    notes.value = by;
  }
  loading.value = false;
}
await load();

const newNote = ref("");
const savingNote = ref(false);
async function addNote(it: Item) {
  const body = newNote.value.trim();
  if (!body) return;
  savingNote.value = true;
  const { error } = await (supabase.from("work_item_notes" as never) as unknown as {
    insert: (v: Record<string, unknown>) => PromiseLike<{ error: { message: string } | null }>;
  }).insert({ work_item_id: it.id, body });
  savingNote.value = false;
  if (error) {
    toast.add({ title: t("crm.work.noteFailed"), description: error.message, color: "error" });
    return;
  }
  newNote.value = "";
  await load();
}
async function removeNote(n: Note) {
  const { error } = await (supabase.from("work_item_notes" as never) as unknown as {
    delete: () => { eq: (k: string, v: string) => PromiseLike<{ error: { message: string } | null }> };
  }).delete().eq("id", n.id);
  if (error) {
    toast.add({ title: t("crm.work.noteFailed"), description: error.message, color: "error" });
    return;
  }
  await load();
}
watch(pipelineId, load);

useHead({ title: computed(() => pipelineName.value) });

// Who a card can be assigned to: the people who can open this board. A card already held by
// someone who no longer can keeps showing them.
const personOptionsFor = (item: Item) => {
  const list = [...assignees.value];
  const current = item.assigned_to ? people.value.find((p) => p.id === item.assigned_to) : null;
  if (current && !list.some((p) => p.id === current.id)) list.push(current);
  return [
    { label: t("crm.work.unassigned"), value: null as string | null },
    ...list.map((p) => ({ label: p.full_name || p.email, value: p.id as string | null })),
  ];
};
const personName = (id: string | null) => {
  const p = people.value.find((x) => x.id === id);
  return p ? p.full_name || p.email : null;
};
// a card's place in its column: its saved position, or (before the column exists) when it entered the stage
const posOf = (i: Item) => i.position ?? new Date(i.stage_changed_at).getTime() / 1000;
const itemsOf = (stageId: string) => items.value.filter((i) => i.stage_id === stageId).sort((a, b) => posOf(a) - posOf(b));

// ---- Search by the contact: name, company or any of their phone numbers
const search = ref("");
// Arabic spelling differences (أ / ا, ة / ه, ى / ي) do not hide a match
const plain = (x: string) => x.replace(/[\u064B-\u0652\u0640]/g, "").replace(/[أإآ]/g, "ا").replace(/ة/g, "ه").replace(/ى/g, "ي").toLowerCase().trim();
function matches(it: Item) {
  const q = search.value.trim().replace(/[٠-٩]/g, (d) => String(d.charCodeAt(0) - 0x0660));
  if (!q) return true;
  const c = contacts.value[it.id];
  if (!c) return false;
  // digits only: a phone number (in any of the ways it may be written)
  if (/^[\d\s+()-]+$/.test(q)) return anyPhoneMatches(c.contact_phones ?? [c.contact_phone], q);
  return plain(c.contact_names ?? c.contact_name ?? "").includes(plain(q));
}
// a deal with several requests on this board: each card says which one it is (in the order they were sent)
const requestNumbers = computed(() => {
  const byDeal = new Map<string, Item[]>();
  for (const it of items.value) byDeal.set(it.deal_id, [...(byDeal.get(it.deal_id) ?? []), it]);
  const out: Record<string, number> = {};
  for (const list of byDeal.values()) {
    if (list.length > 1) list.sort((x, y) => x.created_at.localeCompare(y.created_at)).forEach((it, i) => (out[it.id] = i + 1));
  }
  return out;
});
// what a column shows; moving cards around still works on the whole column (itemsOf)
const shownOf = (stageId: string) => itemsOf(stageId).filter(matches);
const shownCount = computed(() => items.value.filter(matches).length);
function clearSearch() {
  search.value = "";
}

// ---- Drag and drop: reorder inside a column, or move to another one
const dragId = ref<string | null>(null);
const dropTarget = ref<{ stageId: string; beforeId: string | null } | null>(null);
function onDragStart(e: DragEvent, it: Item) {
  if (!canEdit.value) return;
  dragId.value = it.id;
  e.dataTransfer?.setData("text/plain", it.id);
  if (e.dataTransfer) e.dataTransfer.effectAllowed = "move";
}
function onDragEnd() {
  dragId.value = null;
  dropTarget.value = null;
}
// over a card: drop before or after it, by which half the pointer is in
function onCardDragOver(e: DragEvent, stageId: string, it: Item) {
  if (!dragId.value) return;
  e.preventDefault();
  e.stopPropagation();
  const rect = (e.currentTarget as HTMLElement).getBoundingClientRect();
  const before = e.clientY < rect.top + rect.height / 2;
  const list = itemsOf(stageId).filter((x) => x.id !== dragId.value);
  const index = list.findIndex((x) => x.id === it.id);
  dropTarget.value = { stageId, beforeId: before ? it.id : list[index + 1]?.id ?? null };
}
// over the empty part of a column: drop at the end
function onColumnDragOver(e: DragEvent, stageId: string) {
  if (!dragId.value) return;
  e.preventDefault();
  dropTarget.value = { stageId, beforeId: null };
}
async function onDrop(e: DragEvent) {
  e.preventDefault();
  const target = dropTarget.value;
  const item = items.value.find((i) => i.id === dragId.value);
  onDragEnd();
  if (!target || !item || !canEdit.value) return;
  const list = itemsOf(target.stageId).filter((x) => x.id !== item.id);
  const at = target.beforeId ? list.findIndex((x) => x.id === target.beforeId) : list.length;
  const index = at < 0 ? list.length : at;
  const prev = list[index - 1];
  const next = list[index];
  const position = prev && next ? (posOf(prev) + posOf(next)) / 2 : prev ? posOf(prev) + 1 : next ? posOf(next) - 1 : Date.now() / 1000;
  await place(item, target.stageId, position);
}
const overdue = (i: Item) => !!i.deadline && new Date(i.deadline).getTime() < Date.now();
const filesOf = (itemId: string) => files.value.filter((f) => f.work_item_id === itemId && (!f.from_work_pipeline_id || canSeeWorkFiles.value));
// People who work this board attach files to an item; they are tagged as coming from it
const uploadingId = ref<string | null>(null);
async function uploadFiles(item: Item, event: Event, kind: "quote" | null = null) {
  const input = event.target as HTMLInputElement;
  const picked = Array.from(input.files ?? []);
  input.value = "";
  if (!picked.length) return;
  uploadingId.value = item.id;
  for (const file of picked) {
    const path = `${item.deal_id}/${Date.now()}-${storageSafeName(file.name)}`;
    const { error: uploadError } = await supabase.storage.from("deal-attachments").upload(path, file);
    if (uploadError) {
      toast.add({ title: t("crm.work.uploadFailed"), description: `${file.name}: ${uploadError.message}`, color: "error" });
      continue;
    }
    const { error } = await supabase
      .from("deal_attachments")
      .insert({ deal_id: item.deal_id, file_name: file.name, storage_path: path, work_item_id: item.id, from_work_pipeline_id: pipelineId.value, kind });
    if (error) {
      await supabase.storage.from("deal-attachments").remove([path]);
      toast.add({ title: t("crm.work.uploadFailed"), description: `${file.name}: ${error.message}`, color: "error" });
    }
  }
  uploadingId.value = null;
  await load();
}
// Saves the file straight to the user's disk: the signed link asks the browser to download it
// under its own name instead of showing it.
async function downloadFile(f: { storage_path: string; file_name: string }) {
  const { data, error } = await supabase.storage.from("deal-attachments").createSignedUrl(f.storage_path, 60, { download: f.file_name });
  if (error || !data) {
    toast.add({ title: t("files.openFailed"), description: error?.message, color: "error" });
    return;
  }
  const a = document.createElement("a");
  a.href = data.signedUrl;
  a.download = f.file_name;
  document.body.appendChild(a);
  a.click();
  a.remove();
}
// Move a file between the technical office's files and the proposal (عرض السعر): its own permissions.
const canMoveToQuote = computed(() => hasPermission("crm_work_files", "move_to_quote"));
const canMoveFromQuote = computed(() => hasPermission("crm_work_files", "move_from_quote"));
const moveLabelFor = (group: string) =>
  group === "office" && canMoveToQuote.value ? t("files.moveToQuote") : group === "quote" && canMoveFromQuote.value ? t("files.moveToWork") : null;
async function moveFile(group: string, id: string) {
  const { error } = await supabase.rpc(group === "quote" ? "move_quote_file_to_work" : "move_work_file_to_quote", { p_attachment_id: id });
  if (error) {
    toast.add({ title: t("files.moveFailed"), description: error.message, color: "error" });
    return;
  }
  toast.add({ title: t(group === "quote" ? "files.movedToWork" : "files.movedToQuote"), color: "success" });
  await load();
}

// Deleting a file the technical office uploaded: its own permission. Files the requester attached
// belong to the deal and are not deleted from here.
const canDeleteFiles = computed(() => hasPermission("crm_work_files", "delete"));
const canDeleteFile = (f: { id: string }) => canDeleteFiles.value && !!files.value.find((x) => x.id === f.id)?.from_work_pipeline_id;
const removingFile = ref<FileRow | null>(null);
const removeFileOpen = computed({ get: () => !!removingFile.value, set: (v) => { if (!v) removingFile.value = null; } });
const removingFileBusy = ref(false);
function askRemoveFile(f: FileRow) {
  removingFile.value = f;
}
async function confirmRemoveFile() {
  const f = removingFile.value;
  if (!f) return;
  removingFileBusy.value = true;
  // the stored file first: its rule looks the file up through the row
  const { error: storageError } = await supabase.storage.from("deal-attachments").remove([f.storage_path]);
  const { data: removed, error } = storageError ? { data: null, error: storageError } : await supabase.from("deal_attachments").delete().eq("id", f.id).select("id");
  removingFileBusy.value = false;
  if (error || !removed?.length) {
    toast.add({ title: t("files.deleteFailed"), description: error?.message, color: "error" });
    return;
  }
  removingFile.value = null;
  files.value = files.value.filter((x) => x.id !== f.id);
}
async function openFile(f: FileRow) {
  const { data } = await supabase.storage.from("deal-attachments").createSignedUrl(f.storage_path, 60);
  if (data) window.open(data.signedUrl, "_blank");
}
// the card opened in the modal
const openId = ref<string | null>(null);
const selected = computed(() => items.value.find((i) => i.id === openId.value) ?? null);
const detailOpen = computed({ get: () => !!selected.value, set: (v) => { if (!v) openId.value = null; } });
const stageOf = (i: Item) => stages.value.find((s) => s.id === i.stage_id);
// the files of the open card: the technical office's own, and the requester's
const fileGroups = computed(() => {
  let rows = selected.value ? filesOf(selected.value.id) : [];
  // when it was uploaded (with the hour) and by whom
  const meta = (f: FileRow) => [f.created_at ? formatDMYTime(f.created_at, locale.value) : "", f.uploaded_by ? personName(f.uploaded_by) ?? "" : ""].filter(Boolean).join(" · ");
  rows = rows.map((f) => ({ ...f, meta: meta(f) })) as typeof rows;
  return [
    // the quote (عرض السعر) is added from here and belongs to the deal's quote section
    { key: "quote", labelKey: "crm.work.quoteFiles", icon: "i-lucide-file-text", rows: rows.filter((f) => f.kind === "quote") },
    { key: "office", labelKey: "crm.work.officeFiles", icon: "i-lucide-git-fork", rows: rows.filter((f) => f.kind !== "quote" && !!f.from_work_pipeline_id) },
    { key: "requester", labelKey: "crm.work.requesterFiles", icon: "i-lucide-paperclip", rows: rows.filter((f) => f.kind !== "quote" && !f.from_work_pipeline_id) },
  ];
});
const daysIn = (i: Item) => Math.max(0, Math.floor((Date.now() - new Date(i.stage_changed_at).getTime()) / 86_400_000));

// Puts a card at a position in a stage (the stage may be the same), saving it.
async function place(item: Item, stageId: string, position: number) {
  const before = { stage: item.stage_id, at: item.stage_changed_at, position: item.position };
  const changedStage = stageId !== item.stage_id;
  item.position = position;
  if (changedStage) {
    item.stage_id = stageId;
    item.stage_changed_at = new Date().toISOString();
  }
  const patch: Record<string, unknown> = { position };
  if (changedStage) patch.stage_id = stageId;
  let { error } = await supabase.from("work_items").update(patch).eq("id", item.id);
  // the position column arrives with a migration: until then only the stage is saved
  if (error?.code === "42703" || error?.code === "PGRST204") ({ error } = changedStage ? await supabase.from("work_items").update({ stage_id: stageId }).eq("id", item.id) : { error: null });
  if (error) {
    item.stage_id = before.stage;
    item.stage_changed_at = before.at;
    item.position = before.position;
    toast.add({ title: t("crm.work.moveFailed"), description: error.message, color: "error" });
  }
}
async function moveTo(item: Item, stageId: string) {
  if (!canEdit.value || stageId === item.stage_id) return;
  const before = { stage: item.stage_id, at: item.stage_changed_at };
  item.stage_id = stageId;
  item.stage_changed_at = new Date().toISOString();
  const { error } = await supabase.from("work_items").update({ stage_id: stageId }).eq("id", item.id);
  if (error) {
    item.stage_id = before.stage;
    item.stage_changed_at = before.at;
    toast.add({ title: t("crm.work.moveFailed"), description: error.message, color: "error" });
  }
}
function step(item: Item, dir: -1 | 1) {
  const index = stages.value.findIndex((s) => s.id === item.stage_id);
  const target = stages.value[index + dir];
  if (target) moveTo(item, target.id);
}
async function assign(item: Item, v: unknown) {
  const id = typeof v === "string" && v ? v : null;
  const before = item.assigned_to;
  item.assigned_to = id;
  const { error } = await supabase.from("work_items").update({ assigned_to: id }).eq("id", item.id);
  if (error) {
    item.assigned_to = before;
    toast.add({ title: t("crm.work.moveFailed"), description: error.message, color: "error" });
  }
}
</script>

<template>
  <UDashboardPanel :ui="{ body: 'kords-canvas !p-3 sm:!p-6' }">
    <template #header>
      <UDashboardNavbar :title="pipelineName">
        <template #leading>
          <UDashboardSidebarCollapse />
        </template>
        <template #right>
          <KBadge :label="search.trim() ? t('crm.work.shownOf', { shown: shownCount, total: items.length }) : t('crm.work.items', { count: items.length })" tone="primary" />
        </template>
      </UDashboardNavbar>
      <div class="kords-filterbar w-full border-b border-default px-4 py-3 sm:px-6">
        <UInput v-model="search" icon="i-lucide-search" :placeholder="t('crm.work.search')" class="w-full sm:max-w-md" :ui="{ trailing: 'pe-1' }">
          <template v-if="search" #trailing>
            <UButton color="neutral" variant="link" size="xs" icon="i-lucide-x" :aria-label="t('common.close')" @click="clearSearch" />
          </template>
        </UInput>
      </div>
    </template>

    <template #body>
      <div v-if="loading" class="flex justify-center py-16">
        <UIcon name="i-lucide-loader-2" class="size-6 animate-spin text-muted" />
      </div>
      <template v-else>
        <UAlert v-if="loadError" color="error" variant="subtle" icon="i-lucide-triangle-alert" :title="t('crm.work.loadFailed')" :description="loadError" class="mb-4" />
        <p v-else-if="!items.length" class="mb-4 text-sm text-muted">{{ t("crm.work.noItems") }}</p>
        <div class="flex items-start gap-3 overflow-x-auto pb-4">
          <section v-for="(stage, si) in stages" :key="stage.id" class="w-40 shrink-0 space-y-2">
            <header class="flex items-center justify-between px-1">
              <h3 class="text-sm font-semibold text-highlighted">{{ stage.name }}</h3>
              <KBadge :label="String(shownOf(stage.id).length)" tone="neutral" />
            </header>
            <div class="min-h-24 space-y-2 rounded-[14px] bg-muted p-2 transition" :class="dropTarget?.stageId === stage.id && 'ring-2 ring-primary/40'" @dragover="onColumnDragOver($event, stage.id)" @drop="onDrop">
              <p v-if="!shownOf(stage.id).length" class="px-2 py-4 text-center text-xs text-muted">{{ search.trim() ? t("crm.work.noMatch") : t("crm.work.empty") }}</p>
              <article v-for="it in shownOf(stage.id)" :key="it.id" class="kords-card cursor-pointer space-y-1 p-1.5 text-[11px] leading-tight transition hover:border-primary"
                :class="[canEdit && 'cursor-grab active:cursor-grabbing', dragId === it.id && 'opacity-40', dropTarget?.beforeId === it.id && dragId !== it.id && 'border-t-4 border-t-primary']"
                :draggable="canEdit"
                @dragstart="onDragStart($event, it)"
                @dragend="onDragEnd"
                @dragover="onCardDragOver($event, stage.id, it)"
                @drop="onDrop"
                @click="openId = it.id">
                <div class="flex items-start justify-between gap-1">
                  <div class="truncate font-semibold text-highlighted">{{ it.title }}</div>
                  <KBadge v-if="requestNumbers[it.id]" :label="t('crm.work.requestNumber', { n: requestNumbers[it.id] })" tone="primary" />
                </div>
                <div v-if="contacts[it.id]?.contact_name" class="truncate font-medium text-toned">
                  {{ contacts[it.id]!.contact_company || contacts[it.id]!.contact_name }}
                </div>
                <div v-if="it.deadline" class="flex items-center gap-1" :class="overdue(it) ? 'font-semibold text-error' : 'text-muted'">
                  <UIcon name="i-lucide-calendar-clock" class="size-3 shrink-0" />
                  <span class="truncate">{{ formatDMY(it.deadline) }}</span>
                  <KBadge v-if="overdue(it)" :label="t('crm.work.overdue')" tone="error" />
                </div>
                <div class="flex items-center justify-between gap-1 text-muted">
                  <span class="flex items-center gap-0.5"><UIcon name="i-lucide-clock" class="size-3" />{{ daysIn(it) }}</span>
                  <span class="flex items-center gap-1.5">
                    <span v-if="notesOf(it.id).length" class="flex items-center gap-0.5"><UIcon name="i-lucide-message-square-text" class="size-3" />{{ notesOf(it.id).length }}</span>
                    <span v-if="filesOf(it.id).length" class="flex items-center gap-0.5"><UIcon name="i-lucide-paperclip" class="size-3" />{{ filesOf(it.id).length }}</span>
                  </span>
                </div>
                <div class="truncate text-muted">{{ personName(it.assigned_to) || t("crm.work.unassigned") }}</div>
                <div v-if="canEdit" class="flex items-center justify-between gap-1">
                  <UButton icon="i-lucide-chevron-right" color="neutral" variant="soft" size="xs" :disabled="si === 0" :aria-label="t('crm.work.back')" class="rtl:rotate-0 ltr:rotate-180" @click.stop="step(it, -1)" />
                  <UButton icon="i-lucide-chevron-left" color="primary" variant="soft" size="xs" :disabled="si === stages.length - 1" :aria-label="t('crm.work.forward')" class="rtl:rotate-0 ltr:rotate-180" @click.stop="step(it, 1)" />
                </div>
              </article>
            </div>
          </section>
        </div>
      </template>
    </template>
  </UDashboardPanel>

  <UModal v-model:open="removeFileOpen" :title="t('files.deleteTitle')">
    <template #body>
      <p class="text-sm text-toned">{{ t("files.deleteBody", { name: removingFile?.file_name ?? "" }) }}</p>
    </template>
    <template #footer>
      <div class="flex w-full justify-end gap-2">
        <UButton color="neutral" variant="outline" :label="t('common.cancel')" @click="removingFile = null" />
        <UButton color="error" :label="t('common.delete')" :loading="removingFileBusy" @click="confirmRemoveFile" />
      </div>
    </template>
  </UModal>

  <!-- The full card: opens over the board instead of a separate page -->
  <UModal v-model:open="detailOpen" :ui="{ content: 'max-w-2xl' }">
    <template #header>
      <div v-if="selected" class="min-w-0 flex-1 space-y-3">
        <div class="space-y-1">
          <div class="flex flex-wrap items-center gap-2">
            <KBadge :label="stageOf(selected)?.name ?? ''" tone="primary" />
            <KBadge v-if="overdue(selected)" :label="t('crm.work.overdue')" tone="error" icon="i-lucide-alarm-clock" />
            <span class="flex items-center gap-1 text-xs text-muted"><UIcon name="i-lucide-clock" class="size-3.5" />{{ t("crm.work.daysIn", { n: daysIn(selected) }) }}</span>
          </div>
          <h2 class="truncate text-lg font-semibold text-highlighted">{{ selected.title }}</h2>
          <p v-if="personName(selected.created_by)" class="text-xs text-muted">{{ t("crm.work.requestedBy", { name: personName(selected.created_by) ?? "" }) }} · {{ formatDMY(selected.created_at) }}</p>
        </div>
        <!-- where the card is in the workflow -->
        <div class="flex gap-1" role="img" :aria-label="stageOf(selected)?.name">
          <span v-for="s in stages" :key="s.id" class="h-1.5 flex-1 rounded-full" :class="s.sort_order <= (stageOf(selected)?.sort_order ?? 0) ? 'bg-primary' : 'bg-muted'" :title="s.name" />
        </div>
      </div>
    </template>
    <template #body>
      <div v-if="selected" class="space-y-4 text-sm">
        <!-- At a glance: category, deal agent, contact, deadline -->
        <div class="grid grid-cols-2 gap-2">
          <div v-if="categoryOf(selected)" class="rounded-[12px] bg-muted p-3">
            <p class="flex items-center gap-1.5 text-xs text-muted"><UIcon name="i-lucide-tags" class="size-3.5" />{{ t("crm.work.productCategory") }}</p>
            <p class="mt-1 truncate font-medium text-highlighted">{{ categoryOf(selected) }}</p>
          </div>
          <div v-if="contacts[selected.id] && personName(contacts[selected.id]!.deal_agent_id)" class="rounded-[12px] bg-muted p-3">
            <p class="flex items-center gap-1.5 text-xs text-muted"><UIcon name="i-lucide-briefcase" class="size-3.5" />{{ t("crm.work.dealAgent") }}</p>
            <p class="mt-1 truncate font-medium text-highlighted">{{ personName(contacts[selected.id]!.deal_agent_id) }}</p>
          </div>
          <div v-if="selected.deadline" class="rounded-[12px] p-3" :class="overdue(selected) ? 'bg-error/10' : 'bg-muted'">
            <p class="flex items-center gap-1.5 text-xs" :class="overdue(selected) ? 'text-error' : 'text-muted'"><UIcon name="i-lucide-calendar-clock" class="size-3.5" />{{ t("crm.work.deadline") }}</p>
            <p class="mt-1 font-medium" :class="overdue(selected) ? 'text-error' : 'text-highlighted'">{{ formatDMYTime(selected.deadline, locale) }}</p>
          </div>
          <div v-if="contacts[selected.id] && (contacts[selected.id]!.contact_name || contacts[selected.id]!.contact_phone)" class="flex items-center gap-2 rounded-[12px] bg-muted p-3">
            <div class="min-w-0 flex-1">
              <p class="flex items-center gap-1.5 text-xs text-muted"><UIcon name="i-lucide-user-round" class="size-3.5" />{{ t("crm.work.contact") }}</p>
              <p class="mt-1 truncate font-medium text-highlighted">{{ contacts[selected.id]!.contact_name || "—" }}</p>
              <a v-if="contacts[selected.id]!.contact_phone" :href="`tel:${contacts[selected.id]!.contact_phone}`" dir="ltr" class="text-xs text-primary">{{ contacts[selected.id]!.contact_phone }}</a>
            </div>
            <UButton v-if="contacts[selected.id]!.contact_phone" :to="`tel:${contacts[selected.id]!.contact_phone}`" icon="i-lucide-phone" color="primary" variant="soft" size="sm" :aria-label="t('crm.work.call')" />
          </div>
        </div>

        <!-- The request, with the files the requester attached right under it -->
        <section class="space-y-3 rounded-[14px] border border-default p-3">
          <p class="text-xs font-semibold text-toned">{{ t("crm.work.note") }}</p>
          <p v-if="selected.request_note" class="whitespace-pre-line text-toned">{{ selected.request_note }}</p>
          <WorkFileGroup
            v-for="g in fileGroups.filter((x) => x.key === 'requester')"
            :key="g.key"
            :label="t(g.labelKey)"
            :icon="g.icon"
            :rows="g.rows"
            :input-id="`up-${g.key}-${selected.id}`"
            @open="openFile"
            :deletable="canDeleteFile"
            @download="(f: { id: string }) => downloadFile(files.find((x) => x.id === f.id)!)"
            @remove="(f: { id: string }) => askRemoveFile(files.find((x) => x.id === f.id)!)"
          />
        </section>

        <!-- Notes: anyone who can open the board may write one -->
        <section class="space-y-3 rounded-[14px] border border-default p-3">
          <p class="flex items-center gap-1.5 text-xs font-semibold text-toned"><UIcon name="i-lucide-message-square-text" class="size-3.5" />{{ t("crm.work.notes") }}</p>
          <p v-if="!notesOf(selected.id).length" class="text-xs text-muted">{{ t("crm.work.noNotes") }}</p>
          <ul v-else class="space-y-2">
            <li v-for="n in notesOf(selected.id)" :key="n.id" class="flex items-start gap-2 rounded-[10px] bg-muted p-2">
              <div class="min-w-0 flex-1">
                <p class="whitespace-pre-line text-toned">{{ n.body }}</p>
                <p class="mt-1 text-[11px] text-muted">{{ personName(n.created_by) ?? "—" }} · {{ formatDMYTime(n.created_at, locale) }}</p>
              </div>
              <UButton v-if="n.created_by === (user?.id ?? user?.sub) || canEdit" icon="i-lucide-trash" color="neutral" variant="ghost" size="xs" @click="removeNote(n)" />
            </li>
          </ul>
          <div class="flex items-start gap-2">
            <UTextarea v-model="newNote" :rows="2" autoresize :placeholder="t('crm.work.notePlaceholder')" class="flex-1" />
            <UButton icon="i-lucide-send" :loading="savingNote" :disabled="!newNote.trim()" :aria-label="t('crm.work.addNote')" @click="addNote(selected!)" />
          </div>
        </section>

        <!-- The technical office's side: the quote and its own files -->
        <section class="space-y-4 rounded-[14px] border border-default p-3">
          <WorkFileGroup
            v-for="g in fileGroups.filter((x) => x.key !== 'requester' && (x.key !== 'quote' || canSeeQuote))"
            :key="g.key"
            :label="t(g.labelKey)"
            :icon="g.icon"
            :rows="g.rows"
            :input-id="`up-${g.key}-${selected.id}`"
            :can-upload="g.key === 'quote' ? canUploadQuote : canAddFiles"
            :uploading="uploadingId === selected.id"
            @pick="(e: Event) => uploadFiles(selected!, e, g.key === 'quote' ? 'quote' : null)"
            @open="openFile"
            :deletable="canDeleteFile"
            :move-label="moveLabelFor(g.key)"
            @move="(f: { id: string }) => moveFile(g.key, f.id)"
            @download="(f: { id: string }) => downloadFile(files.find((x) => x.id === f.id)!)"
            @remove="(f: { id: string }) => askRemoveFile(files.find((x) => x.id === f.id)!)"
          />
        </section>
      </div>
    </template>
    <template #footer>
      <div v-if="selected" class="w-full space-y-3">
        <div class="grid gap-3 sm:grid-cols-2">
          <div class="space-y-1">
            <p class="text-xs text-muted">{{ t("crm.work.assignedTo") }}</p>
            <USelect
              v-if="canEdit"
              :model-value="selected.assigned_to"
              :items="personOptionsFor(selected)"
              value-key="value"
              icon="i-lucide-user"
              class="w-full"
              @update:model-value="(v: unknown) => assign(selected!, v)"
            />
            <p v-else class="font-medium text-highlighted">{{ personName(selected.assigned_to) || t("crm.work.unassigned") }}</p>
          </div>
          <div class="space-y-1">
            <p class="text-xs text-muted">{{ t("crm.work.stage") }}</p>
            <USelect
              v-if="canEdit"
              :model-value="selected.stage_id"
              :items="stages.map((s) => ({ label: s.name, value: s.id }))"
              value-key="value"
              icon="i-lucide-kanban"
              class="w-full"
              @update:model-value="(v: unknown) => typeof v === 'string' && moveTo(selected!, v)"
            />
            <p v-else class="font-medium text-highlighted">{{ stageOf(selected)?.name }}</p>
          </div>
        </div>
        <UButton :to="`/crm/deals/${selected.deal_id}`" target="_blank" icon="i-lucide-external-link" color="neutral" variant="outline" :label="t('crm.work.openDeal')" block />
      </div>
    </template>
  </UModal>
</template>
