// The quotation module's configuration (one row), as the administrator left it.
export function useSolarSettings() {
  const supabase = useSupabaseClient<any>();
  return useAsyncData<SolarSettings | null>("solar-offer-settings", async () => {
    const { data, error } = await supabase.from("solar_offer_settings").select("data").maybeSingle();
    if (error) throw error;
    return (data?.data ?? null) as SolarSettings | null;
  });
}
