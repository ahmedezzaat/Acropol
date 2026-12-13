import { serverSupabaseServiceRole, serverSupabaseUser } from "#supabase/server";

// For someone on the phone itself (nothing to scan a QR with): a code to type into WhatsApp instead.
export default defineEventHandler(async (event) => {
  const user = await serverSupabaseUser(event);
  if (!user?.sub) throw createError({ statusCode: 401, statusMessage: "Not authenticated" });
  const { data: row } = await serverSupabaseServiceRole<any>(event).from("user_whatsapp_links").select("required, session").eq("user_id", user.sub).maybeSingle();
  if (!row?.required) throw createError({ statusCode: 403, statusMessage: "Linking is not asked of this account" });
  const body = await readBody<{ phone?: string }>(event);
  let phone = String(body?.phone ?? "").replace(/\D/g, "").replace(/^00/, "");
  // an Egyptian mobile typed the local way
  if (/^01\d{9}$/.test(phone)) phone = `2${phone}`;
  if (phone.length < 10 || phone.length > 15) throw createError({ statusCode: 400, statusMessage: "invalid_phone" });
  const r = await wahaFetch<{ code?: string }>(event, `/api/${row.session}/auth/request-code`, { method: "POST", body: { phoneNumber: phone } });
  return { code: r.code ?? null };
});
