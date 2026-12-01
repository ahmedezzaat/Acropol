import * as z from "zod";

const bodySchema = z.object({
  email: z.email().optional(),
  full_name: z.string().min(1).optional(),
  role_id: z.uuid().nullable().optional(),
  is_admin: z.boolean().optional(),
  is_active: z.boolean().optional(),
  can_login: z.boolean().optional(),
  is_technician: z.boolean().optional(),
  is_sales_agent: z.boolean().optional(),
  phone: z.string().nullable().optional(),
});

export default defineEventHandler(async (event) => {
  const { userId, isAdmin, adminClient } = await requireSetting(event, "users");
  const id = getRouterParam(event, "id");
  if (!id) throw createError({ statusCode: 400, statusMessage: "Missing user id" });
  await guardNonAdmin(adminClient, isAdmin, userId, id);

  const body = await readValidatedBody(event, bodySchema.parse);
  // Granting administrator is for administrators only.
  if (!isAdmin && body.is_admin !== undefined) {
    throw createError({ statusCode: 403, statusMessage: "Only an administrator can change administrator access" });
  }

  if (body.email !== undefined) {
    // The email a user actually signs in with lives in Supabase Auth, not
    // the profiles mirror — update it there first (auto-confirmed, no
    // verification email, same admin-bypass pattern as password reset) so
    // profiles.email is never set to an address Auth rejected.
    const { error: authError } = await adminClient.auth.admin.updateUserById(id, {
      email: body.email,
      email_confirm: true,
    });
    if (authError) {
      throw createError({ statusCode: 500, statusMessage: authError.message });
    }
  }

  // the phone is stored as canonical digits ("" clears it)
  const { phone: rawPhone, ...rest } = body;
  const changes = { ...rest, ...(rawPhone !== undefined ? { phone: canonicalPhone(rawPhone) } : {}) };

  // profiles RLS only allows self-updates (see supabase/migrations/0002) —
  // editing another user's role/admin/active status is deliberately only
  // possible through this service-role route, not the regular client.
  const { data: profile, error } = await adminClient
    .from("profiles")
    .update(changes)
    .eq("id", id)
    .select()
    .single();

  if (error) {
    throw createError({
      statusCode: error.code === "23505" ? 409 : 500,
      statusMessage: error.code === "23505" ? "This phone number is already used by another user" : error.message,
    });
  }

  if (body.is_active !== undefined || body.can_login !== undefined) {
    // Belt-and-suspenders: block/unblock at the Supabase Auth level too, not
    // just the app-level flags, so a deactivated (or record-only) user can't
    // still sign in and mint a valid session.
    await adminClient.auth.admin.updateUserById(id, {
      ban_duration: profile.is_active && profile.can_login ? "none" : "876000h",
    });
  }

  return profile;
});
