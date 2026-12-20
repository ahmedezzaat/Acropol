// Single source of truth for what a "module" is (one home-page tile), its
// underlying permission "resources" (the exact `module` strings stored in
// role_permissions), and each resource's available actions. Consumed by the
// home page icon grid, the admin role editor, the CRM sidebar nav, and
// route-guard middleware. Adding a future module is just appending an entry
// here — no schema or framework change needed.
//
// Labels are i18n keys (resolved with $t() at render time), not literal
// text, so this stays a single source of truth across locales too.

export interface ModuleActionDef {
  key: string;
  labelKey: string;
}

export interface ModuleResourceDef {
  key: string;
  labelKey: string;
  actions: ModuleActionDef[];
}

export interface ModuleDef {
  key: string;
  labelKey: string;
  icon: string;
  route: string;
  resources: ModuleResourceDef[];
}

function crud(resourceKey: string): ModuleActionDef[] {
  return [
    { key: "create", labelKey: `resources.${resourceKey}.actions.create` },
    { key: "edit", labelKey: `resources.${resourceKey}.actions.edit` },
    { key: "delete", labelKey: `resources.${resourceKey}.actions.delete` },
  ];
}

// Read only: the resource can be looked at (the records the role may see) but nothing can be created,
// changed or deleted. Reading needs no more than any permission on the resource, so this is the smallest one.
function readOnly(resourceKey: string): ModuleActionDef {
  return { key: "view", labelKey: `resources.${resourceKey}.actions.view` };
}

// The pages of Settings. Each one is its own permission (action) on the
// "settings" resource, so a role can be allowed to manage some of them without
// being an administrator. Order here is the order they show in the menu.
export interface SettingsItemDef {
  key: string;
  path: string;
  titleKey: string;
  icon: string;
}
export const SETTINGS_ITEMS: SettingsItemDef[] = [
  { key: "users", path: "/admin/users", titleKey: "admin.users.title", icon: "i-lucide-users" },
  { key: "roles", path: "/admin/roles", titleKey: "admin.roles.title", icon: "i-lucide-shield" },
  { key: "pipelines", path: "/admin/pipelines", titleKey: "admin.pipelines.title", icon: "i-lucide-git-branch" },
  { key: "activity_types", path: "/admin/activity-types", titleKey: "admin.activityTypes.title", icon: "i-lucide-list-checks" },
  { key: "product_categories", path: "/admin/product-categories", titleKey: "admin.productCategories.title", icon: "i-lucide-tags" },
  { key: "customer_categories", path: "/admin/customer-categories", titleKey: "admin.customerCategories.title", icon: "i-lucide-layers" },
  { key: "teams", path: "/admin/teams", titleKey: "admin.teams.title", icon: "i-lucide-users-round" },
  { key: "automation", path: "/admin/automation", titleKey: "admin.automation.title", icon: "i-lucide-zap" },
  { key: "service_areas", path: "/admin/service-areas", titleKey: "admin.serviceAreas.title", icon: "i-lucide-map" },
  { key: "cs_pipelines", path: "/admin/cs-pipelines", titleKey: "admin.csPipelines.title", icon: "i-lucide-workflow" },
  { key: "visit_types", path: "/admin/visit-types", titleKey: "admin.visitTypes.title", icon: "i-lucide-map-pinned" },
  { key: "integrations", path: "/admin/integrations", titleKey: "admin.integrations.title", icon: "i-lucide-plug" },
  { key: "work_pipelines", path: "/admin/work-pipelines", titleKey: "admin.workPipelines.title", icon: "i-lucide-kanban" },
  { key: "whatsapp_ai", path: "/admin/whatsapp-ai", titleKey: "admin.whatsappAi.title", icon: "i-lucide-bot-message-square" },
  { key: "leave", path: "/admin/leave", titleKey: "admin.leave.title", icon: "i-lucide-calendar-heart" },
  { key: "notification_emails", path: "/admin/notification-emails", titleKey: "admin.notificationEmails.title", icon: "i-lucide-mail" },
];

// Ready-made reports. Each one is its own permission (action) on the "reports"
// resource, so a role can be allowed to open some reports and not others.
export interface ReportDef {
  key: string;
  path: string;
  titleKey: string;
  descriptionKey: string;
  icon: string;
}
export const REPORTS: ReportDef[] = [
  { key: "maintenance_done", path: "/cs/reports/maintenance-done", titleKey: "reports.maintenanceDone.title", descriptionKey: "reports.maintenanceDone.description", icon: "i-lucide-wrench" },
  { key: "maintenance_rescheduled", path: "/cs/reports/maintenance-rescheduled", titleKey: "reports.maintenanceRescheduled.title", descriptionKey: "reports.maintenanceRescheduled.description", icon: "i-lucide-calendar-sync" },
  { key: "spare_parts_used", path: "/cs/reports/spare-parts-used", titleKey: "reports.sparePartsUsed.title", descriptionKey: "reports.sparePartsUsed.description", icon: "i-lucide-package" },
];

// Which Settings page a path belongs to (/admin/roles/123 -> "roles"), or null
// for the Settings hub itself.
export function settingsKeyForPath(path: string) {
  return SETTINGS_ITEMS.find((i) => path === i.path || path.startsWith(`${i.path}/`))?.key ?? null;
}

export const MODULES: ModuleDef[] = [
  {
    key: "crm",
    labelKey: "modules.crm.label",
    icon: "i-lucide-briefcase",
    route: "/crm",
    resources: [
      {
        key: "crm_leads",
        labelKey: "resources.crm_leads.label",
        actions: [
          // Shows the Leads tab and the leads list / profile pages.
          { key: "view", labelKey: "resources.crm_leads.actions.view" },
          ...crud("crm_leads"),
          { key: "assign", labelKey: "resources.crm_leads.actions.assign" },
          { key: "view_all", labelKey: "resources.crm_leads.actions.view_all" },
        ],
      },
      {
        // Tele-sales: hand interested leads over to the sales team, and see everyone's calls (the calls are the lead's activities).
        key: "crm_telesales",
        labelKey: "resources.crm_telesales.label",
        actions: [
          { key: "handoff", labelKey: "resources.crm_telesales.actions.handoff" },
          { key: "view_all", labelKey: "resources.crm_telesales.actions.view_all" },
        ],
      },
      {
        // KPIs: yourself, your team (team leaders) or everybody (view all); "manage" sets the targets.
        key: "crm_kpi",
        labelKey: "resources.crm_kpi.label",
        actions: [
          { key: "view", labelKey: "resources.crm_kpi.actions.view" },
          { key: "view_all", labelKey: "resources.crm_kpi.actions.view_all" },
          { key: "manage", labelKey: "resources.crm_kpi.actions.manage" },
        ],
      },
      {
        key: "crm_deals",
        labelKey: "resources.crm_deals.label",
        actions: [
          readOnly("crm_deals"),
          ...crud("crm_deals"),
          { key: "assign", labelKey: "resources.crm_deals.actions.assign" },
          { key: "view_all", labelKey: "resources.crm_deals.actions.view_all" },
        ],
      },
      { key: "crm_quotes", labelKey: "resources.crm_quotes.label", actions: [readOnly("crm_quotes"), ...crud("crm_quotes")] },
      {
        // Price offers (On-Grid Solar PV): each person sees their own, a team leader the team's, "view all" all.
        key: "crm_offers",
        labelKey: "resources.crm_offers.label",
        actions: [
          { key: "view", labelKey: "resources.crm_offers.actions.view" },
          // making an offer, per type; saving is checked against the same name by the database
          { key: "create_water_heater", labelKey: "resources.crm_offers.actions.create_water_heater" },
          { key: "create_on_grid", labelKey: "resources.crm_offers.actions.create_on_grid" },
          { key: "create_off_grid", labelKey: "resources.crm_offers.actions.create_off_grid" },
          { key: "create_hybrid", labelKey: "resources.crm_offers.actions.create_hybrid" },
          { key: "view_all", labelKey: "resources.crm_offers.actions.view_all" },
          { key: "view_cost", labelKey: "resources.crm_offers.actions.view_cost" },
          { key: "configure", labelKey: "resources.crm_offers.actions.configure" },
        ],
      },
      {
        // Field trips (مأمورية) and inspections (معاينة): requested on a deal,
        // approved by the requester's team leader and then by anyone with
        // "approve" or "view all" here.
        key: "crm_visits",
        labelKey: "resources.crm_visits.label",
        actions: [
          readOnly("crm_visits"),
          { key: "create", labelKey: "resources.crm_visits.actions.create" },
          { key: "edit", labelKey: "resources.crm_visits.actions.edit" },
          { key: "approve", labelKey: "resources.crm_visits.actions.approve" },
          { key: "view_all", labelKey: "resources.crm_visits.actions.view_all" },
        ],
      },
      {
        // WhatsApp chats the assistant has with people who are not yet contacts: read them, answer
        // from the inbox, and turn one into a contact by hand.
        key: "crm_chats",
        labelKey: "resources.crm_chats.label",
        actions: [
          { key: "view", labelKey: "resources.crm_chats.actions.view" },
          { key: "reply", labelKey: "resources.crm_chats.actions.reply" },
          { key: "create_contact", labelKey: "resources.crm_chats.actions.create_contact" },
        ],
      },
      {
        key: "crm_customers",
        labelKey: "resources.crm_customers.label",
        actions: [
          readOnly("crm_customers"),
          ...crud("crm_customers"),
          { key: "assign", labelKey: "resources.crm_customers.actions.assign" },
          // Push a customer to Customer Service: fill the gaps, assign an agent, add products.
          { key: "push_to_cs", labelKey: "resources.crm_customers.actions.push_to_cs" },
          { key: "view_all", labelKey: "resources.crm_customers.actions.view_all" },
        ],
      },
    ],
  },
  {
    // The technical office: the boards of the sub-workflows. The resource keeps its
    // original key ("crm_work") so the permissions already granted keep working.
    key: "technical_office",
    labelKey: "modules.technical_office.label",
    icon: "i-lucide-drafting-compass",
    route: "/technical-office",
    resources: [
      {
        // The boards of the sub-workflows (e.g. the technical office): see them, and
        // move / assign the items. Any action opens the boards.
        key: "crm_work",
        labelKey: "resources.crm_work.label",
        actions: [
          { key: "view", labelKey: "resources.crm_work.actions.view" },
          { key: "edit", labelKey: "resources.crm_work.actions.edit" },
        ],
      },
      {
        // The files uploaded from the technical office (they show in the deal's Files tab too).
        key: "crm_work_files",
        labelKey: "resources.crm_work_files.label",
        actions: [
          { key: "view", labelKey: "resources.crm_work_files.actions.view" },
          { key: "create", labelKey: "resources.crm_work_files.actions.create" },
          { key: "edit", labelKey: "resources.crm_work_files.actions.edit" },
          { key: "delete", labelKey: "resources.crm_work_files.actions.delete" },
          // From the deal's Files tab: move a technical office file into the proposal section.
          { key: "move_to_quote", labelKey: "resources.crm_work_files.actions.move_to_quote" },
          // ...and back: move a proposal file into the technical office's files.
          { key: "move_from_quote", labelKey: "resources.crm_work_files.actions.move_from_quote" },
        ],
      },
      {
        // The proposal (عرض السعر) section of a card's window on the board.
        key: "crm_work_quotes",
        labelKey: "resources.crm_work_quotes.label",
        actions: [
          { key: "view", labelKey: "resources.crm_work_quotes.actions.view" },
          { key: "create", labelKey: "resources.crm_work_quotes.actions.create" },
        ],
      },
    ],
  },
  {
    // Customer service: customers (everyone the CRM won, plus ones added here)
    // with a richer profile and their products / installation progress.
    key: "customer_service",
    labelKey: "modules.customer_service.label",
    icon: "i-lucide-headset",
    route: "/cs",
    resources: [
      {
        key: "cs_customers",
        labelKey: "resources.cs_customers.label",
        actions: [
          readOnly("cs_customers"),
          ...crud("cs_customers"),
          // Give a customer to a Customer Service agent.
          { key: "assign", labelKey: "resources.cs_customers.actions.assign" },
          // Without it an agent sees only the customers assigned to them.
          { key: "view_all", labelKey: "resources.cs_customers.actions.view_all" },
          // Export the customers list to CSV.
          { key: "export", labelKey: "resources.cs_customers.actions.export" },
        ],
      },
      {
        // Maintenance of operating products: appointments, visits done,
        // cancellations and notes. Any one of these opens the Maintenance pages.
        key: "cs_maintenance",
        labelKey: "resources.cs_maintenance.label",
        actions: [
          { key: "view", labelKey: "resources.cs_maintenance.actions.view" },
          { key: "schedule", labelKey: "resources.cs_maintenance.actions.schedule" },
          { key: "complete", labelKey: "resources.cs_maintenance.actions.complete" },
          // delete a work order (a copy is kept)
          { key: "delete_work_orders", labelKey: "resources.cs_maintenance.actions.delete_work_orders" },
          { key: "cancel", labelKey: "resources.cs_maintenance.actions.cancel" },
          { key: "note", labelKey: "resources.cs_maintenance.actions.note" },
          // The Confirmed visits page: only the visits assigned to me, or every one.
          { key: "view_confirmed_own", labelKey: "resources.cs_maintenance.actions.view_confirmed_own" },
          // Change the spare part prices on the confirm-visit / done windows (before the work order is made).
          { key: "override_prices", labelKey: "resources.cs_maintenance.actions.override_prices" },
          { key: "view_confirmed_all", labelKey: "resources.cs_maintenance.actions.view_confirmed_all" },
        ],
      },
      {
        // The parts of each product category, with their price.
        key: "cs_spare_parts",
        labelKey: "resources.cs_spare_parts.label",
        actions: [readOnly("cs_spare_parts"), ...crud("cs_spare_parts")],
      },
      {
        // What a maintenance visit costs in each area.
        key: "cs_visit_costs",
        labelKey: "resources.cs_visit_costs.label",
        actions: [
          { key: "view", labelKey: "resources.cs_visit_costs.actions.view" },
          { key: "edit", labelKey: "resources.cs_visit_costs.actions.edit" },
        ],
      },
      {
        // Ready-made reports (one action per report), viewed on screen and exported to PDF.
        key: "reports",
        labelKey: "resources.reports.label",
        actions: REPORTS.map((r) => ({ key: r.key, labelKey: r.titleKey })),
      },
    ],
  },
  {
    // Leave is open to everyone (each person asks for a vacation or a delay permission and sees their
    // own balances); this entry only lets a role approve requests and see everyone's. It has no tile
    // or menu of its own.
    key: "leave",
    labelKey: "modules.leave.label",
    icon: "i-lucide-calendar-heart",
    route: "/leave",
    resources: [
      {
        key: "leave",
        labelKey: "resources.leave.label",
        actions: [
          { key: "approve", labelKey: "resources.leave.actions.approve" },
          { key: "view_all", labelKey: "resources.leave.actions.view_all" },
        ],
      },
    ],
  },
  {
    // Tasks are open to everyone (each person sees the tasks they gave or were given); this entry
    // only lets a role also see everyone's tasks. It has no tile or menu of its own.
    key: "tasks",
    labelKey: "modules.tasks.label",
    icon: "i-lucide-list-checks",
    route: "/tasks",
    resources: [
      {
        key: "tasks",
        labelKey: "resources.tasks.label",
        actions: [{ key: "view_all", labelKey: "resources.tasks.actions.view_all" }],
      },
    ],
  },
  {
    // Settings is reached through its own entry on the home page and sidebar,
    // not as a module tile; it is listed here so roles can grant its pages.
    key: "settings",
    labelKey: "nav.settings",
    icon: "i-lucide-settings",
    route: "/admin",
    resources: [
      {
        key: "settings",
        labelKey: "nav.settings",
        actions: SETTINGS_ITEMS.map((i) => ({ key: i.key, labelKey: i.titleKey })),
      },
    ],
  },
];

export function findModule(moduleKey: string) {
  return MODULES.find((m) => m.key === moduleKey);
}

export function findResource(resourceKey: string) {
  for (const module of MODULES) {
    const resource = module.resources.find((r) => r.key === resourceKey);
    if (resource) return { module, resource };
  }
  return undefined;
}

// The Maintenance permissions that open the Maintenance pages. The two
// "confirmed visits" permissions open only the Confirmed visits page.
export const MAINTENANCE_FULL_ACTIONS = ["view", "schedule", "complete", "cancel", "note"];
export const CONFIRMED_VISIT_ACTIONS = ["view_confirmed_own", "view_confirmed_all"];
