import type { RealtimeChannel } from "@supabase/supabase-js";

export interface AppNotification {
  id: string;
  user_id: string;
  type:
    | "deal_assigned"
    | "lead_assigned"
    | "activity_scheduled"
    | "activity_reminder"
    | "deal_unassigned"
    | "deals_unassigned"
    | "visit_pending"
    | "visit_update"
    | "work_stage_changed"
    | "work_note_added"
    | "work_request_created"
    | "work_assigned"
    | "work_request_withdrawn"
    | "work_request_done"
    | "task_assigned"
    | "task_done"
    | "leave_request"
    | "leave_decided"
    | "chat_handover"
    | "work_order_assigned"
    | "deals_auto_reassigned"
    | "deal_hygiene";
  params: Record<string, unknown>;
  is_read: boolean;
  created_at: string;
}

interface ProfileName {
  id: string;
  full_name: string | null;
  email: string;
}

const PAGE_SIZE = 50;

// Shared notification state for the signed-in user. Everything lives in
// useState so the bell (desktop sidebar), the floating bell (phones) and the
// panel all read the same list.
export function useNotifications() {
  const supabase = useSupabaseClient();
  const { t, locale } = useI18n();
  const { kindLabel, loadTypes } = useVisits();

  const { hasPermission, hasAnyModulePermission } = usePermissions();
  // Where a technical office notification leads: the board for people who work it, the deal
  // for everyone else (a salesperson has no access to the board and would land on "no access").
  function workLink(p: Record<string, unknown>) {
    const board = String(p.work_pipeline_id ?? "");
    if (hasPermission("crm_work", "view") || (board && hasPermission("crm_work", board))) return `/technical-office/${board}`;
    return hasAnyModulePermission("crm_deals") ? `/crm/deals/${p.deal_id}` : "/";
  }

  const items = useState<AppNotification[]>("notifications", () => []);
  const open = useState<boolean>("notifications-open", () => false);
  const profiles = useState<ProfileName[]>("notifications-profiles", () => []);

  const unreadCount = computed(() => items.value.filter((n) => !n.is_read).length);

  function personName(id: unknown) {
    if (typeof id !== "string") return null;
    const p = profiles.value.find((p) => p.id === id);
    return p ? p.full_name || p.email : null;
  }

  function formatWhen(value: unknown) {
    if (typeof value !== "string") return "";
    return formatDMYTime(value, locale.value);
  }

  function formatDay(value: unknown) {
    if (typeof value !== "string") return "";
    return formatDMY(value);
  }

  // Turns a stored type + params into text in the viewer's language, the page
  // it points at, and an icon. Rows carry no text of their own on purpose.
  function describe(n: AppNotification) {
    const p = n.params;
    const by = personName(p.assigned_by);
    const name = String(p.name ?? "");
    const base = { name, by: by ?? "", type: String(p.activity_type ?? ""), when: formatWhen(p.scheduled_at) };

    switch (n.type) {
      case "deal_assigned":
        return {
          icon: "i-lucide-briefcase",
          color: "primary" as const,
          text: by ? t("notifications.dealAssignedBy", base) : t("notifications.dealAssigned", base),
          link: `/crm/deals/${p.deal_id}`,
        };
      case "lead_assigned":
        return {
          icon: "i-lucide-user-plus",
          color: "primary" as const,
          text: by ? t("notifications.leadAssignedBy", base) : t("notifications.leadAssigned", base),
          link: `/crm/leads?id=${p.lead_id}`,
        };
      case "activity_scheduled":
        return {
          icon: "i-lucide-calendar-plus",
          color: "info" as const,
          text: by ? t("notifications.activityScheduledBy", base) : t("notifications.activityScheduled", base),
          link: `/crm/deals/${p.deal_id}`,
        };
      case "deal_hygiene":
        return {
          icon: "i-lucide-list-checks",
          color: "warning" as const,
          text: t("notifications.dealHygiene", { stale: Number(p.stale ?? 0), overdue: Number(p.overdue ?? 0) }),
          link: "/crm/follow-up",
        };
      case "deal_unassigned": {
        const rule = String(p.rule_name ?? "");
        const unassignedBy = personName(p.unassigned_by);
        return {
          icon: "i-lucide-user-x",
          color: "warning" as const,
          text: rule
            ? t("notifications.dealUnassignedRule", { ...base, rule })
            : unassignedBy
              ? t("notifications.dealUnassignedBy", { ...base, by: unassignedBy })
              : t("notifications.dealUnassigned", base),
          link: `/crm/deals/${p.deal_id}`,
        };
      }
      case "deals_auto_reassigned": {
        const rule = String(p.rule_name ?? "");
        if (p.deal_id) {
          return {
            icon: "i-lucide-shuffle",
            color: "info" as const,
            text: t("notifications.dealAutoReassigned", { rule, name: String(p.name ?? ""), to: personName(p.to) ?? "" }),
            link: `/crm/deals/${p.deal_id}`,
          };
        }
        const query = new URLSearchParams();
        if (p.pipeline_id) query.set("pipeline", String(p.pipeline_id));
        if (p.stage_id) query.set("stage", String(p.stage_id));
        return {
          icon: "i-lucide-shuffle",
          color: "info" as const,
          text: t("notifications.dealsAutoReassigned", { rule, count: Number(p.count ?? 0), stage: String(p.stage_name ?? "") }),
          link: `/crm/deals?${query.toString()}`,
        };
      }
      case "deals_unassigned": {
        // Opens the board already filtered to the unassigned deals in the
        // rule's stage, so the manager can reassign them straight away.
        const query = new URLSearchParams({ assignee: "unassigned" });
        if (p.pipeline_id) query.set("pipeline", String(p.pipeline_id));
        if (p.stage_id) query.set("stage", String(p.stage_id));
        return {
          icon: "i-lucide-users-round",
          color: "warning" as const,
          text: t("notifications.dealsUnassigned", {
            rule: String(p.rule_name ?? ""),
            count: Number(p.count ?? 0),
            stage: String(p.stage_name ?? ""),
          }),
          link: `/crm/deals?${query.toString()}`,
        };
      }
      case "visit_pending": {
        const vp = {
          ...base,
          kind: kindLabel(String(p.kind ?? "")),
          date: formatDay(p.visit_date),
          by: personName(p.requested_by) ?? "",
        };
        return {
          icon: "i-lucide-map-pin-check",
          color: "warning" as const,
          text:
            p.step === "final" && vp.by
              ? t("notifications.visitPendingFinal", vp)
              : vp.by
                ? t("notifications.visitPending", vp)
                : t("notifications.visitPendingNoBy", vp),
          link: `/crm/visits?open=${p.visit_id}`,
        };
      }
      case "work_order_assigned":
        return {
          icon: "i-lucide-hard-hat",
          color: "info" as const,
          text: t("notifications.workOrderAssigned", { kind: t(`cs.workOrders.kind.${String(p.kind ?? "installation")}`), name: String(p.subject_name ?? ""), date: formatDay(p.work_date) }),
          link: `/cs/confirmed-visits?date=${String(p.work_date ?? "")}`,
        };
      case "chat_handover":
        return {
          icon: "i-lucide-message-circle-warning",
          color: "warning" as const,
          text: t("notifications.chatHandover", { name: String(p.name ?? "") }),
          link: `/crm/chats?open=${p.conversation_id}`,
        };
      case "leave_request":
        return {
          icon: "i-lucide-calendar-heart",
          color: "warning" as const,
          text: p.kind === "delay"
            ? t("notifications.leaveRequestDelay", { by: personName(p.who) ?? "", date: formatDay(p.date), hours: Number(p.hours ?? 0) })
            : t("notifications.leaveRequestVacation", { by: personName(p.who) ?? "", type: String(p.type ?? ""), from: formatDay(p.from), to: formatDay(p.to), days: Number(p.days ?? 0) }),
          link: "/leave",
        };
      case "leave_decided": {
        const ok = p.approved === true;
        const approver = personName(p.by) ?? "";
        return {
          icon: ok ? "i-lucide-calendar-check" : "i-lucide-calendar-x",
          color: ok ? ("success" as const) : ("error" as const),
          text: p.kind === "delay"
            ? t(ok ? "notifications.leaveApprovedDelay" : "notifications.leaveRejectedDelay", { by: approver, date: formatDay(p.date) })
            : t(ok ? "notifications.leaveApprovedVacation" : "notifications.leaveRejectedVacation", { by: approver, type: String(p.type ?? ""), from: formatDay(p.from), to: formatDay(p.to) }),
          link: "/leave",
        };
      }
      case "task_assigned":
        return {
          icon: "i-lucide-list-checks",
          color: "primary" as const,
          text: by ? t("notifications.taskAssignedBy", base) : t("notifications.taskAssigned", base),
          link: "/tasks",
        };
      case "task_done":
        return {
          icon: "i-lucide-circle-check",
          color: "success" as const,
          text: by ? t("notifications.taskDoneBy", base) : t("notifications.taskDone", base),
          link: "/tasks",
        };
      case "work_request_done":
        return {
          icon: "i-lucide-circle-check",
          color: "success" as const,
          text: t("notifications.workRequestDone", { ...base, board: String(p.board ?? ""), stage: String(p.to_stage ?? "") }),
          link: `/crm/deals/${p.deal_id}`,
        };
      case "work_assigned":
        return {
          icon: "i-lucide-user-check",
          color: "primary" as const,
          text: by ? t("notifications.workAssignedBy", { ...base, board: String(p.board ?? "") }) : t("notifications.workAssigned", { ...base, board: String(p.board ?? "") }),
          link: workLink(p),
        };
      case "work_request_withdrawn":
        return {
          icon: "i-lucide-undo-2",
          color: "warning" as const,
          text: by ? t("notifications.workWithdrawnBy", { ...base, board: String(p.board ?? "") }) : t("notifications.workWithdrawn", { ...base, board: String(p.board ?? "") }),
          link: workLink(p),
        };
      case "work_request_created":
        return {
          icon: "i-lucide-inbox",
          color: "primary" as const,
          text: t("notifications.workRequestCreated", { ...base, board: String(p.board ?? "") }),
          link: workLink(p),
        };
      case "work_note_added":
        return {
          icon: "i-lucide-message-square-text",
          color: "warning" as const,
          text: t("notifications.workNoteAdded", { ...base, by: by ?? "", board: String(p.board ?? ""), note: String(p.note ?? "") }),
          link: `/crm/deals/${p.deal_id}`,
        };
      case "work_stage_changed":
        return {
          icon: "i-lucide-kanban",
          color: "info" as const,
          text: t("notifications.workStageChanged", { ...base, board: String(p.board ?? ""), stage: String(p.to_stage ?? "") }),
          link: `/crm/deals/${p.deal_id}`,
        };
      case "visit_update": {
        const status = String(p.status ?? "approved");
        return {
          icon: status === "rejected" || status === "cancelled" ? "i-lucide-map-pin-x" : "i-lucide-map-pin-check",
          color: status === "rejected" ? ("error" as const) : ("primary" as const),
          text: t(`notifications.visitUpdate.${status}`, {
            ...base,
            kind: kindLabel(String(p.kind ?? "")),
            date: formatDay(p.visit_date),
          }),
          link: `/crm/visits?open=${p.visit_id}`,
        };
      }
      default:
        return {
          icon: "i-lucide-alarm-clock",
          color: "warning" as const,
          text: t("notifications.activityReminder", { ...base, attempt: Number(p.attempt ?? 1), max: Number(p.max ?? 4) }),
          link: `/crm/deals/${p.deal_id}`,
        };
    }
  }

  async function load() {
    const [{ data: rows }, { data: people }] = await Promise.all([
      supabase.from("notifications").select("*").order("created_at", { ascending: false }).limit(PAGE_SIZE),
      supabase.from("profiles").select("id, full_name, email"),
    ]);
    items.value = (rows ?? []) as AppNotification[];
    profiles.value = people ?? [];
    await loadTypes();
  }

  async function markRead(n: AppNotification) {
    if (n.is_read) return;
    n.is_read = true;
    await supabase.from("notifications").update({ is_read: true }).eq("id", n.id);
  }

  async function markAllRead() {
    const unread = items.value.filter((n) => !n.is_read);
    if (!unread.length) return;
    unread.forEach((n) => (n.is_read = true));
    await supabase
      .from("notifications")
      .update({ is_read: true })
      .in(
        "id",
        unread.map((n) => n.id),
      );
  }

  return { items, open, unreadCount, describe, load, markRead, markAllRead };
}

// Call once, from the layout: loads the list, then listens for new rows for
// this user (Realtime applies the table's RLS, so only their own arrive) and
// surfaces each one as a toast, plus a desktop notification when the tab is
// in the background and the user has allowed them.
export function useNotificationsRealtime() {
  const supabase = useSupabaseClient();
  const user = useSupabaseUser();
  const toast = useToast();
  const { t } = useI18n();
  const { items, open, describe, load, markRead } = useNotifications();

  let channel: RealtimeChannel | null = null;
  let subscribedFor: string | null = null;

  function stop() {
    if (channel) supabase.removeChannel(channel);
    channel = null;
    subscribedFor = null;
  }

  async function start(userId: string) {
    if (subscribedFor === userId) return;
    stop();
    subscribedFor = userId;
    await load();

    channel = supabase
      .channel(`notifications:${userId}`)
      .on(
        "postgres_changes",
        { event: "INSERT", schema: "public", table: "notifications", filter: `user_id=eq.${userId}` },
        (payload) => {
          const n = payload.new as AppNotification;
          if (items.value.some((x) => x.id === n.id)) return;
          items.value = [n, ...items.value].slice(0, 100);

          const d = describe(n);
          playNotificationSound();
          toast.add({
            title: d.text,
            icon: d.icon,
            color: d.color,
            duration: 8000,
            actions: [
              {
                label: t("notifications.open"),
                color: "neutral",
                variant: "outline",
                onClick: () => {
                  markRead(n);
                  open.value = false;
                  navigateTo(d.link);
                },
              },
            ],
          });

          if (import.meta.client && document.hidden && "Notification" in window && Notification.permission === "granted") {
            new Notification(t("nav.appName"), { body: d.text, tag: n.id, silent: false });
          }
        },
      )
      .subscribe();
  }

  if (import.meta.client) {
    watch(
      () => user.value?.sub as string | undefined,
      (id) => {
        if (id) start(id);
        else stop();
      },
      { immediate: true },
    );
    // Browsers only allow sound after the user has interacted with the page,
    // so the first click or key press unlocks the notification chime.
    window.addEventListener("pointerdown", unlockAudio, { once: true });
    window.addEventListener("keydown", unlockAudio, { once: true });
    onBeforeUnmount(() => {
      stop();
      window.removeEventListener("pointerdown", unlockAudio);
      window.removeEventListener("keydown", unlockAudio);
    });
  }
}
