<script setup lang="ts">
// An official tender: the technical offer and the financial offer, kept apart. One file holds both (technical first),
// or each is its own file: `part` says which pages to draw. A4 pages like the rest of the offers.
const props = defineProps<{ data: SolarOfferData; refNo: string; lang?: SolarLang; part?: "both" | "technical" | "financial" }>();

const d = computed(() => props.data);
const lang = computed<SolarLang>(() => props.lang ?? d.value.lang ?? "ar");
const ar = computed(() => lang.value === "ar");
const part = computed(() => props.part ?? "both");
const kwp = computed(() => solarActualKwp(d.value.panels, d.value.panelWp));
const date = computed(() => formatDMY(d.value.date));
const tender = computed(() => d.value.tender);
const phone = "+2 0100 203 8000";
const whole = (n: number) => Math.round(n).toLocaleString("en-US");
const money = (n: number) => n.toLocaleString("en-US", { minimumFractionDigits: 2, maximumFractionDigits: 2 });
const unit = (v: string) => solarValue(v, lang.value);

const tx = computed(() =>
  ar.value
    ? {
        offer: "عرض سعر", both: "العرض الفني والمالي", technical: "العرض الفني", financial: "العرض المالي", clientData: "بيانات العميل", clientName: "اسم العميل", offerDate: "تاريخ العرض",
        intro: [
          "يسر شركة Acropol أن تقدم هذا العرض لنظام طاقة شمسية كهروضوئية متصل بالشبكة (Solar On-Grid Photovoltaic System). وقد تم إعداد هذا العرض استجابةً لطلبكم.",
          "نأمل أن يحظى عرضنا باهتمامكم، ونتطلع إلى تلقي ردكم. وفي حال وجود أي استفسارات أو طلبات إضافية للمعلومات، فلا تترددوا في التواصل معنا.",
        ],
        aboutTitle: "مقدمة عن الشركة",
        about: [
          "في Acropol، ندرك أهمية الراحة والكفاءة والاستدامة في كل من البيئات السكنية والتجارية.",
          "ويكرّس فريقنا من المتخصصين ذوي الخبرة جهوده لتقديم حلول موثوقة وموفرة للطاقة وفعالة من حيث التكلفة، سواء من خلال سخانات المياه بالطاقة الشمسية، أو أنظمة الطاقة الشمسية، أو الغلايات المركزية، أو تركيبات أنظمة التدفئة، بما يتوافق مع احتياجاتكم الخاصة.",
          "وسواء كنتم ترغبون في تطوير النظام الحالي لديكم أو تركيب نظام جديد، فإننا نمتلك الخبرة والمعرفة اللازمة لتقديم حلول عالية الجودة تلبي توقعاتكم وتتجاوزها.",
          "يوضح هذا العرض نطاق الأعمال، ومواصفات المعدات، وتفاصيل الأسعار الخاصة بالنظام الذي تم اختياره.",
          "نؤمن بأهمية الشفافية والتواصل المفتوح طوال مراحل تنفيذ المشروع، وفي حال وجود أي استفسارات أو الحاجة إلى مزيد من التوضيح، فلا تترددوا في التواصل معنا. نحن في خدمتكم.",
          "وتفضلوا بقبول خالص التحية،",
        ],
        company: "Acropol Renewable Energy Solutions", companyAr: "أكروبول لحلول الطاقة المتجددة",
        servicesTitle: "خدمات الشركة", excludesTitle: "العرض لا يشمل", technicalTable: "العرض الفني", projectDesc: "وصف المشروع",
        item: "البند", data: "البيانات", mountType: "نوع التركيب", projectType: "نوع المشروع", projectSize: "حجم المشروع", acSide: "التوصيل على جانب التيار المتردد (للنظام المتصل بالشبكة)",
        roof: "تركيب على سطح", ground: "تركيب على الأرض", onGrid: "متصل بالشبكة (On-grid)",
        design: "تصميم النظام", boq: "جدول الكميات الأساسية",
        no: "م", component: "البند (Component)", spec: "النوع والمواصفات", size: "الحجم / Size", qty: "الكمية QTY", unitCol: "الوحدة", price: "إجمالي السعر (بدون ض)",
        terms: "شروط التوريد", answer: "الرد", bindingTerm: "مدة الارتباط", place: "مكان التسليم", payment: "طريقة الدفع", supplyTime: "مدة التوريد", vatStance: "الموقف من ضريبة القيمة المضافة",
        vatExcl: "الأسعار غير شاملة ضريبة القيمة المضافة", vatIncl: "الأسعار شاملة ضريبة القيمة المضافة",
        vSelf: "حتى سريان المناقصة", vPlace: "مخازن شركة أكروبول بالمعادي", vSupply: "أسبوعان من أمر الإسناد", vFirst: "مع أمر الإسناد", vSecond: "مع أمر التوريد", vExcl: ["التركيب", "ضريبة القيمة المضافة"],
        totalExcl: "الإجمالي غير شامل ضريبة القيمة المضافة", vat: (p: number) => `ضريبة القيمة المضافة (${p}%)`, totalIncl: "الإجمالي شاملاً ضريبة القيمة المضافة",
        payTerms: "شروط الدفع", ratio: "النسبة", payDue: "المطلوب دفعه (غير شامل ض)",
        yearsKind: "",
      }
    : {
        offer: "Offer", both: "Technical & financial offer", technical: "Technical Offer", financial: "Financial Offer", clientData: "Client details", clientName: "Client name", offerDate: "Offer date",
        intro: [
          "Acropol is pleased to submit this offer for a grid-connected Solar On-Grid Photovoltaic System, prepared in response to your request.",
          "We hope our offer receives your attention and look forward to your reply. For any questions or additional information, please do not hesitate to contact us.",
        ],
        aboutTitle: "About the company",
        about: [
          "At Acropol we understand the importance of comfort, efficiency and sustainability in both residential and commercial settings.",
          "Our experienced team is dedicated to reliable, energy-saving and cost-effective solutions: solar water heaters, solar power systems, central boilers and heating installations, tailored to your needs.",
          "Whether you want to upgrade your current system or install a new one, we have the experience and knowledge to deliver high-quality solutions that meet and exceed your expectations.",
          "This offer sets out the scope of work, the equipment specifications and the prices of the selected system.",
          "We believe in transparency and open communication throughout the project. If you have any questions or need further clarification, please contact us. We are at your service.",
          "Yours sincerely,",
        ],
        company: "Acropol Renewable Energy Solutions", companyAr: "",
        servicesTitle: "Company services", excludesTitle: "The offer does not include", technicalTable: "Technical offer", projectDesc: "Project description",
        item: "Item", data: "Details", mountType: "Mounting", projectType: "Project type", projectSize: "Project size", acSide: "AC-side connection (grid-connected system)",
        roof: "Rooftop", ground: "Ground mounted", onGrid: "Grid-connected (On-grid)",
        design: "System design", boq: "Bill of quantities",
        no: "#", component: "Item (Component)", spec: "Type & specification", size: "Size", qty: "Qty", unitCol: "Unit", price: "Total price (excl. VAT)",
        terms: "Supply terms", answer: "Reply", bindingTerm: "Validity", place: "Place of delivery", payment: "Payment", supplyTime: "Supply time", vatStance: "VAT",
        vatExcl: "Prices exclude VAT", vatIncl: "Prices include VAT",
        vSelf: "For the validity of the tender", vPlace: "Acropol warehouses, Maadi", vSupply: "Two weeks from the award order", vFirst: "with the award order", vSecond: "with the supply order", vExcl: ["Installation", "VAT"],
        totalExcl: "Total excluding VAT", vat: (p: number) => `VAT (${p}%)`, totalIncl: "Total including VAT",
        payTerms: "Payment terms", ratio: "Share", payDue: "Amount due (excl. VAT)",
        yearsKind: "",
      },
);
const prices = computed(() => solarTenderPrices(d.value));
const rows = computed(() =>
  d.value.boq.map((r, i) => ({ n: i + 1, item: r.component, brand: r.brand.replace(/ or equivalent$/i, ""), spec: r.spec, qty: r.qty ?? 0, unit: unit(r.unit), price: prices.value.lines?.[i] ?? null })),
);
const priced = computed(() => !!prices.value.lines);
const headline = computed(() => `${kwp.value} KWP ON-Grid Offer`);
const mounting = computed(() => (d.value.mounting === "ground" ? tx.value.ground : tx.value.roof));
const excludes = computed(() => (tender.value?.excludes?.length ? tender.value.excludes : tx.value.vExcl).filter((e) => e.trim()));
const firstPct = computed(() => tender.value?.payFirstPct ?? 70);
const firstLabel = computed(() => tender.value?.payFirstLabel?.trim() || tx.value.vFirst);
const secondLabel = computed(() => tender.value?.paySecondLabel?.trim() || tx.value.vSecond);
const paymentLine = computed(() => `${firstPct.value}% ${firstLabel.value} · ${100 - firstPct.value}% ${secondLabel.value}`);
const vatStance = computed(() => (d.value.vatIncluded ? tx.value.vatIncl : tx.value.vatExcl));
const analysisData = computed<SolarOfferData>(() => ({ ...d.value, total: prices.value.excl }));

// which pages each file has: the title page, the first rows, further rows, and the closing tables
type PageDef = { k: "intro" | "main" | "rows" | "tail"; rows: typeof rows.value; titled?: boolean; tail?: boolean };
function layout(kind: "technical" | "financial", titledMain: boolean): PageDef[] {
  const list = rows.value;
  const pages: PageDef[] = [];
  if (!titledMain) pages.push({ k: "intro", rows: [] });
  const firstSize = titledMain ? 10 : 12;
  pages.push({ k: "main", rows: list.slice(0, firstSize), titled: titledMain });
  for (let i = firstSize; i < list.length; i += 22) pages.push({ k: "rows", rows: list.slice(i, i + 22) });
  const last = pages[pages.length - 1]!;
  if (last.k === "rows" && last.rows.length <= 14) last.tail = true;
  else pages.push({ k: "tail", rows: [] });
  void kind;
  return pages;
}
const techPages = computed(() => layout("technical", false));
const coverLabel = computed(() => (part.value === "both" ? tx.value.both : part.value === "technical" ? tx.value.technical : tx.value.financial));
const coverValid = computed(() => tender.value?.validity?.trim() || tx.value.vSelf);
const finPages = computed(() => layout("financial", part.value === "both"));
const showTech = computed(() => part.value !== "financial");
const showFin = computed(() => part.value !== "technical");
const finOffset = computed(() => 1 + (showTech.value ? techPages.value.length : 0));
const analysisPages = computed(() => (showFin.value && d.value.analysis ? 2 : 0));
const total = computed(() => 1 + (showTech.value ? techPages.value.length : 0) + (showFin.value ? finPages.value.length : 0) + analysisPages.value);
</script>

<template>
  <div class="sq tender" :dir="ar ? 'rtl' : 'ltr'" :lang="lang">
    <SolarCoverPage :data="d" :ref-no="refNo" :lang="lang" :label="coverLabel" :head="coverLabel" :valid-text="coverValid" />

    <!-- the technical offer -->
    <template v-if="showTech">
      <section v-for="(p, pi) in techPages" :key="`t${pi}`" class="sq-page">
        <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>{{ tx.offer }} <bdi dir="ltr">{{ refNo }}</bdi></b><span><bdi dir="ltr">{{ date }}</bdi></span></div></header>
        <template v-if="p.k === 'intro'">
          <div class="title"><h2>{{ tx.technical }}</h2></div>
          <div class="content">
            <p class="tn-head" dir="ltr"><bdi>{{ headline }}</bdi></p>
            <table class="kv tn-client"><tbody>
              <tr><td>{{ tx.clientName }}</td><td dir="auto">{{ d.clientName }}</td></tr>
              <tr><td>{{ tx.offerDate }}</td><td><bdi dir="ltr">{{ date }}</bdi></td></tr>
            </tbody></table>
            <p v-for="t in tx.intro" :key="t" class="tn-p">{{ t }}</p>
            <h3><em />{{ tx.aboutTitle }}</h3>
            <p v-for="t in tx.about" :key="t" class="tn-p">{{ t }}</p>
            <p class="tn-sign"><bdi dir="ltr">{{ tx.company }}</bdi><template v-if="tx.companyAr"><br />{{ tx.companyAr }}</template></p>
          </div>
        </template>
        <template v-else>
          <div v-if="p.k === 'main'" class="content">
            <h3><em />{{ tx.servicesTitle }}</h3>
            <p class="tn-sub">{{ tx.excludesTitle }}</p>
            <ul class="tn-list"><li v-for="e in excludes" :key="e">{{ e }}</li></ul>
            <h3><em />{{ tx.technicalTable }}</h3>
            <table class="kv tn-kv"><tbody>
              <tr><td>{{ tx.mountType }}</td><td>{{ mounting }}</td></tr>
              <tr><td>{{ tx.projectType }}</td><td>{{ tx.onGrid }}</td></tr>
              <tr><td>{{ tx.projectSize }}</td><td><bdi dir="ltr">{{ kwp }} kWp</bdi></td></tr>
              <tr><td>{{ tx.acSide }}</td><td><bdi dir="ltr">{{ d.inverter.kw }} kW</bdi></td></tr>
            </tbody></table>
          </div>
          <div v-if="p.rows.length" class="content">
            <h3 v-if="p.k === 'main'"><em />{{ tx.design }} · {{ tx.boq }}</h3>
            <table class="boq dense">
              <thead><tr><th>{{ tx.no }}</th><th>{{ tx.component }}</th><th>{{ tx.spec }}</th><th>{{ tx.size }}</th><th>{{ tx.qty }}</th><th>{{ tx.unitCol }}</th></tr></thead>
              <tbody>
                <tr v-for="r in p.rows" :key="r.n"><td>{{ r.n }}</td><td><bdi>{{ r.item }}</bdi></td><td><bdi>{{ r.brand }}</bdi></td><td><bdi>{{ r.spec }}</bdi></td><td>{{ r.qty }}</td><td>{{ r.unit }}</td></tr>
              </tbody>
            </table>
          </div>
          <div v-if="p.tail" class="content">
            <h3><em />{{ tx.terms }}</h3>
            <table class="kv tn-kv"><tbody>
              <tr><td>{{ tx.bindingTerm }}</td><td>{{ tender?.validity?.trim() || tx.vSelf }}</td></tr>
              <tr><td>{{ tx.place }}</td><td>{{ tender?.place?.trim() || tx.vPlace }}</td></tr>
              <tr><td>{{ tx.payment }}</td><td>{{ paymentLine }}</td></tr>
              <tr><td>{{ tx.supplyTime }}</td><td>{{ tender?.supplyTime?.trim() || tx.vSupply }}</td></tr>
              <tr><td>{{ tx.vatStance }}</td><td>{{ vatStance }}</td></tr>
            </tbody></table>
          </div>
        </template>
        <footer><span dir="ltr">{{ phone }}</span><span dir="ltr">info@acropol.com.eg</span><span dir="ltr">www.acropol.com.eg</span><span class="pg" dir="ltr">{{ pi + 2 }} / {{ total }}</span></footer>
      </section>
    </template>

    <!-- the financial offer -->
    <template v-if="showFin">
      <section v-for="(p, pi) in finPages" :key="`f${pi}`" class="sq-page">
        <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>{{ tx.offer }} <bdi dir="ltr">{{ refNo }}</bdi></b><span><bdi dir="ltr">{{ date }}</bdi></span></div></header>
        <template v-if="p.k === 'intro'">
          <div class="title"><h2>{{ tx.financial }}</h2></div>
          <div class="content">
            <p class="tn-head" dir="ltr"><bdi>{{ headline }}</bdi></p>
            <table class="kv tn-client"><tbody>
              <tr><td>{{ tx.clientName }}</td><td dir="auto">{{ d.clientName }}</td></tr>
              <tr><td>{{ tx.offerDate }}</td><td><bdi dir="ltr">{{ date }}</bdi></td></tr>
            </tbody></table>
            <p v-for="t in tx.intro" :key="t" class="tn-p">{{ t }}</p>
            <h3><em />{{ tx.aboutTitle }}</h3>
            <p v-for="t in tx.about" :key="t" class="tn-p">{{ t }}</p>
            <p class="tn-sign"><bdi dir="ltr">{{ tx.company }}</bdi><template v-if="tx.companyAr"><br />{{ tx.companyAr }}</template></p>
          </div>
        </template>
        <template v-else>
          <div v-if="p.titled" class="title"><h2>{{ tx.financial }}</h2></div>
          <div v-if="p.k === 'main'" class="content">
            <p v-if="p.titled" class="tn-head" dir="ltr"><bdi>{{ headline }}</bdi></p>
            <table v-if="p.titled" class="kv tn-client"><tbody>
              <tr><td>{{ tx.clientName }}</td><td dir="auto">{{ d.clientName }}</td></tr>
              <tr><td>{{ tx.offerDate }}</td><td><bdi dir="ltr">{{ date }}</bdi></td></tr>
            </tbody></table>
            <h3><em />{{ tx.projectDesc }}</h3>
            <table class="kv tn-kv"><tbody>
              <tr><td>{{ tx.mountType }}</td><td>{{ mounting }}</td></tr>
              <tr><td>{{ tx.projectType }}</td><td>{{ tx.onGrid }}</td></tr>
              <tr><td>{{ tx.projectSize }}</td><td><bdi dir="ltr">{{ kwp }} kWp</bdi></td></tr>
              <tr><td>{{ tx.acSide }}</td><td><bdi dir="ltr">{{ d.inverter.kw }} kW</bdi></td></tr>
            </tbody></table>
          </div>
          <div v-if="p.rows.length" class="content">
            <h3 v-if="p.k === 'main'"><em />{{ tx.boq }}</h3>
            <table class="boq dense">
              <thead><tr><th>{{ tx.no }}</th><th>{{ tx.component }}</th><th>{{ tx.spec }}</th><th>{{ tx.size }}</th><th>{{ tx.qty }}</th><th>{{ tx.unitCol }}</th><th v-if="priced">{{ tx.price }}</th></tr></thead>
              <tbody>
                <tr v-for="r in p.rows" :key="r.n"><td>{{ r.n }}</td><td><bdi>{{ r.item }}</bdi></td><td><bdi>{{ r.brand }}</bdi></td><td><bdi>{{ r.spec }}</bdi></td><td>{{ r.qty }}</td><td>{{ r.unit }}</td><td v-if="priced"><bdi dir="ltr">{{ money(r.price ?? 0) }}</bdi></td></tr>
              </tbody>
            </table>
          </div>
          <div v-if="p.tail" class="content">
            <table class="kv tn-totals"><tbody>
              <tr><td>{{ tx.totalExcl }}</td><td><b dir="ltr">{{ whole(prices.excl) }}</b> <span>({{ amountInWords(prices.excl, lang) }})</span></td></tr>
              <tr><td>{{ tx.vat(prices.vatPct) }}</td><td><b dir="ltr">{{ whole(prices.vat) }}</b> <span>({{ amountInWords(prices.vat, lang) }})</span></td></tr>
              <tr><td>{{ tx.totalIncl }}</td><td><b dir="ltr">{{ whole(prices.incl) }}</b> <span>({{ amountInWords(prices.incl, lang) }})</span></td></tr>
            </tbody></table>
            <h3><em />{{ tx.payTerms }}</h3>
            <table class="boq tn-pay">
              <thead><tr><th>{{ tx.item }}</th><th>{{ tx.ratio }}</th><th>{{ tx.payDue }}</th></tr></thead>
              <tbody>
                <tr><td>{{ firstLabel }}</td><td><bdi dir="ltr">{{ firstPct }}%</bdi></td><td><bdi dir="ltr">{{ whole(prices.first) }}</bdi></td></tr>
                <tr><td>{{ secondLabel }}</td><td><bdi dir="ltr">{{ 100 - firstPct }}%</bdi></td><td><bdi dir="ltr">{{ whole(prices.second) }}</bdi></td></tr>
              </tbody>
            </table>
          </div>
        </template>
        <footer><span dir="ltr">{{ phone }}</span><span dir="ltr">info@acropol.com.eg</span><span dir="ltr">www.acropol.com.eg</span><span class="pg" dir="ltr">{{ finOffset + pi + 1 }} / {{ total }}</span></footer>
      </section>
      <SolarAnalysisPages v-if="d.analysis" :data="analysisData" :ref-no="refNo" :lang="lang" :page="finOffset + finPages.length + 1" :total="total" />
    </template>
  </div>
</template>
