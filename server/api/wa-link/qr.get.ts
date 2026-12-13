import { serverSupabaseServiceRole, serverSupabaseUser } from "#supabase/server";

// The QR code of the caller's own session, while it waits to be scanned.
export default defineEventHandler(async (event) => {
  const user = await serverSupabaseUser(event);
  if (!user?.sub) throw createError({ statusCode: 401, statusMessage: "Not authenticated" });
  const { data: row } = await serverSupabaseServiceRole<any>(event).from("user_whatsapp_links").select("required, session").eq("user_id", user.sub).maybeSingle();
  if (!row?.required) throw createError({ statusCode: 403, statusMessage: "Linking is not asked of this account" });
  const qr = await wahaFetch<{ mimetype?: string; data?: string }>(event, `/api/${row.session}/auth/qr?format=image`);
  return { image: qr.data ? `data:${qr.mimetype ?? "image/png"};base64,${qr.data}` : null };
});
