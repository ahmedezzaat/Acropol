import type { H3Event } from "h3";

// One WAHA session per member of staff who has to link their WhatsApp; kept apart from the company's own number
// (its webhook only notes dates, it never opens leads or lets the agent answer).
export const waLinkSession = (userId: string) => `emp_${userId.replace(/-/g, "")}`;

// The session's state; "NOT_CREATED" when there is none, "unavailable" when WAHA cannot be asked
export async function waLinkState(event: H3Event, session: string): Promise<{ status: string; number: string | null }> {
  try {
    const s = await wahaFetch<WahaSession>(event, `/api/sessions/${encodeURIComponent(session)}`);
    return { status: s.status ?? "STOPPED", number: s.me?.id?.split("@")[0] ?? null };
  } catch (err: any) {
    return { status: err?.data?.upstreamStatus === 404 ? "NOT_CREATED" : "unavailable", number: null };
  }
}

export async function removeWaLinkSession(event: H3Event, session: string) {
  for (const [path, method] of [[`/api/sessions/${session}/logout`, "POST"], [`/api/sessions/${session}`, "DELETE"]] as const) {
    try {
      await wahaFetch(event, path, { method });
    } catch (err: any) {
      if (method === "DELETE" && err?.data?.upstreamStatus !== 404) throw err;
    }
  }
}
