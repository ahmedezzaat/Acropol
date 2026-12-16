// What every new price offer needs from the CRM: the deals to choose from, the client's name on the chosen one,
// and the salesperson who goes on the offer (a deal nobody holds gets whoever is making it).
interface DealRow {
  id: string;
  title: string;
  assigned_to: string | null;
  lead: { name: string; company_name: string | null; lead_type: string | null } | null;
  customer: { name: string; company: string | null } | null;
}
export async function useOfferDeals(dealId: Ref<string | undefined>) {
  const supabase = useSupabaseClient<any>();
  const me = useSupabaseUser();
  // both requests are started before anything is awaited: after an await a composable has lost Nuxt's context
  const dealsRequest = useAsyncData("solar-offer-deals", () =>
    fetchAll<DealRow>((a, b) =>
      supabase.from("deals").select("id, title, assigned_to, lead:leads(name, company_name, lead_type), customer:customers(name, company)").order("created_at", { ascending: false }).order("id").range(a, b) as never,
    ),
  );
  const deals = dealsRequest.data;
  const contactName = (d: DealRow | undefined) => {
    if (!d) return "";
    if (d.customer) return d.customer.company || d.customer.name;
    if (d.lead) return d.lead.lead_type === "company" && d.lead.company_name ? d.lead.company_name : d.lead.name;
    return d.title;
  };
  const dealItems = computed(() => (deals.value ?? []).map((d) => ({ label: `${contactName(d)} — ${d.title}`, value: d.id })));
  const clientOf = (id: string | undefined) => contactName(deals.value?.find((d) => d.id === id));
  const agentId = computed(() => deals.value?.find((d) => d.id === dealId.value)?.assigned_to ?? me.value?.sub ?? null);
  const agentRequest = useAsyncData(
    "solar-offer-agent",
    async () => {
      await dealsRequest;
      if (!agentId.value) return null;
      const { data } = await supabase.from("profiles").select("full_name, phone, email").eq("id", agentId.value).maybeSingle();
      return data ? { name: (data.full_name ?? "").trim(), phone: (data.phone ?? "").trim(), email: (data.email ?? "").trim() } : null;
    },
    { watch: [agentId] },
  );
  const agent = agentRequest.data;
  await Promise.all([dealsRequest, agentRequest]);
  return { deals, dealItems, clientOf, agent };
}
