// A number unlinked while the app is open is noticed without waiting for the next page.
export default defineNuxtPlugin(() => {
  const { check } = useWaGate();
  const route = useRoute();
  const localePath = useLocalePath();
  setInterval(async () => {
    const name = route.name?.toString().replace(/___\w+$/, "") ?? "";
    if (name === "login" || name === "link-whatsapp" || document.hidden) return;
    if (await check(true)) await navigateTo(localePath("/link-whatsapp"));
  }, 5 * 60_000);
});
