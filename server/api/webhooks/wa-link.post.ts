import { createHmac, timingSafeEqual } from "node:crypto";
import { serverSupabaseServiceRole } from "#supabase/server";

// Messages of the staff's own numbers. Only the date is noted, and only for a number already in the CRM.
// The text is never read, stored or logged; other numbers leave no trace.
export default defineEventHandler(async (event) => {
  const raw = (await readRawBody(event)) ?? "";
  const { hmacKey, secret } = await getWahaWebhookKeys(event);
  const signature = Buffer.from((getHeader(event, "x-webhook-hmac") ?? "").trim(), "hex");
  const signed = hmacKey ? createHmac("sha512", hmacKey).update(raw).digest() : null;
  const byHmac = !!signed && signature.length === signed.length && timingSafeEqual(signature, signed);
  const bySecret = !!secret && getHeader(event, "x-webhook-secret") === secret;
  // no key set means nothing is accepted
  if (hmacKey ? !byHmac : !bySecret) throw createError({ statusCode: 401, statusMessage: "Invalid signature" });

  let body: any;
  try {
    body = JSON.parse(raw);
  } catch {
    return { ok: true };
  }
  const p = body?.payload;
  if (body?.event !== "message.any" || !p) return { ok: true };

  const admin = serverSupabaseServiceRole<any>(event);
  const { data: link } = await admin.from("user_whatsapp_links").select("user_id, required").eq("session", String(body.session ?? "")).maybeSingle();
  if (!link?.required) return { ok: true };

  const out = p.fromMe === true;
  const chat = String((out ? p.to || p._data?.key?.remoteJid : p.from) ?? "");
  const digitsOf = (jid: unknown) => (typeof jid === "string" && /@(c\.us|s\.whatsapp\.net)$/.test(jid) ? jid.split("@")[0]!.split(":")[0]!.replace(/\D/g, "") : "");
  let digits = digitsOf(chat);
  if (!digits && chat.endsWith("@lid")) {
    digits = digitsOf(p._data?.key?.remoteJidAlt) || digitsOf(p._data?.key?.senderPn) || (await resolveWahaLid(event, String(body.session), chat)) || "";
  }
  if (digits.length < 7 || digits.length > 15) return { ok: true };

  const { data: known } = await admin.rpc("whatsapp_known_contact", { p_digits: digits });
  if (!known) return { ok: true };
  const at = Number(p.timestamp) > 0 ? new Date(Number(p.timestamp) * 1000) : new Date();
  const { error } = await admin.rpc("wa_touch", {
    p_user: link.user_id,
    p_digits: digits,
    p_lead: known.entity === "lead" ? known.id : null,
    p_customer: known.entity === "customer" ? known.id : null,
    p_out: out,
    p_at: at.toISOString(),
  });
  if (error) throw createError({ statusCode: 500, statusMessage: "not saved" });
  return { ok: true };
});
