// Who has to link their WhatsApp, and whose is linked now.
export default defineEventHandler(async (event) => {
  const { userId, adminClient } = await requireSetting(event, "integrations");
  const [{ data: people }, { data: links, error }] = await Promise.all([
    adminClient.from("profiles").select("id, full_name, email").eq("is_active", true).eq("can_login", true).order("full_name"),
    (adminClient as any).from("user_whatsapp_links").select("user_id, required, session, number"),
  ]);
  if (error) throw createError({ statusCode: 500, statusMessage: error.message });
  let sessions: { name?: string; status?: string }[] | null = null;
  try {
    sessions = await wahaFetch(event, "/api/sessions?all=true");
  } catch {
    /* the list still shows; the states are unknown */
  }
  return {
    me: userId,
    reachable: !!sessions,
    people: (people ?? []).map((p) => {
      const l = (links ?? []).find((x: any) => x.user_id === p.id);
      return { id: p.id, name: p.full_name || p.email, required: !!l?.required, number: l?.number ?? null, status: l ? (sessions?.find((s) => s.name === l.session)?.status ?? "NOT_CREATED") : null };
    }),
  };
});
