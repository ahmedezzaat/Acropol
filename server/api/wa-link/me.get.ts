import { serverSupabaseServiceRole, serverSupabaseUser } from "#supabase/server";

// Does this person have to link their WhatsApp, and is it linked? A WAHA that cannot be reached locks nobody out.
export default defineEventHandler(async (event) => {
  const user = await serverSupabaseUser(event);
  if (!user?.sub) throw createError({ statusCode: 401, statusMessage: "Not authenticated" });
  const admin = serverSupabaseServiceRole<any>(event);
  const { data: row } = await admin.from("user_whatsapp_links").select("required, session, linked_at").eq("user_id", user.sub).maybeSingle();
  if (!row?.required) return { required: false, blocked: false, status: null, number: null };

  let { status, number } = await waLinkState(event, row.session);
  const now = new Date().toISOString();
  let grace = false;
  if (status === "WORKING") {
    await admin.from("user_whatsapp_links").update({ number, linked_at: row.linked_at ?? now, updated_at: now }).eq("user_id", user.sub);
  } else if (row.linked_at && status !== "unavailable") {
    // linked before: one chance to come back by itself (a WAHA restart). The mark is dropped, so a phone that
    // logged out is asked to scan at the next check.
    await admin.from("user_whatsapp_links").update({ linked_at: null, updated_at: now }).eq("user_id", user.sub);
    if (status === "STOPPED" || status === "FAILED" || status === "STARTING") {
      grace = true;
      try {
        if (status !== "STARTING") await wahaFetch(event, `/api/sessions/${row.session}/start`, { method: "POST" });
        status = "STARTING";
      } catch {
        grace = false;
      }
    }
  }
  const linked = status === "WORKING" || status === "unavailable" || grace;
  return { required: true, blocked: !linked, status, number };
});
