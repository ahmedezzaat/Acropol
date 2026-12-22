// The words of the printed offer in English and Arabic. Component names, brands, models and specifications are
// never translated. Numbers keep Western digits in both.
export type SolarLang = "en" | "ar";

// the maintenance line, as printed on every offer
export const MAINTENANCE_PHONES = ["+2 0100 798 3300", "+2 0100 797 2000"];

const arYears = (n: number) => (n === 1 ? "سنة واحدة" : n === 2 ? "سنتان" : n >= 3 && n <= 10 ? `${n} سنوات` : `${n} سنة`);

const en = {
  preliminary: "Preliminary Offer", offer: "Offer",
  system: "On-Grid Solar PV System", ground: "Ground mounted", roof: "Rooftop",
  coverSub: (mounting: string) => `${mounting} installation · Grid-tied with net-metering`,
  preparedFor: "Prepared for", project: "Project", projectName: "On-Grid Solar PV", validUntil: "Valid until",
  agent: "Your sales contact", phone: "Phone", email: "Email", address: "20-B Obour Buildings, Salah Salem St., Heliopolis, Cairo",
  why: "Why Acropol",
  about: "Acropol has been building renewable energy systems since 2006: solar PV, solar pumping and solar water heating, with sales and service in more than 9 countries. We choose components for quality, durability and reliability, and stand behind them with trained engineers and after-sales service.",
  founded: "Founded in Cairo", countriesKpi: "Countries of sales & service", heaters: "Solar water heaters installed", collectors: "m² of solar collectors",
  projects: "Some of our solar PV projects", aswan: "Aswan Governorate", olive: "Olive farm",
  also: "Also: 46.97 kWp building-integrated system for Union National Bank Egypt, and solar pumping stations up to 80 kWp in Toshka, Al Wahat, Minia and Sinai. Maintenance line:",
  clients: "Clients who trust us", hotels: "Hotels & resorts", business: "Business, health & government", where: "Where we work",
  countries: { eg: "Egypt", sudan: "Sudan", libya: "Libya", morocco: "Morocco", saudi: "Saudi Arabia", oman: "Oman", lebanon: "Lebanon", gaza: "Palestine (Gaza)", ireland: "Ireland" },
  glance: "Your system at a glance",
  intro: "Thank you for considering Acropol. This offer sets out the system we propose for you, what it includes, and its price. We would be glad to answer any question.",
  installed: "kWp installed (DC)", modulesKpi: "PV modules", inverterKpi: "kW inverter (AC)", ratio: "DC / AC ratio",
  how: "How it works", grid: "Grid", metering: "Net-metering", strings: "strings", protection: "AC protection",
  description: "Project description", item: "Item", detail: "Detail",
  type: "Project type", onGrid: "On-Grid", mountingLabel: "Mounting", size: "Project size (DC)", target: "target", stringsBoxes: "Strings / combiners", battery: "Battery storage", notIncluded: "Not included",
  boq: "Bill of quantities", component: "Component", brand: "Brand", spec: "Specification", qty: "Qty", origin: "Origin", warranty: "Warranty",
  scopeTitle: "Scope of work & warranty", work: "Work", desc: "Description", included: "Included", yes: "✓ Yes", no: "✕ No", basis: "Design basis",
  months: "months", years: "years",
  warSystem: "Acropol warranty on the system overall", warPanels: (n: number) => `PV module performance (${n} years manufacturing)`, warStructure: "Mounting structure", warInverter: "Inverter manufacturing",
  investment: "Your investment", install: "Installation & mobilisation", installDesc: "System installation and delivery", set: "1 set",
  total: "Total price", withVat: (pct: number) => `Including ${pct}% VAT`, withoutVat: "Excluding VAT", egp: "EGP",
  payment: "Payment terms", down: "Down payment", onSupply: "Upon supply of materials",
  validity: (days: number, from: string, until: string) => `This offer is valid for ${days} days from ${from} (until ${until}).`,
  savings: "Your savings & payback",
  basedOn: (basis: "bill" | "kwh", annual: string, price: number) => `Based on ${basis === "bill" ? `your electricity bill of ${annual} EGP a year` : `your consumption of ${annual} kWh a year`}, at a tariff of ${price} EGP/kWh today.`,
  payback: "years to get your money back", firstYear: "EGP saved in the first year", over25: "EGP saved over 25 years", million: "M",
  chart: "Total savings, year by year", systemPrice: "System price", year: "Year", production: "Production (kWh)", tariff: "Tariff (EGP/kWh)", saving: "Saving (EGP)", saved: "Total saved (EGP)",
  estimates: (yieldPerKwp: string, first: number, after: number, vat: boolean) => `Estimates, not a guarantee. Assumes ${yieldPerKwp} kWh a year per kWp, ${first}% module degradation in year 1 and ${after}% a year after, the expected yearly tariff increases, and that all production is credited at your tariff. Price ${vat ? "including" : "excluding"} VAT.`,
  an: {
    title: "Savings, payback & investment", inputs: "Inputs", results: "Key results", kv: "Cumulative savings and net financial position, year by year", chart: "Net financial position after the station price (EGP)",
    monthlyKwh: "Expected monthly energy saving (kWh)", tariff: "First-year electricity tariff (EGP / kWh)", escalation: "Annual increase of the tariff", price: "Station price (EGP)", startYear: "Study start year", degradation: "Annual panel degradation",
    monthlySaving: "Monthly savings (EGP)", firstYear: "First-year savings (EGP)", paybackYears: "Payback (years)", paybackPeriod: "Payback period", total: (n: number) => `Total savings over ${n} years (EGP)`, net: "Net gain after the station price (EGP)", irr: "Internal rate of return (IRR)",
    fy: "Fiscal year", order: (n: number) => `Year ${n}`, expTariff: "Expected tariff (EGP / kWh)", yearSaving: "Savings in the year (EGP)", cum: "Cumulative savings (EGP)", netPos: "Net position after the station price (EGP)",
    years: (n: number) => `${n} ${n === 1 ? "year" : "years"}`, months: (n: number) => `${n} ${n === 1 ? "month" : "months"}`, and: " and ", lessThanMonth: "Less than a month", moreThan: (n: number) => `More than ${n} years`,
    note: (vat: boolean) => `Estimates, not a guarantee. Savings are the energy the station saves at the expected tariff, which rises every year as shown. Price ${vat ? "including" : "excluding"} VAT.`,
  },
  conditions: "Conditions & acceptance",
  preliminaryNote: "This offer is preliminary and budgetary. It is based on data provided by the client, with general installation and supply conditions.",
  needed: "Needed for a binding offer", help: "Need help choosing?", helpText: "Your sales contact can help you choose the solution that suits you best, and answer any question about this offer.",
  acceptance: "Acceptance", forClient: "For the client", forUs: "For Acropol", name: "Name", signature: "Signature", date: "Date",
  thanks: "Thank you", forward: "We look forward to building your solar system with you.", motto: "Let the sun pay part of your bill.",
  sales: "Sales & complaints", maintenance: "Maintenance", website: "Website", company: "Acropol Renewable Energy Solutions S.A.E", egypt: "Egypt",
};

const ar: typeof en = {
  preliminary: "عرض سعر مبدئي", offer: "عرض سعر",
  system: "نظام طاقة شمسية متصل بالشبكة (On-Grid)", ground: "أرضي", roof: "فوق السطح",
  coverSub: (mounting) => `تركيب ${mounting} · متصل بالشبكة بنظام صافي القياس`,
  preparedFor: "مقدم إلى", project: "المشروع", projectName: "محطة شمسية On-Grid", validUntil: "ساري حتى",
  agent: "مسؤول المبيعات", phone: "التليفون", email: "البريد الإلكتروني", address: "20-ب عمارات العبور، شارع صلاح سالم، مصر الجديدة، القاهرة",
  why: "لماذا أكروبول",
  about: "تعمل أكروبول في أنظمة الطاقة المتجددة منذ 2006: الخلايا الشمسية، ومحطات الضخ الشمسي، والسخانات الشمسية، بمبيعات وخدمة في أكثر من 9 دول. نختار المكونات على أساس الجودة والمتانة والاعتمادية، وندعمها بمهندسين مدربين وخدمة ما بعد البيع.",
  founded: "التأسيس بالقاهرة", countriesKpi: "دول للمبيعات والخدمة", heaters: "سخان شمسي تم تركيبه", collectors: "م² من المجمعات الشمسية",
  projects: "من مشروعاتنا في الخلايا الشمسية", aswan: "محافظة أسوان", olive: "مزرعة زيتون",
  also: "وكذلك: نظام مدمج بالمبنى بقدرة 46.97 kWp لبنك الاتحاد الوطني – مصر، ومحطات ضخ شمسي حتى 80 kWp في توشكى والواحات والمنيا وسيناء. خط الصيانة:",
  clients: "عملاء يثقون بنا", hotels: "الفنادق والمنتجعات", business: "الشركات والصحة والجهات الحكومية", where: "أين نعمل",
  countries: { eg: "مصر", sudan: "السودان", libya: "ليبيا", morocco: "المغرب", saudi: "السعودية", oman: "عُمان", lebanon: "لبنان", gaza: "فلسطين (غزة)", ireland: "أيرلندا" },
  glance: "نظرة سريعة على نظامك",
  intro: "نشكركم على اختياركم أكروبول. يوضح هذا العرض النظام الذي نقترحه لكم، وما يشمله، وسعره. ويسعدنا الرد على أي استفسار.",
  installed: "kWp قدرة مركبة (DC)", modulesKpi: "ألواح شمسية", inverterKpi: "kW قدرة الإنفرتر (AC)", ratio: "نسبة DC / AC",
  how: "كيف يعمل النظام", grid: "الشبكة", metering: "صافي القياس", strings: "strings", protection: "AC protection",
  description: "وصف المشروع", item: "البند", detail: "التفاصيل",
  type: "نوع المشروع", onGrid: "متصل بالشبكة (On-Grid)", mountingLabel: "التركيب", size: "قدرة المشروع (DC)", target: "المستهدف", stringsBoxes: "Strings / combiners", battery: "تخزين بالبطاريات", notIncluded: "لا يشمل",
  boq: "جدول الكميات", component: "المكون", brand: "العلامة التجارية", spec: "المواصفات", qty: "الكمية", origin: "المنشأ", warranty: "الضمان",
  scopeTitle: "نطاق الأعمال والضمان", work: "العمل", desc: "الوصف", included: "يشمل", yes: "✓ نعم", no: "✕ لا", basis: "أسس التصميم",
  months: "شهر", years: "سنة",
  warSystem: "ضمان أكروبول على النظام بالكامل", warPanels: (n) => `أداء الألواح (ضمان الصناعة ${arYears(n)})`, warStructure: "هيكل التثبيت", warInverter: "ضمان صناعة الإنفرتر",
  investment: "قيمة الاستثمار", install: "التركيب والنقل", installDesc: "توريد وتركيب النظام", set: "1 طقم",
  total: "السعر الإجمالي", withVat: (pct) => `شامل ضريبة القيمة المضافة ${pct}%`, withoutVat: "غير شامل ضريبة القيمة المضافة", egp: "جنيه",
  payment: "شروط الدفع", down: "دفعة مقدمة", onSupply: "عند توريد المهمات",
  validity: (days, from, until) => `هذا العرض ساري لمدة ${days} يوم من ${from} (حتى ${until}).`,
  savings: "التوفير واسترداد التكلفة",
  basedOn: (basis, annual, price) => `بناءً على ${basis === "bill" ? `فاتورة كهرباء قدرها ${annual} جنيه سنوياً` : `استهلاك قدره ${annual} kWh سنوياً`}، بسعر ${price} جنيه للكيلووات ساعة حالياً.`,
  payback: "سنة لاسترداد ما دفعته", firstYear: "جنيه توفير في السنة الأولى", over25: "جنيه توفير خلال 25 سنة", million: "مليون",
  chart: "إجمالي التوفير سنة بعد سنة", systemPrice: "سعر النظام", year: "السنة", production: "الإنتاج (kWh)", tariff: "التعريفة (جنيه/kWh)", saving: "التوفير (جنيه)", saved: "إجمالي التوفير (جنيه)",
  estimates: (yieldPerKwp, first, after, vat) => `تقديرات وليست ضماناً. بافتراض ${yieldPerKwp} kWh سنوياً لكل kWp، وتراجع أداء الألواح ${first}% في السنة الأولى و${after}% سنوياً بعدها، والزيادات السنوية المتوقعة في التعريفة، واحتساب كل الإنتاج بسعر تعريفتكم. السعر ${vat ? "شامل" : "غير شامل"} ضريبة القيمة المضافة.`,
  an: {
    title: "التوفير وفترة الاسترداد والاستثمار", inputs: "المدخلات", results: "النتائج الرئيسية", kv: "التوفير التراكمي وصافي الموقف المالي سنة بسنة", chart: "صافي الموقف المالي بعد خصم ثمن المحطة (جنيه)",
    monthlyKwh: "مقدار التوفير الشهري المتوقع (kWh)", tariff: "تعريفة الكهرباء للسنة الأولى (جنيه / kWh)", escalation: "نسبة الزيادة السنوية في التعريفة", price: "ثمن المحطة (جنيه)", startYear: "سنة بداية الدراسة", degradation: "نسبة تدهور الألواح سنويًا",
    monthlySaving: "مقدار التوفير الشهري بالجنيه", firstYear: "إجمالي التوفير في السنة الأولى (جنيه)", paybackYears: "سنين استرداد رأس المال", paybackPeriod: "فترة الاسترداد (سنوات وشهور)", total: (n) => `إجمالي التوفير خلال ${n} سنة (جنيه)`, net: "صافي الربح بعد استرداد ثمن المحطة (جنيه)", irr: "معدل العائد الداخلي (IRR)",
    fy: "السنة المالية", order: (n) => ["", "الأولى", "الثانية", "الثالثة", "الرابعة", "الخامسة", "السادسة", "السابعة", "الثامنة", "التاسعة", "العاشرة", "الحادية عشرة", "الثانية عشرة", "الثالثة عشرة", "الرابعة عشرة", "الخامسة عشرة", "السادسة عشرة", "السابعة عشرة", "الثامنة عشرة", "التاسعة عشرة", "العشرون"][n] ?? String(n), expTariff: "تعريفة الكهرباء المتوقعة (ج / kWh)", yearSaving: "إجمالي التوفير خلال السنة (جنيه)", cum: "إجمالي التوفير التراكمي (جنيه)", netPos: "صافي الموقف بعد خصم ثمن المحطة (جنيه)",
    years: (n) => arYears(n), months: (n) => (n === 1 ? "شهر" : n === 2 ? "شهران" : n >= 3 && n <= 10 ? `${n} أشهر` : `${n} شهرًا`), and: " و ", lessThanMonth: "أقل من شهر", moreThan: (n) => `أكثر من ${n} سنة`,
    note: (vat) => `تقديرات وليست ضماناً. التوفير هو الطاقة التي توفرها المحطة بالتعريفة المتوقعة، وهي ترتفع كل سنة كما هو موضح. السعر ${vat ? "شامل" : "غير شامل"} ضريبة القيمة المضافة.`,
  },
  conditions: "الشروط والقبول",
  preliminaryNote: "هذا العرض مبدئي وتقديري، ومبني على البيانات المقدمة من العميل مع الشروط العامة للتوريد والتركيب.",
  needed: "المطلوب للعرض النهائي", help: "محتاج مساعدة في الاختيار؟", helpText: "مسؤول المبيعات يساعدكم في اختيار الحل الأنسب، ويرد على أي استفسار عن هذا العرض.",
  acceptance: "الموافقة", forClient: "عن العميل", forUs: "عن أكروبول", name: "الاسم", signature: "التوقيع", date: "التاريخ",
  thanks: "شكراً لكم", forward: "نتطلع إلى تنفيذ نظامكم الشمسي معكم.", motto: "خلّي الشمس تدفع جزءاً من فاتورتك.",
  sales: "المبيعات والشكاوى", maintenance: "الصيانة", website: "الموقع الإلكتروني", company: "Acropol Renewable Energy Solutions S.A.E", egypt: "مصر",
};

export const solarText = (lang: SolarLang) => (lang === "ar" ? ar : en);

// ---- the usual lines of the offer settings, in both languages: a line that was changed or added stays as typed
const USUAL: [string, string][] = [
  ["Mechanical works", "الأعمال الميكانيكية"],
  ["All mechanical works required to install the supplied products.", "جميع الأعمال الميكانيكية اللازمة لتركيب المهمات الموردة."],
  ["Electrical works", "الأعمال الكهربائية"],
  ["All electrical works required to install the supplied products.", "جميع الأعمال الكهربائية اللازمة لتركيب المهمات الموردة."],
  ["Preliminary design", "التصميم المبدئي"],
  ["Indicative design based on the data given by the client.", "تصميم استرشادي بناءً على البيانات المقدمة من العميل."],
  ["Shop drawings", "الرسومات التنفيذية"],
  ["Final design including all details.", "التصميم النهائي شاملاً كل التفاصيل."],
  ["PVsyst report", "تقرير PVsyst"],
  ["Detailed PVsyst simulation.", "محاكاة تفصيلية ببرنامج PVsyst."],
  ["Civil works", "الأعمال المدنية"],
  ["Civil works required to install the supplied products.", "الأعمال المدنية اللازمة لتركيب المهمات الموردة."],
  ["Site cleaning or conditioning for installation.", "تنظيف الموقع أو تجهيزه للتركيب."],
  ["Site security personnel.", "أفراد أمن الموقع."],
  ["Storage or warehousing of material on site.", "تخزين المهمات بالموقع."],
  ["VAT.", "ضريبة القيمة المضافة."],
  ["Heavy machinery on site.", "المعدات الثقيلة بالموقع."],
  ["Site survey and technical approval.", "معاينة الموقع والاعتماد الفني."],
  ["Final detailed technical design, after all confirmed changes.", "التصميم الفني التفصيلي النهائي بعد كل التعديلات المتفق عليها."],
  ["A list of all client requirements for the project.", "قائمة بجميع متطلبات العميل للمشروع."],
  ["Agreement of all parties on all changes.", "موافقة جميع الأطراف على كل التعديلات."],
];
export function solarUsualLine(line: string, lang: SolarLang) {
  const pair = USUAL.find(([e, a]) => e === line.trim() || a === line.trim());
  return pair ? pair[lang === "ar" ? 1 : 0] : line;
}
export const solarIsVatLine = (line: string) => /^(vat\b|ضريبة القيمة المضافة)/i.test(line.trim());

// the design basis is saved in English with the offer
export function solarBasisLine(line: string, lang: SolarLang) {
  if (lang === "en") return line;
  return line
    .replace(/^Design target ([\d.]+) kWp; actual ([\d.]+) kWp$/, "القدرة المستهدفة $1 kWp، والفعلية $2 kWp")
    .replace(/^Maximum (\d+) modules per string$/, "بحد أقصى $1 ألواح في الـ string")
    .replace(/^Maximum DC\/AC ratio ([\d.]+)$/, "أقصى نسبة DC/AC هي $1")
    .replace(/^Grid-tied with net-metering$/, "متصل بالشبكة بنظام صافي القياس")
    .replace(/ per module$/, " لكل لوح")
    .replace(/ per kWp$/, " لكل kWp");
}

// units, countries of origin and warranty periods (not names of products)
export function solarValue(value: string, lang: SolarLang) {
  if (lang === "en" || !value) return value;
  const known: Record<string, string> = { pcs: "قطعة", pc: "قطعة", unit: "وحدة", m: "متر", set: "طقم", China: "الصين", Germany: "ألمانيا", Egypt: "مصر", Various: "متنوع" };
  return (
    known[value] ??
    value
      .replace(/(\d+)\s*y(?:ears?)? perf\./i, (_, n) => `${arYears(Number(n))} أداء`)
      .replace(/(\d+)\s*y(?:ears?)? product/i, (_, n) => `${arYears(Number(n))} منتج`)
      .replace(/\b(\d+)\s*years?\b/gi, (_, n) => arYears(Number(n)))
  );
}
