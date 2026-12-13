<script setup lang="ts">
// Shown instead of the system to someone who must link their WhatsApp: what is recorded, then the QR code.
const { t } = useI18n();
const supabase = useSupabaseClient();
const localePath = useLocalePath();
const { check } = useWaGate();
useHead({ title: computed(() => t("waLink.title")) });

const status = ref<string | null>(null);
const image = ref<string | null>(null);
const busy = ref(false);
const error = ref("");
const started = ref(false);
let timer: ReturnType<typeof setTimeout> | undefined;
let qrAt = 0;

async function poll() {
  clearTimeout(timer);
  try {
    const me = await $fetch<{ blocked: boolean; status: string | null }>("/api/wa-link/me");
    status.value = me.status;
    if (!me.blocked) {
      await check(true);
      await navigateTo(localePath("/"));
      return;
    }
    if (me.status === "SCAN_QR_CODE") {
      // WhatsApp changes the code every few seconds
      if (!image.value || Date.now() - qrAt > 15_000) {
        image.value = (await $fetch<{ image: string | null }>("/api/wa-link/qr")).image;
        qrAt = Date.now();
      }
    } else image.value = null;
  } catch {
    /* try again in a moment */
  }
  timer = setTimeout(poll, 4000);
}
async function start() {
  busy.value = true;
  error.value = "";
  try {
    await $fetch("/api/wa-link/start", { method: "POST" });
    started.value = true;
    await poll();
  } catch (e: any) {
    error.value = e?.data?.statusMessage ?? e?.message ?? "";
  }
  busy.value = false;
}
const phone = ref("");
const code = ref("");
async function requestCode() {
  busy.value = true;
  error.value = "";
  try {
    code.value = (await $fetch<{ code: string | null }>("/api/wa-link/code", { method: "POST", body: { phone: phone.value } })).code ?? "";
  } catch (e: any) {
    const reason = e?.data?.statusMessage ?? e?.message ?? "";
    error.value = reason === "invalid_phone" ? t("waLink.badPhone") : reason;
  }
  busy.value = false;
}
async function signOut() {
  await supabase.auth.signOut();
  await navigateTo(localePath("/login"));
}
onMounted(poll);
onBeforeUnmount(() => clearTimeout(timer));
</script>

<template>
  <div class="mx-auto flex min-h-screen max-w-md flex-col justify-center gap-4 p-4">
    <UPageCard :title="t('waLink.title')" :description="t('waLink.why')">
      <ul class="list-disc space-y-1 ps-5 text-sm">
        <li>{{ t("waLink.keeps") }}</li>
        <li>{{ t("waLink.never") }}</li>
      </ul>
      <div v-if="image" class="space-y-2 text-center">
        <img :src="image" alt="QR" class="mx-auto w-64 rounded-lg bg-white p-2" />
        <p class="text-sm text-muted">{{ t("waLink.scan") }}</p>
      </div>
      <div v-if="status === 'SCAN_QR_CODE'" class="space-y-2 border-t border-default pt-4">
        <p class="text-sm">{{ t("waLink.onPhone") }}</p>
        <form class="flex gap-2" @submit.prevent="requestCode">
          <UInput v-model="phone" type="tel" dir="ltr" placeholder="01xxxxxxxxx" class="flex-1" />
          <UButton type="submit" variant="soft" :label="t('waLink.getCode')" :loading="busy" />
        </form>
        <template v-if="code">
          <p dir="ltr" class="text-center text-2xl font-bold tracking-widest">{{ code }}</p>
          <p class="text-sm text-muted">{{ t("waLink.typeCode") }}</p>
        </template>
      </div>
      <p v-if="!image && (status === 'STARTING' || started)" class="py-6 text-center text-sm text-muted">{{ t("waLink.preparing") }}</p>
      <UAlert v-if="error" color="error" variant="subtle" :title="error" />
      <UButton v-if="!image && status !== 'STARTING'" block icon="i-lucide-qr-code" :label="t('waLink.start')" :loading="busy" @click="start" />
      <UButton block color="neutral" variant="ghost" icon="i-lucide-log-out" :label="t('nav.signOut')" @click="signOut" />
    </UPageCard>
  </div>
</template>
