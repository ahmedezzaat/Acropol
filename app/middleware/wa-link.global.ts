// Staff who must link their WhatsApp see only the linking page until they have (screen-level, like the other guards).
export default defineNuxtRouteMiddleware(async (to) => {
  if (import.meta.server || !useSupabaseUser().value) return;
  const name = to.name?.toString().replace(/___\w+$/, "") ?? "";
  if (name === "login" || name === "link-whatsapp") return;
  if (await useWaGate().check()) return navigateTo(useLocalePath()("/link-whatsapp"));
});
