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
  sell?: number; // the selling price of the line before VAT (kept so the financial offer of a tender can price every line)
}
// an official tender: the technical and the financial offer, in one file or in two
export interface SolarTender {
  mode: "one" | "two";
  validity?: string;
  place?: string;
  supplyTime?: string;
  payFirstPct?: number;
  payFirstLabel?: string;
  paySecondLabel?: string;
  excludes?: string[];
}
// a saved offer keeps all of this, so it prints the same after the settings change
export interface SolarOfferData {
  lang?: "en" | "ar"; // the language of the printed offer; English when absent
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
  tender?: SolarTender; // an official tender: technical and financial offers kept apart
  analysis?: SolarAnalysisInput; // the two optional pages: yearly savings, payback and net position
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

// catalog lines of the categories that have no offer yet (hybrid, off-grid, pumping)
export const CATALOG_EXTRA_SLOTS = { battery: "Battery", battery_bdu: "Battery control unit", battery_expand: "Battery expansion", reactor: "AC output reactor", dc_breaker: "DC breaker", fuse: "Fuses", spd: "Surge protection" } as const;
export const CATALOG_CATEGORIES = ["on_grid", "off_grid", "hybrid", "pumping", "heaters"] as const;
export type CatalogCategory = (typeof CATALOG_CATEGORIES)[number];

// stations are PV-1000, water heaters SWH-1001: one run of numbers for both
export const solarRef = (seq: number | null | undefined, revision = 0, category = "on_grid") => {
  const prefix = category === "water_heater" ? "SWH" : "PV";
  return seq ? `${prefix}-${seq}${revision ? ` R${revision}` : ""}` : `${prefix}-—`;
};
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

// ---- the optional "savings and payback" pages, as the company's savings sheet does it:
// the energy the station saves each month, at the tariff, with the tariff rising every year; the station price is paid back from the savings
export interface SolarAnalysisInput {
  monthlyKwh: number; // kWh saved each month (the company sheet uses 140 per kWp, or a PVsyst figure)
  tariff: number; // EGP per kWh in the first year
  escalationPct: number; // yearly rise of the tariff
  degradationPct: number; // yearly drop of the panels' output; 0 when not used
  years: number; // years shown
  startYear: number;
}
export const SOLAR_ANALYSIS_KWH_PER_KWP = 140; // a month
export const solarAnalysisDefaults = (kwp: number, year: number): SolarAnalysisInput => ({
  monthlyKwh: Math.round(kwp * SOLAR_ANALYSIS_KWH_PER_KWP * 10) / 10,
  tariff: 2.74,
  escalationPct: 10,
  degradationPct: 0,
  years: 12,
  startYear: year,
});
export interface SolarAnalysisYear { n: number; fy: string; tariff: number; kwh: number; saving: number; cumulative: number; net: number }
export function solarAnalysis(a: SolarAnalysisInput, price: number) {
  const N = Math.max(1, Math.min(40, Math.round(a.years) || 12));
  const rows: SolarAnalysisYear[] = [];
  let cumulative = 0;
  for (let n = 1; n <= 40; n++) {
    const tariff = a.tariff * Math.pow(1 + a.escalationPct / 100, n - 1);
    const kwh = a.monthlyKwh * 12 * Math.pow(1 - a.degradationPct / 100, n - 1);
    const saving = kwh * tariff;
    cumulative += saving;
    rows.push({ n, fy: `${a.startYear + n - 1}/${a.startYear + n}`, tariff, kwh, saving, cumulative, net: cumulative - price });
  }
  let payback: number | null = null;
  for (let i = 0; i < rows.length; i++) {
    if (rows[i]!.net >= 0) {
      payback = i + (price - (i ? rows[i - 1]!.cumulative : 0)) / rows[i]!.saving;
      break;
    }
  }
  let months = payback === null ? 0 : Math.round(payback * 12);
  const shown = rows.slice(0, N);
  const totalSaving = shown[N - 1]!.cumulative;
  // internal rate of return of the price against the yearly savings
  let irr: number | null = null;
  if (price > 0 && totalSaving > price) {
    let lo = -0.9;
    let hi = 10;
    const npv = (r: number) => -price + shown.reduce((acc, x) => acc + x.saving / Math.pow(1 + r, x.n), 0);
    for (let k = 0; k < 80; k++) {
      const mid = (lo + hi) / 2;
      if (npv(mid) > 0) lo = mid;
      else hi = mid;
    }
    irr = (lo + hi) / 2;
  }
  return {
    rows: shown,
    monthlySaving: a.monthlyKwh * a.tariff,
    firstYear: rows[0]!.saving,
    payback,
    paybackYears: Math.floor(months / 12),
    paybackMonths: months % 12,
    totalSaving,
    netGain: totalSaving - price,
    irr,
  };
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
  lang?: "en" | "ar";
  edits: Record<string, Record<string, string | number>>;
  // absent in templates saved before these could be changed
  scope?: SolarScopeLine[];
  excludes?: string[];
  prerequisites?: string[];
}

// The financial offer of a tender: the price of each printed line, the totals and the payment split.
// Each line's own selling price is spread over the whole price (hidden lines such as installation, rounding, a typed price).
export function solarTenderPrices(d: SolarOfferData) {
  const vatPct = d.vatPct ?? 14;
  const excl = round2(d.vatIncluded ? d.total / (1 + vatPct / 100) : d.total);
  const sells = d.boq.map((r) => r.sell ?? 0);
  const weight = sells.reduce((a, b) => a + b, 0);
  let lines: number[] | null = null;
  if (weight > 0 && sells.every((s) => s > 0)) {
    lines = sells.map((s) => round2((s / weight) * excl));
    lines[lines.length - 1] = round2(excl - lines.slice(0, -1).reduce((a, b) => a + b, 0));
  }
  const vat = Math.round((excl * vatPct) / 100);
  const first = Math.round(((d.tender?.payFirstPct ?? 70) * excl) / 100);
  return { vatPct, excl, vat, incl: Math.round(excl) + vat, lines, first, second: Math.round(excl) - first };
}
