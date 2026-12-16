// The solar water heater price list and offer defaults (one row), as the administrator left it.
export function useHeaterSettings() {
  const supabase = useSupabaseClient<any>();
  return useAsyncData<HeaterSettings | null>("heater-offer-settings", async () => {
    const { data, error } = await supabase.from("heater_offer_settings").select("data").maybeSingle();
    if (error) throw error;
    return (data?.data ?? null) as HeaterSettings | null;
  });
}
