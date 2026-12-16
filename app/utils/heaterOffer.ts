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
    ["Solar collector", "Flat-plate collector with copper pipes and tempered solar glass"],
    ["Connection kit", "Safety and non-return valves, fittings, insulated stainless pipes, heat transfer fluid"],
    ["Support base", "Galvanized steel, no welded parts"],
  ],
  technical: "Technical proposal",
  tankTitle: "Storage tank",
  tank: [
    "Internal tank of UST 37.2 quality steel sheet, 3 mm thick. The inner surface is glass-enamelled, baked at 860°C, which gives high protection even with poor water quality (hard, with lime scale).",
    "Surrounding heat exchanger (jacket) of cold-rolled UST 37.2 steel sheet, 1.5 mm thick. It allows maximum and swift transfer of thermal energy, covers the inner boiler and helps the thermal fluid circulate, increasing the boiler's life and durability at low temperatures.",
    "Tank enamelled twice according to DIN 4753 Teil 3.",
    "Outer casing of electrostatically painted, highly durable steel sheet, 0.6 mm thick.",
    "Insulated with CFC-free expanded polyurethane, in accordance with EU directives: 60 mm thick, 47 kg/m³ density, which keeps heat loss to a minimum and holds the water hot through the night. Thermal conductivity λ = 0.021 W/m·K at 10°C.",
    "Double energy: a non-corrosive electric element (a supplement for days without sun) with an automatic thermostat. Electrical components are made to EU regulations and guaranteed for 1 year.",
    "Copper expansion tank.",
    "Safety pressure valves.",
  ],
  anode: "Protection against electrolysis by a magnesium rod, 300 mm long and Ø22 mm, replaced periodically. It protects against corrosion and mineral deposits and extends the life of the boiler and the whole system.",
  collectorTitle: "Flat-plate solar collector",
  collector: [
    "Frame of anodized aluminium profile, 16–18 micron, sea-water resistant.",
    "Cover of low-iron tempered solar glass, 4 mm thick, with stable expansion coefficient and high light transmittance (> 92%); water-proof casing.",
    "Copper absorber pipes, 10–15 mm.",
    "Copper manifold tubes.",
    "Absorber fins 100 mm × 0.3–0.5 mm with alanod® mirotherm® or mirosol® selective coating (SOL plus collectors) or high-absorbing black coating (Energy plus collectors), welded to the tubes by laser or ultrasonic.",
    "Black silicone and EPDM tape for top and back sealing.",
    "Glass wool insulation, 4 cm back and 1.5 cm sides, with a 0.6 mm aluminium back plate (optional: direct-injected polyurethane).",
  ],
  rest: "Connections, base & tests",
  blocks: [
    { title: "Connection kit", points: ["Safety and non-return valves", "Fittings", "Stainless steel pipes with Armaflex® insulation", "Heat transfer fluid: water / glycol mixture, non-toxic glycol solution at 10% concentration"] },
    { title: "Support base", points: ["Ergonomic design that makes installation simple and quick, made entirely of galvanized steel without any welded parts."] },
    { title: "Pressure & safety", points: ["The tank is tested at 20 bar and the collectors at 10 bar.", "A copper expansion tank takes up the water as it heats and expands, a relief valve opens automatically when pressure rises, and a safety valve sits on the hot water outlet."] },
    { title: "Tests & certificates", points: ["Standards EN 12976-2 and ISO 9459-4", "CE mark", "TÜV"] },
  ] as Spec[],
  financial: "Financial proposal", desc: "Description", qty: "Qty", unitPrice: "Unit price", amount: "Amount",
  heaterName: (litres: number) => `Solar water heater ${litres} L`,
  heaterDesc: (collectors: number, area: number) =>
    `${collectors} × flat-plate collector (${area} m²), double-jacket glass-enamelled storage tank, installation materials and accessories: flat roof mounting and fixing kit, solar fluid, connection kit, safety, pressure relief and non-return valves, gauges, air vents.`,
  greek: "All offered items are made in Greece by Dimas.",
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
    ["المجمع الشمسي", "مجمع مسطح بمواسير من النحاس الأحمر وغطاء زجاجي معالج حرارياً"],
    ["الوصلات", "صمامات أمان وعدم رجوع، وصلات، مواسير معزولة، وسائل نقل الحرارة"],
    ["الشاسيه", "حديد مجلفن بدون أجزاء ملحومة"],
  ],
  technical: "المواصفات الفنية",
  tankTitle: "الخزان الحراري",
  tank: [
    "إسطواني ذو جدار مزدوج، الداخلي من الإينامل الزجاجي بسمك 3 مم.",
    "مبادل حراري محيط بالخزان الداخلي (Outer Jacket) بسمك 1.5 مم.",
    "القاع (جوانب الخزان الداخلي) مقعر الشكل، يُصنع بالسحب العميق ليتحمل الضغوط العالية ولضمان سريان الماء بسهولة.",
    "الجدار الخارجي من الاستانلس ستيل أو الصاج المطلي إلكتروستاتيكياً بسمك 0.6 مم.",
    "معزول من جميع الجوانب بالبولي يوريثان المحقون آلياً بسمك 60 مم وبكثافة 47 كجم/م³.",
    "مسخن كهربي احتياطي بقدرة 1500 – 4000 وات في الثلث العلوي للخزان، يعمل أوتوماتيكياً بواسطة ترموستات لضمان استمرار المياه الساخنة في الظروف الجوية الصعبة مع ترشيد استهلاك الكهرباء.",
    "خزان تمدد من النحاس (Expansion Tank) يحتوي الماء عند ارتفاع الحرارة والتمدد.",
    "صمام أمان (Relief Valve) يعمل أوتوماتيكياً عند ارتفاع الضغط، وصمام أمان على فتحة خروج الماء الساخن.",
  ],
  anode: "الخزان مزود بعمود ماغنسيوم للحماية الكاثودية.",
  collectorTitle: "المجمع الشمسي المسطح (Flat Plate Collector)",
  collector: [
    "إطار من الألومنيوم المأنود (Anodized Aluminum) مجهز لسهولة التركيب على الشاسيهات.",
    "غطاء زجاجي بسمك 4 مم عالي النفاذية للإشعاع الحراري، معالج حرارياً (Tempered) لمقاومة الصدمات ودرجات الحرارة.",
    "مواسير رفع (Risers) متوازية من النحاس الأحمر 10–15 مم، مقاومة للتآكل وعالية التوصيل الحراري، بعدد 10 مواسير في المتر العرضي.",
    "مواسير تجميع (Header) من النحاس الأحمر تصل مواسير الرفع ببعضها.",
    "ريش نحاس بعرض 10 سم، وسطح امتصاص مطلي بالكروم (Selective Chrome Coating) بمعامل امتصاص 93 – 97% ومعامل إشعاع 3 – 7%.",
    "إحكام بشريط E.P.D.M بين الزجاج والإطار يتحمل حتى 250 درجة مئوية ويمنع تسرب الأتربة والمياه.",
    "عزل من الصوف الزجاجي (Glass Wool) بسمك 4 سم من الخلف و1.5 سم من الجوانب، وسطح خلفي من الألومنيوم بسمك 0.6 مم.",
  ],
  rest: "الوصلات والشاسيه والاختبارات",
  blocks: [
    { title: "الوصلات", points: ["صمامات أمان وصمامات عدم رجوع", "وصلات التركيب", "مواسير استانلس معزولة بعازل Armaflex®", "سائل نقل الحرارة: خليط ماء وجليكول غير سام بتركيز 10%"] },
    { title: "الشاسيه", points: ["شاسيهات خاصة لحمل المجمع الشمسي من الحديد المجلفن حرف U بسمك 2.5 مم، بتصميم يجعل التركيب سهلاً وسريعاً."] },
    { title: "ضغط الاختبار والأمان", points: ["يتم اختبار الخزان عند ضغط 20 بار والمجمعات عند ضغط 10 بار.", "خزان التمدد وصمامات الأمان تحمي السخان من زيادة الضغط."] },
    { title: "المعايير والشهادات", points: ["EN 12976-2 و ISO 9459-4", "علامة CE", "TÜV"] },
  ],
  financial: "العرض المالي", desc: "الوصف", qty: "العدد", unitPrice: "سعر الوحدة", amount: "الإجمالي",
  heaterName: (litres) => `سخان شمسي ${litres} لتر`,
  heaterDesc: (collectors, area) =>
    `${collectors === 1 ? "مجمع شمسي مسطح" : `${collectors} مجمعات شمسية مسطحة`} (${area} م²)، خزان حراري مزدوج مبطن بالإينامل، ومهمات وإكسسوارات التركيب: شاسيه وأدوات التثبيت، سائل شمسي، وصلات، صمامات أمان وتنفيس وعدم رجوع، عدادات، ومخارج هواء.`,
  greek: "جميع المكونات المقدمة صناعة يونانية من Dimas.",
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
