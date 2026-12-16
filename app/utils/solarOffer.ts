// On-Grid Solar PV offers: what the administrator sets, what the sales agent enters, and how one becomes the other.
// The quantity rules are the ones the company's offers follow (10 m of DC cable per kWp, and so on).
export interface SolarInverter {
  maxKwp: number;
  model: string;
  kw: number;
  strings: number;
  combinerBreaker: string;
  acCable: string;
  acBreaker: string;
}
export type SolarBasis = "fixed" | "per_kwp" | "per_panel";
// one line of the offer: which components fill it is decided by the catalog, how much of it by this rule
export interface SolarLineRule {
  key: string;
  component: string;
  basis: SolarBasis;
  qty: number;
  print?: boolean; // false: priced, but not listed in the bill of quantities (installation, transport)
}
export interface SolarScopeLine {
  work: string;
  description: string;
  included: boolean;
}
export interface SolarSettings {
  validityDays: number;
  downPaymentPct: number;
  vatPct: number;
  priceRounding: number;
  savings?: Partial<SolarSavingsSettings>;
  margins?: Record<string, { maxKwp: number; pct: number }[]>; // per category: the margin by station size
  quickSizes?: number[];
  warranty: { systemMonths: number; panelPerformanceYears: number; panelProductYears: number; inverterYears: number; structureYears: number };
  lines: SolarLineRule[];
  scope: SolarScopeLine[];
  prerequisites: string[];
  excludes: string[];
}
export type SolarMounting = "roof" | "ground";
export interface SolarBoqRow {
  key: string;
  component: string;
  brand: string;
  spec: string;
  qty: number | null;
  unit: string;
  origin: string;
  warranty: string;
}
// a saved offer keeps all of this, so it prints the same after the settings change
export interface SolarOfferData {
  clientName: string;
  targetKwp: number;
  mounting: SolarMounting;
  date: string; // YYYY-MM-DD
  validityDays: number;
  downPaymentPct: number;
  total: number;
  vatIncluded?: boolean; // the total already has VAT in it
  vatPct?: number;
  picks?: Record<string, string>; // the component chosen for each line
  qty?: Record<string, number>; // quantities typed over the rules
  panels: number;
  panelWp: number;
  panelBrand: string;
  inverterBrand: string;
  inverter: SolarInverter;
  warranty: SolarSettings["warranty"];
  boq: SolarBoqRow[];
  designBasis: string[];
  agent?: { name: string; phone: string; email: string }; // the salesperson of the deal, as printed
  savings?: SolarSavings; // only when the client's bill or consumption was entered
  scope: SolarScopeLine[];
  prerequisites: string[];
  excludes: string[];
}

// what solar_compute() answers; "cost" only for those who may see costs
export interface SolarComputed {
  lines: { key: string; component: string; componentId: string | null; qty: number; unit: string; spec: string; options: { id: string; label: string; fits?: boolean }[]; brand?: string; model?: string; origin?: string; warranty?: string; watts?: number | null; kw?: number | null }[];
  boq: SolarBoqRow[];
  picks: Record<string, string>;
  missing: string[];
  panels: number;
  panelWp: number;
  panelBrand: string;
  inverterBrand: string;
  inverter: SolarInverter | null;
  vatPct: number;
  excl: number;
  incl: number;
  cost?: SolarCost;
}
export interface SolarCost {
  lines: { key: string; component: string; item: string; qty: number; supplier: string; unitCost: number; cost: number; markup: number; sell: number }[];
  cost: number;
  excl: number;
  margin: number;
  stationMargin?: number; // the size's default
  margin_pct?: number; // the one this price uses
}

const round2 = (n: number) => Math.round(n * 100) / 100;
export const solarActualKwp = (panels: number, panelWp: number) => round2((panels * panelWp) / 1000);
export const solarDcAc = (kwp: number, inverterKw: number) => (inverterKw ? round2(kwp / inverterKw).toFixed(2) : "—");

export function solarDesignBasis(rules: SolarLineRule[], boq: SolarBoqRow[], targetKwp: number, actualKwp: number): string[] {
  const rates = rules
    .filter((r) => r.basis !== "fixed" && ["dc", "tray"].includes(r.key))
    .map((r) => `${r.component} ${round2(r.qty)} ${boq.find((b) => b.key === r.key)?.unit ?? ""} per ${r.basis === "per_kwp" ? "kWp" : "module"}`);
  return [`Design target ${targetKwp} kWp; actual ${actualKwp} kWp`, "Maximum 8 modules per string", "Maximum DC/AC ratio 1.25", ...rates, "Grid-tied with net-metering"];
}

// the short list on the price page, from the same quantities
export function solarPriceLines(d: SolarOfferData): { item: string; description: string; qty: string }[] {
  return [
    ...d.boq.map((r) => ({ item: r.component, description: `${r.brand.replace(/ or equivalent$/i, "")} · ${r.spec}`, qty: `${r.qty ?? 0} ${r.unit}` })),
    { item: "Installation & mobilisation", description: "System installation and delivery", qty: "1 set" },
  ];
}

// catalog lines of the categories that have no offer yet (hybrid, off-grid, pumping)
export const CATALOG_EXTRA_SLOTS = { battery: "Battery", battery_bdu: "Battery control unit", battery_expand: "Battery expansion", reactor: "AC output reactor", dc_breaker: "DC breaker", fuse: "Fuses", spd: "Surge protection" } as const;
export const CATALOG_CATEGORIES = ["on_grid", "off_grid", "hybrid", "pumping", "heaters"] as const;
export type CatalogCategory = (typeof CATALOG_CATEGORIES)[number];

export const solarRef = (seq: number | null | undefined, revision = 0) => (seq ? `PV-${seq}${revision ? ` R${revision}` : ""}` : "PV-—");
export const solarValidUntil = (date: string, days: number) => {
  const d = new Date(`${date}T12:00:00`);
  d.setDate(d.getDate() + days);
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
};

// ---- savings and payback, as the company's "Self-consumption" sheet does it: all the production, at the client's tariff price
export interface SolarSavingsSettings {
  pricePerKwh: number; // EGP, the same for every kind of client
  yieldPerKwp: number; // kWh a year from each kWp
  degradeFirstPct: number;
  degradePct: number;
  omPerYear: number; // cleaning and maintenance taken off each year
  increases: number[]; // tariff rise in %, from year 2 on; the last one repeats
}
export interface SolarSavings extends Omit<SolarSavingsSettings, "pricePerKwh"> {
  basis: "bill" | "kwh";
  annual: number; // what was typed: EGP a year, or kWh a year
  monthlyKwh: number;
  price: number; // today's price per kWh
}
export const SOLAR_YEARS = 25;

export function solarSavingsSettings(s?: Partial<SolarSavingsSettings>): SolarSavingsSettings {
  return {
    pricePerKwh: s?.pricePerKwh ?? 2.75,
    yieldPerKwp: s?.yieldPerKwp ?? 1750,
    degradeFirstPct: s?.degradeFirstPct ?? 0.7,
    degradePct: s?.degradePct ?? 0.5,
    omPerYear: s?.omPerYear ?? 0,
    increases: Array.from({ length: SOLAR_YEARS - 1 }, (_, i) => s?.increases?.[i] ?? [4, 4, 4, 7, 7][i] ?? 5),
  };
}

export interface SolarSavingsYear { year: number; price: number; kwh: number; saving: number; cumulative: number }
export function solarSavingsYears(s: SolarSavings, kwp: number, systemPrice: number) {
  const years: SolarSavingsYear[] = [];
  let price = s.price;
  let kwh = kwp * s.yieldPerKwp * (1 - s.degradeFirstPct / 100);
  let cumulative = 0;
  let payback: number | null = null;
  for (let year = 1; year <= SOLAR_YEARS; year++) {
    if (year > 1) {
      price *= 1 + (s.increases[Math.min(year - 2, s.increases.length - 1)] ?? 0) / 100;
      kwh *= 1 - s.degradePct / 100;
    }
    const saving = kwh * price - s.omPerYear;
    if (payback === null && saving > 0 && cumulative + saving >= systemPrice) payback = year - 1 + (systemPrice - cumulative) / saving;
    cumulative += saving;
    years.push({ year, price, kwh, saving, cumulative });
  }
  return { years, payback, total: cumulative };
}

// a starting point for new offers: what was chosen, not what it cost that day
export interface SolarOfferTemplate {
  targetKwp: number;
  mounting: SolarMounting;
  validityDays: number;
  downPaymentPct: number;
  vatIncluded: boolean;
  picks: Record<string, string>;
  qty: Record<string, number>;
  margin: number | null;
  edits: Record<string, Record<string, string | number>>;
}
