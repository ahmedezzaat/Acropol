// Solar water heater offers: what the administrator sets, what a saved offer keeps, and the words of the printed pages
// (from the company's own heater quotations).

export interface HeaterModel {
  liters: number;
  price: number;
  collectors: number; // flat-plate collectors that come with this size
  area: number; // m² each
}
export interface HeaterWarranty {
  collectorYears: number;
  tankYears: number;
  partsYears: number;
  maintenanceMonths: number;
}
export interface HeaterSettings {
  models: HeaterModel[];
  vatIncluded: boolean;
  validityDays: number;
  downPaymentPct: number;
  warranty: HeaterWarranty;
}
export interface HeaterItem extends HeaterModel {
  qty: number;
  listPrice?: number; // the price list's, when "price" was typed over it
}
export interface HeaterPayment {
  pct: number;
  label: string;
}
// a saved offer keeps all of this, so it prints the same after the price list changes
export interface HeaterOfferData {
  kind: "water_heater";
  lang: SolarLang;
  clientName: string;
  date: string; // YYYY-MM-DD
  validityDays: number;
  items: HeaterItem[];
  discount?: number; // EGP off the sum of the lines; "total" is what is left
  total: number;
  vatIncluded: boolean;
  payments: HeaterPayment[];
  delivery: string;
  excludes: string[];
  warranty: HeaterWarranty;
  agent?: { name: string; phone: string; email: string };
}

export const isHeaterOffer = (data: unknown): data is HeaterOfferData => (data as { kind?: string } | null)?.kind === "water_heater";

// the usual lines of a new offer; anything typed over them stays as typed
const usualLines: { en: string; ar: string }[] = [
  { en: "Down payment", ar: "دفعة مقدمة" },
  { en: "Upon supply of materials", ar: "عند توريد المعدات" },
  { en: "Within one month", ar: "خلال شهر" },
  { en: "Pipe works.", ar: "أعمال المواسير." },
  { en: "Electrical works.", ar: "الأعمال الكهربائية." },
  { en: "Civil works.", ar: "الأعمال المدنية." },
  { en: "VAT.", ar: "ضريبة القيمة المضافة." },
];
export function heaterUsual(line: string, lang: SolarLang) {
  const t = line.trim();
  return usualLines.find((l) => l.en === t || l.ar === t)?.[lang] ?? line;
}
export const heaterDefaults = (lang: SolarLang, downPct: number, vatIncluded: boolean) => ({
  payments: [
    { pct: downPct, label: heaterUsual("Down payment", lang) },
    ...(downPct < 100 ? [{ pct: 100 - downPct, label: heaterUsual("Upon supply of materials", lang) }] : []),
  ] as HeaterPayment[],
  delivery: heaterUsual("Within one month", lang),
  excludes: ["Pipe works.", "Electrical works.", "Civil works.", ...(vatIncluded ? [] : ["VAT."])].map((l) => heaterUsual(l, lang)),
});

type Spec = { title: string; points: string[] };
// the maker of the heaters, and the certificates it declares (dimas-solar.gr)
// their logos are in public/offer/heater/certs
const certs = [["iso9001", "ISO 9001"], ["keymark", "Solar Keymark"], ["srcc", "SRCC"], ["saso", "SASO"], ["dcl", "DCL"]] as const;

const en = {
  system: "Solar Water Heating System",
  sub: "Thermosiphon · closed loop (indirect heating) with heat exchanger",
  projectName: "Solar water heater",
  litres: "L",
  coverTag: "Hot water from the sun, all year round",
  madeIn: "Solar water heaters made in Greece",
  photos: "Solar water heaters and collectors",
  glance: "Your system at a glance",
  intro: "Thank you for considering Acropol. This offer sets out the solar water heating system we propose for you, its specifications and its price. We would be glad to answer any question.",
  capacity: "litres of storage", units: "heaters", collectorArea: "m² of collectors", tankWarranty: "years warranty on the collector",
  how: "How it works",
  flow: [["Sun", "Solar radiation"], ["Collector", "Flat plate"], ["Heat exchanger", "Water / glycol"], ["Insulated tank", "Galvanized steel"], ["Hot water", "Electric backup"]],
  loop: "The closed loop keeps its efficiency over the life of the tank: no scale builds up inside the collector pipes, and neither the pipes nor the tank body corrode from the inside.",
  contents: "What the system consists of", item: "Item", detail: "Description",
  parts: [
    ["Storage tank", "Double-jacket, glass-enamelled steel tank with polyurethane insulation and electric backup heater"],
    ["Solar collector", "Flat-plate collector with a selective aluminium absorber and tempered solar glass"],
    ["Connection kit", "Safety and non-return valves, fittings, insulated stainless pipes, heat transfer fluid"],
    ["Support base", "Galvanized steel"],
  ],
  technical: "Technical proposal",
  tankTitle: "Storage tank",
  tank: [
    "Closed-loop tank: the drinking water body and the heating circuit are made of DC steel.",
    "Glass enamel inside, with magnesium rods against corrosion.",
    "Suitable for drinking water, thanks to the antimicrobial enamel lining.",
    "Performs well even with hard water and heavy scale.",
    "Outer jacket of pre-painted steel or inox 304, resistant to weather and UV radiation.",
    "Eco-friendly polyurethane foam insulation, 50 mm, 48 kg/m³ (λ = 0.023 W/m·K).",
    "Backup electric heating element, 3.7 kW.",
    "Safety valve; maximum operating pressure 10 bar, maximum temperature 95°C.",
  ],
  collectorTitle: "Flat-plate solar collector",
  collector: [
    "Anodized aluminium frame, highly resistant to corrosion.",
    "Tempered solar safety glass, 3.2 mm, 92% light transmittance.",
    "Riser pipes 8 mm, header pipes 18, 22 or 28 mm.",
    "Blue selective aluminium absorber sheet (PVD), laser-welded: absorption 95%, emission 5%.",
    "Mineral wool insulation, 30 mm.",
    "Back plate of aluminium or pre-painted steel.",
    "Installation angle 15 – 75°; heat transfer fluid: polypropylene glycol and water.",
  ],
  rest: "Connections & base",
  blocks: [
    { title: "Connection kit", points: ["Safety and non-return valves", "Fittings", "Insulated stainless steel pipes", "Heat transfer fluid"] },
    { title: "Support base", points: ["Galvanized steel."] },
  ] as Spec[],
  financial: "Financial proposal", desc: "Description", qty: "Qty", unitPrice: "Unit price", amount: "Amount",
  heaterName: (litres: number) => `Solar water heater ${litres} L`,
  heaterDesc: (collectors: number, area: number) =>
    `${collectors} × flat-plate collector (${area} m²), double-jacket glass-enamelled storage tank, installation materials and accessories: flat roof mounting and fixing kit, solar fluid, connection kit, safety, pressure relief and non-return valves, gauges, air vents.`,
  greek: "All offered items are made in Greece by Dimas.",
  numbers: "Dimas in numbers",
  illustration: "Illustrative picture: the number of collectors is as listed above.",
  facts: [["1979", "manufacturing since"], ["92,000", "m² of plants"], ["500,000+", "m² of absorber a year"], ["#1", "in Europe, 5th worldwide"]],
  warrantyLine: (collector: number, tank: number) => `Warranty: ${collector} years on the solar collector and ${tank} years on the storage tank.`,
  certified: "Dimas, Greece · certified quality",
  certs: certs.map(([logo, name], i) => ({ logo, name, note: ["Quality management", "European solar mark", "United States", "Saudi Arabia", "Dubai"][i]! })),
  total: "Total price", subtotal: "Price before discount", discount: "Discount", afterDiscount: "Total price after discount", withVat: "Including VAT", withoutVat: "Excluding VAT", egp: "EGP",
  payment: "Payment terms", delivery: "Delivery",
  validity: (days: number, from: string, until: string) => `This offer is valid for ${days} days from ${from} (until ${until}).`,
  terms: "Warranty, conditions & acceptance",
  warranty: "Warranty", years: "years", year: "year", months: "months",
  warCollector: "Solar collector", warTank: "Storage tank", warParts: "Other components", warMaintenance: "Free maintenance, spare parts not included",
  notIncluded: "Not included",
};

const ar: typeof en = {
  system: "نظام تسخين المياه بالطاقة الشمسية",
  sub: "دائرة مغلقة تعمل بالسريان الطبيعي (Thermosiphon) مع مبادل حراري",
  projectName: "سخان شمسي",
  litres: "لتر",
  coverTag: "مياه ساخنة من الشمس طوال العام",
  madeIn: "سخانات شمسية يونانية الصنع",
  photos: "من السخانات والمجمعات الشمسية",
  glance: "نظرة سريعة على نظامك",
  intro: "شكراً لاختياركم أكروبول. يوضح هذا العرض نظام تسخين المياه بالطاقة الشمسية الذي نقترحه لكم ومواصفاته وسعره، ويسعدنا الرد على أي استفسار.",
  capacity: "لتر سعة تخزين", units: "عدد السخانات", collectorArea: "م² مجمعات شمسية", tankWarranty: "سنوات ضمان المجمع",
  how: "كيف يعمل",
  flow: [["الشمس", "الإشعاع الشمسي"], ["المجمع", "من النوع المسطح"], ["المبادل الحراري", "ماء / جليكول"], ["الخزان المعزول", "حديد مجلفن"], ["مياه ساخنة", "مع مسخن احتياطي"]],
  loop: "تتميز الدائرة المغلقة بثبات الكفاءة على مدى عمر الخزان لعدم وجود ترسيبات على جدران مواسير المجمع، وعدم حدوث تآكل للمواسير أو لجسم الخزان من الداخل.",
  contents: "مكونات السخان", item: "البند", detail: "الوصف",
  parts: [
    ["الخزان الحراري", "خزان مزدوج الجدار مبطن بالإينامل الزجاجي، معزول بالبولي يوريثان، مع مسخن كهربي احتياطي"],
    ["المجمع الشمسي", "مجمع مسطح بسطح امتصاص ألومنيوم انتقائي وزجاج شمسي معالج حرارياً"],
    ["الوصلات", "صمامات أمان وعدم رجوع، وصلات، مواسير معزولة، وسائل نقل الحرارة"],
    ["الشاسيه", "حديد مجلفن"],
  ],
  technical: "المواصفات الفنية",
  tankTitle: "الخزان الحراري",
  tank: [
    "خزان بدائرة مغلقة، جسم مياه الاستخدام ودائرة التسخين من الصاج DC.",
    "مبطن من الداخل بالإينامل الزجاجي، مع أعمدة ماغنسيوم للحماية من التآكل.",
    "مناسب لمياه الشرب بفضل التبطين المضاد للبكتيريا.",
    "أداء جيد حتى مع المياه العسرة والترسيبات الشديدة.",
    "غلاف خارجي من الصاج المطلي أو الاستانلس 304، يقاوم العوامل الجوية والأشعة فوق البنفسجية.",
    "عزل من البولي يوريثان الصديق للبيئة بسمك 50 مم وبكثافة 48 كجم/م³.",
    "مسخن كهربي احتياطي بقدرة 3.7 كيلووات.",
    "صمام أمان، أقصى ضغط تشغيل 10 بار وأقصى درجة حرارة 95 مئوية.",
  ],
  collectorTitle: "المجمع الشمسي المسطح (Flat Plate Collector)",
  collector: [
    "إطار من الألومنيوم المأنود (Anodized Aluminum) عالي المقاومة للتآكل.",
    "زجاج شمسي آمن معالج حرارياً (Tempered) بسمك 3.2 مم ونفاذية 92%.",
    "مواسير رفع (Risers) بقطر 8 مم، ومواسير تجميع (Header) بقطر 18 أو 22 أو 28 مم.",
    "سطح امتصاص من الألومنيوم الأزرق الانتقائي (PVD) ملحوم بالليزر، بمعامل امتصاص 95% ومعامل إشعاع 5%.",
    "عزل من الصوف المعدني (Mineral Wool) بسمك 3 سم.",
    "سطح خلفي من الألومنيوم أو الصاج المطلي.",
    "زاوية التركيب من 15 إلى 75 درجة، وسائل نقل الحرارة خليط ماء وبولي بروبيلين جليكول.",
  ],
  rest: "الوصلات والشاسيه",
  blocks: [
    { title: "الوصلات", points: ["صمامات أمان وصمامات عدم رجوع", "وصلات التركيب", "مواسير استانلس معزولة", "سائل نقل الحرارة"] },
    { title: "الشاسيه", points: ["حديد مجلفن."] },
  ],
  financial: "العرض المالي", desc: "الوصف", qty: "العدد", unitPrice: "سعر الوحدة", amount: "الإجمالي",
  heaterName: (litres) => `سخان شمسي ${litres} لتر`,
  heaterDesc: (collectors, area) =>
    `${collectors === 1 ? "مجمع شمسي مسطح" : `${collectors} مجمعات شمسية مسطحة`} (${area} م²)، خزان حراري مزدوج مبطن بالإينامل، ومهمات وإكسسوارات التركيب: شاسيه وأدوات التثبيت، سائل شمسي، وصلات، صمامات أمان وتنفيس وعدم رجوع، عدادات، ومخارج هواء.`,
  greek: "جميع المكونات المقدمة صناعة يونانية من Dimas.",
  numbers: "مصنع Dimas بالأرقام",
  illustration: "صورة توضيحية: عدد المجمعات حسب المذكور في العرض.",
  facts: [["1979", "تصنيع منذ"], ["92,000", "م² مساحة المصانع"], ["500,000+", "م² إنتاج سنوي"], ["#1", "في أوروبا والخامسة عالمياً"]],
  warrantyLine: (collector, tank) => `الضمان: ${collector} سنوات على المجمع الشمسي و${tank} سنوات على الخزان.`,
  certified: "شهادات جودة Dimas اليونانية",
  certs: certs.map(([logo, name], i) => ({ logo, name, note: ["إدارة الجودة", "العلامة الأوروبية", "أمريكا", "السعودية", "دبي"][i]! })),
  total: "السعر الإجمالي", subtotal: "السعر قبل الخصم", discount: "الخصم", afterDiscount: "السعر بعد الخصم", withVat: "شامل ضريبة القيمة المضافة", withoutVat: "غير شامل ضريبة القيمة المضافة", egp: "جنيه",
  payment: "شروط الدفع", delivery: "التوريد",
  validity: (days, from, until) => `هذا العرض ساري لمدة ${days} أيام من ${from} (حتى ${until}).`,
  terms: "الضمان والشروط والموافقة",
  warranty: "الضمان", years: "سنوات", year: "سنة", months: "شهر",
  warCollector: "المجمع الشمسي", warTank: "الخزان", warParts: "باقي المكونات", warMaintenance: "صيانة مجانية غير شاملة قطع الغيار",
  notIncluded: "غير مشمول في العرض",
};

export const heaterText = (lang: SolarLang) => (lang === "ar" ? ar : en);
