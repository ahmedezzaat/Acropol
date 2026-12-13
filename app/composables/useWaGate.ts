// Whether this person has to link their WhatsApp before going on. Asked again every few minutes, and on every
// move while they are blocked. A failed check blocks nobody.
export function useWaGate() {
  const user = useSupabaseUser();
  const state = useState("wa-link", () => ({ for: "", at: 0, blocked: false }));
  async function check(force = false) {
    const id = user.value?.sub ?? "";
    if (!id) return false;
    if (!force && state.value.for === id && !state.value.blocked && Date.now() - state.value.at < 5 * 60_000) return false;
    try {
      const r = await $fetch<{ blocked: boolean }>("/api/wa-link/me");
      state.value = { for: id, at: Date.now(), blocked: r.blocked };
    } catch {
      state.value = { for: id, at: Date.now(), blocked: false };
    }
    return state.value.blocked;
  }
  return { check };
}
