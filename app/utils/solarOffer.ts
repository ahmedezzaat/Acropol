// On-Grid Solar PV offers: what the administrator sets, what the sales agent enters, and how one becomes the other.
// The quantity rules are the ones the company's offers follow (10 m of DC cable per kWp, and so on).
export interface SolarInverterRule {
  maxKwp: number;
  model: string;
  kw: number;
  strings: number;
  combinerBreaker: string;
  acCable: string;
  acBreaker: string;
}
export type SolarBasis = "fixed" | "per_kwp" | "per_panel";
export interface SolarItemRule {
  key: string;
  component: string;
  brand: string;
  spec: string;
  unit: string;
  origin: string;
  warranty: string;
  basis: SolarBasis;
  qty: number;
}
export interface SolarScopeLine {
  work: string;
  description: string;
  included: boolean;
}
export interface SolarSettings {
  panelBrand: string;
  panelWp: number;
  inverterBrand: string;
  validityDays: number;
  downPaymentPct: number;
  allowPriceEdit: boolean;
  warranty: { systemMonths: number; panelPerformanceYears: number; panelProductYears: number; inverterYears: number; structureYears: number };
  inverters: SolarInverterRule[];
  prices: { kwp: number; price: number }[];
  items: SolarItemRule[];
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
  panels: number;
  panelWp: number;
  panelBrand: string;
  inverterBrand: string;
  inverter: SolarInverterRule;
  warranty: SolarSettings["warranty"];
  boq: SolarBoqRow[];
  designBasis: string[];
  scope: SolarScopeLine[];
  prerequisites: string[];
  excludes: string[];
}

const round2 = (n: number) => Math.round(n * 100) / 100;
export const solarPanels = (targetKwp: number, panelWp: number) => (targetKwp > 0 && panelWp > 0 ? Math.max(1, Math.round((targetKwp * 1000) / panelWp)) : 0);
export const solarActualKwp = (panels: number, panelWp: number) => round2((panels * panelWp) / 1000);
export const solarDcAc = (kwp: number, inverterKw: number) => (inverterKw ? round2(kwp / inverterKw).toFixed(2) : "—");
export const solarInverterFor = (rules: SolarInverterRule[], targetKwp: number) =>
  [...rules].sort((a, b) => a.maxKwp - b.maxKwp).find((r) => targetKwp <= r.maxKwp) ?? null;

// the price set for a system size, if there is one
export const solarPriceFor = (s: SolarSettings, targetKwp: number) => s.prices.find((p) => Number(p.kwp) === targetKwp)?.price ?? null;

export function solarBoq(s: SolarSettings, targetKwp: number, panels: number, inv: SolarInverterRule): SolarBoqRow[] {
  const values: Record<string, string> = {
    panelBrand: s.panelBrand,
    panelWp: String(s.panelWp),
    inverterBrand: s.inverterBrand,
    model: inv.model,
    strings: String(inv.strings),
    combinerBreaker: inv.combinerBreaker,
    acCable: inv.acCable,
    acBreaker: inv.acBreaker,
  };
  const fill = (t: string) => t.replace(/\{(\w+)\}/g, (all, k: string) => values[k] ?? all);
  return s.items.map((i) => ({
    key: i.key,
    component: i.component,
    brand: fill(i.brand),
    spec: fill(i.spec),
    qty: i.basis === "per_kwp" ? Math.round(targetKwp * i.qty) : i.basis === "per_panel" ? round2(panels * i.qty) : i.qty,
    unit: i.unit,
    origin: i.origin,
    warranty: i.warranty,
  }));
}

export function solarDesignBasis(s: SolarSettings, targetKwp: number, panels: number): string[] {
  const rates = s.items
    .filter((i) => i.basis !== "fixed" && i.key !== "panels" && i.key !== "earth4")
    .map((i) => `${i.component} ${i.qty} ${i.unit} per ${i.basis === "per_kwp" ? "kWp" : "module"}`);
  return [`Design target ${targetKwp} kWp; actual ${solarActualKwp(panels, s.panelWp)} kWp`, "Maximum 8 modules per string", "Maximum DC/AC ratio 1.25", ...rates, "Grid-tied with net-metering"];
}

// the short list on the price page, from the same quantities
export function solarPriceLines(d: SolarOfferData): { item: string; description: string; qty: string }[] {
  return [
    ...d.boq.map((r) => ({ item: r.component, description: `${r.brand.replace(/ or equivalent$/i, "")} · ${r.spec}`, qty: `${r.qty ?? 0} ${r.unit}` })),
    { item: "Installation & mobilisation", description: "System installation and delivery", qty: "1 set" },
  ];
}

export const solarRef = (seq: number | null | undefined, revision = 0) => (seq ? `PV-${seq}${revision ? ` R${revision}` : ""}` : "PV-—");
export const solarValidUntil = (date: string, days: number) => {
  const d = new Date(`${date}T12:00:00`);
  d.setDate(d.getDate() + days);
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
};
