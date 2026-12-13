// Ask (or stop asking) a member of staff to link their WhatsApp. Stopping also unlinks it and deletes the session.
export default defineEventHandler(async (event) => {
  const { userId, isAdmin, adminClient } = await requireSetting(event, "integrations");
  const body = await readBody<{ userId?: string; required?: boolean }>(event);
  if (!body?.userId || typeof body.required !== "boolean") throw createError({ statusCode: 400, statusMessage: "userId and required are needed" });
  // nobody locks themselves out from the page that would let them back in
  if (body.userId === userId && body.required) throw createError({ statusCode: 400, statusMessage: "not_yourself" });
  await guardNonAdmin(adminClient, isAdmin, userId, body.userId);
  const session = waLinkSession(body.userId);
  const { error } = await (adminClient as any).from("user_whatsapp_links").upsert(
    { user_id: body.userId, session, required: body.required, updated_at: new Date().toISOString(), ...(body.required ? {} : { number: null, linked_at: null }) },
    { onConflict: "user_id" },
  );
  if (error) throw createError({ statusCode: 500, statusMessage: error.message });
  // released first, so a WAHA that is down never keeps someone locked
  if (!body.required) await removeWaLinkSession(event, session);
  return { ok: true };
});
