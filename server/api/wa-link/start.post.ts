import { serverSupabaseServiceRole, serverSupabaseUser } from "#supabase/server";

// Creates (or restarts) the caller's own session so that WAHA shows a QR code to scan.
export default defineEventHandler(async (event) => {
  const user = await serverSupabaseUser(event);
  if (!user?.sub) throw createError({ statusCode: 401, statusMessage: "Not authenticated" });
  const admin = serverSupabaseServiceRole<any>(event);
  const { data: row } = await admin.from("user_whatsapp_links").select("required, session").eq("user_id", user.sub).maybeSingle();
  if (!row?.required) throw createError({ statusCode: 403, statusMessage: "Linking is not asked of this account" });

  const origin = publicOrigin(event);
  const keys = await ensureWahaWebhookKeys(event, user.sub);
  const webhook = { ...wahaWebhookConfig(origin, keys), url: `${origin}/api/webhooks/wa-link`, events: ["message.any"] };
  // the store lets WAHA tell the number behind a privacy id; old history is not pulled
  const config = { webhooks: [webhook], noweb: { store: { enabled: true, fullSync: false } }, ignore: { status: true, groups: true, channels: true } };

  const { status } = await waLinkState(event, row.session);
  if (status === "unavailable") throw createError({ statusCode: 502, statusMessage: "WhatsApp service cannot be reached" });
  if (status === "NOT_CREATED") {
    await wahaFetch(event, "/api/sessions", { method: "POST", body: { name: row.session, start: true, config } });
  } else if (status === "FAILED" || status === "STOPPED") {
    await wahaFetch(event, `/api/sessions/${row.session}`, { method: "PUT", body: { name: row.session, config } });
    await wahaFetch(event, `/api/sessions/${row.session}/start`, { method: "POST" });
  }
  return { ok: true };
});
