<script setup lang="ts">
// The printed On-Grid Solar PV offer: eight A4 pages (the company and its clients come from the company profile). English, left to right; the client's name may be Arabic.
const props = defineProps<{ data: SolarOfferData; refNo: string }>();

const d = computed(() => props.data);
const kwp = computed(() => solarActualKwp(d.value.panels, d.value.panelWp));
const date = computed(() => formatDMY(d.value.date));
const until = computed(() => formatDMY(solarValidUntil(d.value.date, d.value.validityDays)));
const mounting = computed(() => (d.value.mounting === "ground" ? "Ground mounted" : "Rooftop"));
const lines = computed(() => solarPriceLines(d.value));
const money = (n: number) => new Intl.NumberFormat("en-US", { maximumFractionDigits: 2 }).format(n);
const down = computed(() => Math.round(d.value.total * d.value.downPaymentPct) / 100);
const phone = "+2 0100 203 8000";
const address = "20-B Obour Buildings, Salah Salem St., Heliopolis, Cairo";

const flow = computed(() => [
  { t: "PV modules", s: `${d.value.panels} × ${d.value.panelWp} Wp`, c: "sun" },
  { t: "DC combiner", s: `${d.value.inverter.strings} strings · ${d.value.inverter.combinerBreaker}`, c: "" },
  { t: "Inverter", s: `${d.value.inverterBrand} ${d.value.inverter.model}`, c: "" },
  { t: "AC protection", s: `MCCB ${d.value.inverter.acBreaker}`, c: "" },
  { t: "Grid", s: "Net-metering", c: "grid" },
]);
const description = computed(() => [
  ["Project type", "On-Grid"],
  ["Mounting", mounting.value],
  ["Project size (DC)", `${kwp.value} kWp (target ${d.value.targetKwp} kWp)`],
  ["PV modules", `${d.value.panels} × ${d.value.panelWp} Wp`],
  ["Inverter", `1 × ${d.value.inverter.model} (${d.value.inverter.kw} kW)`],
  ["Strings / combiners", `${d.value.inverter.strings} / 1`],
  ["Battery storage", "Not included"],
]);
const warranty = computed(() => {
  const w = d.value.warranty;
  return [
    { n: w.systemMonths, u: "months", t: "Acropol warranty on the system overall" },
    { n: w.panelPerformanceYears, u: "years", t: `PV module performance (${w.panelProductYears} years manufacturing)` },
    { n: w.structureYears, u: "years", t: "Mounting structure" },
    { n: w.inverterYears, u: "years", t: "Inverter manufacturing" },
  ];
});

// the cover's picture: rows of panels receding towards the horizon
const panels = [
  { y: 250, h: 34, o: 0.55 },
  { y: 292, h: 48, o: 0.7 },
  { y: 350, h: 68, o: 0.85 },
  { y: 430, h: 96, o: 1 },
].flatMap(({ y, h, o }) => {
  const w = h * 1.25;
  const k = h * 0.45;
  const out: { o: number; face: string; grid: string }[] = [];
  for (let x = -60; x < 860; x += w + h * 0.18) {
    out.push({ o, face: `M${x + k} ${y}h${w}l${-k} ${h}h${-w}z`, grid: `M${x + k / 2} ${y + h / 2}h${w}M${x + k + w / 3} ${y}l${-k} ${h}M${x + k + (2 * w) / 3} ${y}l${-k} ${h}` });
  }
  return out;
});
</script>

<template>
  <div class="sq" dir="ltr" lang="en">
    <!-- 1: cover -->
    <section class="sq-page cover">
      <div class="brand">
        <img src="/acropol-logo.png" alt="Acropol" />
        <div class="ref"><b>Preliminary Offer</b><span>{{ refNo }} · {{ date }}</span></div>
      </div>
      <div class="hero">
        <svg viewBox="0 0 794 672" preserveAspectRatio="xMidYMax slice" xmlns="http://www.w3.org/2000/svg">
          <defs>
            <linearGradient id="sq-cell" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#1668A8" /><stop offset="1" stop-color="#0A3563" /></linearGradient>
          </defs>
          <g fill="none" stroke="#FFC24D">
            <circle cx="640" cy="130" r="64" opacity=".55" /><circle cx="640" cy="130" r="88" opacity=".3" /><circle cx="640" cy="130" r="116" opacity=".14" />
          </g>
          <circle cx="640" cy="130" r="44" fill="#FFC24D" />
          <g transform="translate(0 132)">
            <g v-for="(p, i) in panels" :key="i" :opacity="p.o">
              <path :d="p.face" fill="url(#sq-cell)" stroke="#7FD0F5" stroke-width="1" />
              <path :d="p.grid" fill="none" stroke="#7FD0F5" stroke-width=".5" opacity=".6" />
            </g>
          </g>
        </svg>
        <div class="head">
          <p>On-Grid Solar PV System</p>
          <h1>{{ kwp }}<small>kWp</small></h1>
          <p class="sub">{{ mounting }} installation · Grid-tied with net-metering</p>
        </div>
      </div>
      <div class="for">
        <div><span>Prepared for</span><b dir="auto">{{ d.clientName }}</b></div>
        <div><span>Project</span><b>{{ d.targetKwp }} kWp On-Grid Solar PV</b></div>
        <div><span>Valid until</span><b>{{ until }}</b></div>
      </div>
      <div class="contact">{{ address }} · {{ phone }} · www.acropol.com.eg</div>
    </section>

    <!-- 2: the company -->
    <section class="sq-page">
      <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>Offer {{ refNo }}</b><span>{{ date }}</span></div></header>
      <div class="title"><i>01</i><h2>Why Acropol</h2></div>
      <div class="content">
        <p class="lead">Acropol has been building renewable energy systems since 2006: solar PV, solar pumping and solar water heating, with sales and service in more than 9 countries. We choose components for quality, durability and reliability, and stand behind them with trained engineers and after-sales service.</p>
        <div class="kpis">
          <div><b>2006</b><span>Founded in Cairo</span></div>
          <div><b>9+</b><span>Countries of sales &amp; service</span></div>
          <div><b>6,000+</b><span>Solar water heaters installed</span></div>
          <div><b>17,000+</b><span>m² of solar collectors</span></div>
        </div>
        <h3><em />Some of our solar PV projects</h3>
        <figure class="shot"><img src="/offer/aswan-100kwp.jpg" alt="" /><figcaption><b>100 kWp</b> On-Grid · Aswan Governorate</figcaption></figure>
        <div class="shots">
          <figure class="shot"><img src="/offer/pgesco-10kwp.jpg" alt="" /><figcaption><b>10 kWp</b> On-Grid · PGESCo</figcaption></figure>
          <figure class="shot"><img src="/offer/farm-10kwp.jpg" alt="" /><figcaption><b>10 kWp</b> On-Grid · Olive farm</figcaption></figure>
        </div>
        <p class="note">Also: 46.97 kWp building-integrated system for Union National Bank Egypt, and solar pumping stations up to 80 kWp in Toshka, Al Wahat, Minia and Sinai. Maintenance line: +2 0100 793 5000.</p>
      </div>
      <footer><span>{{ phone }}</span><span>info@acropol.com.eg</span><span>www.acropol.com.eg</span><span class="pg">2 / 8</span></footer>
    </section>

    <!-- 3: clients -->
    <section class="sq-page">
      <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>Offer {{ refNo }}</b><span>{{ date }}</span></div></header>
      <div class="title"><i>02</i><h2>Clients who trust us</h2></div>
      <div class="content">
        <h3><em />Hotels &amp; resorts</h3>
        <img class="logos" src="/offer/clients-hotels.jpg" alt="" />
        <h3><em />Business, health &amp; government</h3>
        <img class="logos" src="/offer/clients-business.jpg" alt="" />
      </div>
      <footer><span>{{ phone }}</span><span>info@acropol.com.eg</span><span>www.acropol.com.eg</span><span class="pg">3 / 8</span></footer>
    </section>

    <!-- 4: the system -->
    <section class="sq-page">
      <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>Offer {{ refNo }}</b><span>{{ date }}</span></div></header>
      <div class="title"><i>03</i><h2>Your system at a glance</h2></div>
      <div class="content">
        <p class="lead">Thank you for considering Acropol. This offer sets out the system we propose for you, what it includes, and its price. We would be glad to answer any question.</p>
        <div class="kpis">
          <div><b>{{ kwp }}</b><span>kWp installed (DC)</span></div>
          <div><b>{{ d.panels }}</b><span>PV modules · {{ d.panelWp }} Wp</span></div>
          <div><b>{{ d.inverter.kw }}</b><span>kW inverter (AC)</span></div>
          <div><b>{{ solarDcAc(kwp, d.inverter.kw) }}</b><span>DC / AC ratio</span></div>
        </div>
        <h3><em />How it works</h3>
        <div class="flow">
          <template v-for="(n, i) in flow" :key="n.t">
            <span v-if="i" class="arrow" />
            <div class="node" :class="n.c"><b>{{ n.t }}</b><span>{{ n.s }}</span></div>
          </template>
        </div>
        <h3><em />Project description</h3>
        <table class="kv">
          <thead><tr><th>Item</th><th>Detail</th></tr></thead>
          <tbody><tr v-for="r in description" :key="r[0]"><td>{{ r[0] }}</td><td>{{ r[1] }}</td></tr></tbody>
        </table>
      </div>
      <footer><span>{{ phone }}</span><span>info@acropol.com.eg</span><span>www.acropol.com.eg</span><span class="pg">4 / 8</span></footer>
    </section>

    <!-- 5: bill of quantities -->
    <section class="sq-page">
      <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>Offer {{ refNo }}</b><span>{{ date }}</span></div></header>
      <div class="title"><i>04</i><h2>Bill of quantities</h2></div>
      <div class="content">
        <table class="boq" :class="{ dense: d.boq.length > 12 }">
          <thead><tr><th>Component</th><th>Brand</th><th>Specification</th><th>Qty</th><th>Origin</th><th>Warranty</th></tr></thead>
          <tbody>
            <tr v-for="r in d.boq" :key="r.key"><td>{{ r.component }}</td><td>{{ r.brand }}</td><td>{{ r.spec }}</td><td>{{ r.qty ?? 0 }} {{ r.unit }}</td><td>{{ r.origin }}</td><td>{{ r.warranty }}</td></tr>
          </tbody>
        </table>
      </div>
      <footer><span>{{ phone }}</span><span>info@acropol.com.eg</span><span>www.acropol.com.eg</span><span class="pg">5 / 8</span></footer>
    </section>

    <!-- 6: scope and warranty -->
    <section class="sq-page">
      <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>Offer {{ refNo }}</b><span>{{ date }}</span></div></header>
      <div class="title"><i>05</i><h2>Scope of work &amp; warranty</h2></div>
      <div class="content">
        <table class="scope">
          <thead><tr><th>Work</th><th>Description</th><th>Included</th></tr></thead>
          <tbody>
            <tr v-for="x in d.scope" :key="x.work"><td><b>{{ x.work }}</b></td><td>{{ x.description }}</td><td><span :class="x.included ? 'yes' : 'no'">{{ x.included ? "✓ Yes" : "✕ No" }}</span></td></tr>
          </tbody>
        </table>
        <h3><em />Design basis</h3>
        <ul class="two">
          <li v-for="x in d.designBasis" :key="x">{{ x }}</li>
        </ul>
        <h3><em />Warranty</h3>
        <div class="war">
          <div v-for="w in warranty" :key="w.t"><b>{{ w.n }}<small>{{ w.u }}</small></b><span>{{ w.t }}</span></div>
        </div>
      </div>
      <footer><span>{{ phone }}</span><span>info@acropol.com.eg</span><span>www.acropol.com.eg</span><span class="pg">6 / 8</span></footer>
    </section>

    <!-- 7: price -->
    <section class="sq-page">
      <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>Offer {{ refNo }}</b><span>{{ date }}</span></div></header>
      <div class="title"><i>06</i><h2>Your investment</h2></div>
      <div class="content">
        <table class="fin">
          <thead><tr><th>#</th><th>Item</th><th>Description</th><th>Qty</th></tr></thead>
          <tbody><tr v-for="(l, i) in lines" :key="i"><td>{{ i + 1 }}</td><td>{{ l.item }}</td><td>{{ l.description }}</td><td>{{ l.qty }}</td></tr></tbody>
        </table>
        <div class="total"><div><span>Total price</span><small>{{ d.vatIncluded ? `Including ${d.vatPct ?? 14}% VAT` : "Excluding VAT" }}</small></div><b>{{ money(d.total) }}<small>EGP</small></b></div>
        <h3><em />Payment terms</h3>
        <div class="pay">
          <div class="a"><b>{{ d.downPaymentPct }}%</b><span>Down payment</span><strong>{{ money(down) }} EGP</strong></div>
          <div v-if="d.downPaymentPct < 100" class="b"><b>{{ 100 - d.downPaymentPct }}%</b><span>Upon supply of materials</span><strong>{{ money(Math.round((d.total - down) * 100) / 100) }} EGP</strong></div>
        </div>
        <p class="note">This offer is valid for {{ d.validityDays }} days from {{ date }} (until {{ until }}).</p>
      </div>
      <footer><span>{{ phone }}</span><span>info@acropol.com.eg</span><span>www.acropol.com.eg</span><span class="pg">7 / 8</span></footer>
    </section>

    <!-- 8: conditions and acceptance -->
    <section class="sq-page">
      <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>Offer {{ refNo }}</b><span>{{ date }}</span></div></header>
      <div class="title"><i>07</i><h2>Conditions &amp; acceptance</h2></div>
      <div class="content">
        <p class="lead">This offer is preliminary and budgetary. It is based on data provided by the client, with general installation and supply conditions.</p>
        <div class="cols">
          <div class="box ok">
            <h4>Needed for a binding offer</h4>
            <ol><li v-for="x in d.prerequisites" :key="x">{{ x }}</li></ol>
          </div>
          <div class="box out">
            <h4>Not included</h4>
            <ol><li v-for="x in d.excludes" :key="x">{{ x }}</li></ol>
          </div>
        </div>
        <h3><em />Acceptance</h3>
        <div class="sign">
          <div><b>For the client</b><p>Name</p><p>Signature</p><p>Date</p></div>
          <div><b>For Acropol</b><p>Name</p><p>Signature</p><p>Date</p></div>
        </div>
        <div class="thanks"><b>Let the sun pay part of your bill.</b><span>Acropol Renewable Energy Solutions S.A.E · {{ address }}, Egypt</span></div>
      </div>
      <footer><span>{{ phone }}</span><span>info@acropol.com.eg</span><span>www.acropol.com.eg</span><span class="pg">8 / 8</span></footer>
    </section>
  </div>
</template>

<style>
/* Plain colours and sizes on purpose: the page is drawn into the PDF exactly as written here. */
.sq {
  width: 210mm;
  color: #1b2838;
  font-family: "Thmanyah Sans", "Segoe UI", Helvetica, Arial, sans-serif;
  font-size: 10.5pt;
  line-height: 1.5;
  text-align: left;
  & * { margin: 0; padding: 0; box-sizing: border-box; -webkit-print-color-adjust: exact; print-color-adjust: exact; }
  & .sq-page { width: 210mm; height: 297mm; background: #fff; position: relative; overflow: hidden; margin-bottom: 6mm; }
  & .top { display: flex; justify-content: space-between; align-items: center; padding: 10mm 16mm 0; }
  & .top img { height: 17mm; width: auto; }
  & .ref { text-align: right; line-height: 1.4; }
  & .ref b { display: block; color: #0b2e57; font-size: 10.5pt; }
  & .ref span { color: #6b7a8f; font-size: 9pt; }
  & .title { display: flex; align-items: baseline; gap: 4mm; margin: 8mm 16mm 6mm; padding-bottom: 3mm; border-bottom: 0.6mm solid #0b2e57; }
  & .title i { font-style: normal; font-weight: 700; color: #f5a623; font-size: 13pt; }
  & h2 { color: #0b2e57; font-size: 20pt; font-weight: 700; }
  & h3 { color: #0b2e57; font-size: 11.5pt; font-weight: 700; margin: 7mm 0 3mm; display: flex; align-items: center; gap: 2.5mm; }
  & h3 em { width: 5mm; height: 1mm; background: #f5a623; border-radius: 1mm; }
  & .content { padding: 0 16mm; }
  & footer { position: absolute; left: 16mm; right: 16mm; bottom: 8mm; display: flex; gap: 7mm; border-top: 0.25mm solid #d8e0ea; padding-top: 3mm; font-size: 8.5pt; color: #6b7a8f; }
  & footer .pg { margin-left: auto; color: #0b2e57; font-weight: 700; }
  & .lead { font-size: 11.5pt; color: #43536a; }
  & table { width: 100%; border-collapse: collapse; font-size: 9.5pt; }
  & th { text-align: left; font-size: 8pt; text-transform: uppercase; color: #6b7a8f; font-weight: 700; padding: 2.2mm 2.5mm; border-bottom: 0.4mm solid #0b2e57; }
  & td { padding: 2.2mm 2.5mm; border-bottom: 0.25mm solid #e4eaf2; vertical-align: middle; }
  & tbody tr:nth-child(even) td { background: #f6f9fc; }
  & .kv td:first-child { color: #6b7a8f; width: 45%; }
  & .kv td:last-child { font-weight: 700; color: #0b2e57; }
  & .boq td { padding: 3mm 2.2mm; font-size: 9pt; }
  & .boq td:first-child { font-weight: 700; color: #0b2e57; }
  & .boq td:nth-child(4) { font-weight: 700; white-space: nowrap; }
  & .boq td:last-child { font-size: 8.5pt; }
  & .kpis { display: grid; grid-template-columns: repeat(4, 1fr); gap: 4mm; margin-top: 7mm; }
  & .kpis div { background: #0b2e57; color: #fff; border-radius: 3mm; padding: 5mm 4mm; border-bottom: 1.6mm solid #f5a623; }
  & .kpis b { display: block; font-size: 25pt; line-height: 1.2; }
  & .kpis span { font-size: 8.5pt; color: #bbd6ef; }
  & .flow { display: flex; align-items: stretch; }
  & .node { flex: 1; border: 0.35mm solid #c9d6e6; border-radius: 2.5mm; padding: 3mm 1.5mm; text-align: center; background: #f6f9fc; }
  & .node b { display: block; font-size: 9pt; color: #0b2e57; }
  & .node span { font-size: 7.5pt; color: #6b7a8f; display: block; line-height: 1.35; }
  & .node.sun { background: #fff5e2; border-color: #f5a623; }
  & .node.grid { background: #e7f5fd; border-color: #1e9bd7; display: block; }
  & .arrow { width: 4mm; align-self: center; height: 0.8mm; background: #1e9bd7; }
  & .scope td:last-child { white-space: nowrap; text-align: center; }
  & .yes { color: #1b8a5a; font-weight: 700; }
  & .no { color: #c0392b; font-weight: 700; }
  & ul.two { display: grid; grid-template-columns: 1fr 1fr; gap: 1mm 8mm; list-style: none; }
  & ul.two li { padding-left: 4mm; position: relative; }
  & ul.two li::before { content: ""; position: absolute; left: 0; top: 2.2mm; width: 1.6mm; height: 1.6mm; border-radius: 50%; background: #1e9bd7; }
  & .war { display: grid; grid-template-columns: repeat(4, 1fr); gap: 4mm; }
  & .war div { border: 0.3mm solid #d8e0ea; border-radius: 3mm; padding: 4mm; }
  & .war b { display: block; font-size: 21pt; color: #1e9bd7; line-height: 1.2; }
  & .war b small { font-size: 8.5pt; margin-left: 1mm; color: #6b7a8f; font-weight: 700; }
  & .war span { font-size: 8.5pt; color: #43536a; line-height: 1.4; display: block; margin-top: 1.5mm; }
  & .fin td { padding: 1.05mm 2.5mm; font-size: 9pt; }
  & .boq.dense td { padding: 2.1mm 2.2mm; }
  & .fin td:first-child { color: #8796aa; width: 8mm; }
  & .fin td:last-child { text-align: right; white-space: nowrap; }
  & .total { display: flex; justify-content: space-between; align-items: center; background: #0b2e57; color: #fff; border-radius: 3mm; padding: 5mm 7mm; margin-top: 5mm; border-left: 2.5mm solid #f5a623; }
  & .total span { display: block; font-size: 13pt; font-weight: 700; }
  & .total div small { color: #bbd6ef; font-size: 9pt; }
  & .total b { font-size: 28pt; }
  & .total b small { font-size: 11pt; margin-left: 2mm; color: #ffc24d; }
  & .pay { display: flex; gap: 1.5mm; }
  & .pay div { border-radius: 2.5mm; padding: 3.5mm 4mm; line-height: 1.4; }
  & .pay .a { flex: 6; background: #e7f5fd; }
  & .pay .b { flex: 4; background: #fff5e2; }
  & .pay b { font-size: 16pt; color: #0b2e57; margin-right: 2mm; }
  & .pay span { color: #43536a; }
  & .pay strong { display: block; color: #0b2e57; }
  & figure.shot { position: relative; }
  & figure.shot img { display: block; width: 100%; height: auto; border-radius: 2.5mm; }
  & figure.shot figcaption { font-size: 8.5pt; color: #43536a; padding-top: 1mm; }
  & figure.shot figcaption b { color: #0b2e57; }
  & .shots { display: grid; grid-template-columns: 1fr 1fr; gap: 4mm; margin-top: 3mm; }
  & img.logos { display: block; width: 100%; height: auto; border-radius: 3mm; }
  & .note { margin-top: 4mm; font-size: 9pt; color: #6b7a8f; }
  & .cols { display: grid; grid-template-columns: 1fr 1fr; gap: 5mm; margin-top: 6mm; }
  & .box { border-radius: 3mm; padding: 5mm; background: #f6f9fc; border-top: 1.4mm solid; }
  & .box.ok { border-color: #1b8a5a; }
  & .box.out { border-color: #c0392b; }
  & .box h4 { color: #0b2e57; margin-bottom: 2mm; font-weight: 700; }
  & .box ol { padding-left: 4.5mm; font-size: 9.5pt; list-style: decimal; }
  & .box li { margin-bottom: 1mm; }
  & .sign { display: grid; grid-template-columns: 1fr 1fr; gap: 5mm; }
  & .sign div { border: 0.3mm solid #d8e0ea; border-radius: 3mm; padding: 5mm; }
  & .sign b { color: #0b2e57; }
  & .sign p { border-bottom: 0.25mm dashed #a9b6c8; font-size: 8.5pt; color: #8796aa; padding-top: 7mm; }
  & .thanks { margin-top: 8mm; text-align: center; }
  & .thanks b { display: block; color: #0b2e57; font-size: 15pt; }
  & .thanks span { font-size: 8.5pt; color: #6b7a8f; }
  & .cover .brand { display: flex; justify-content: space-between; align-items: center; padding: 13mm 16mm 0; }
  & .cover .brand img { height: 33mm; width: auto; }
  & .hero { position: absolute; left: 0; right: 0; top: 56mm; height: 178mm; background: linear-gradient(165deg, #0b2e57 0%, #0e4478 55%, #1e7fc0 100%); }
  & .hero svg { position: absolute; left: 0; top: 0; width: 210mm; height: 178mm; }
  & .hero .head { position: absolute; left: 16mm; top: 14mm; color: #fff; }
  & .head p { font-size: 15pt; font-weight: 700; color: #cbe6fa; }
  & .head h1 { font-size: 80pt; line-height: 1.15; font-weight: 700; }
  & .head h1 small { font-size: 24pt; color: #ffc24d; margin-left: 3mm; }
  & .head .sub { font-size: 10.5pt; font-weight: 400; }
  & .for { position: absolute; left: 16mm; right: 16mm; top: 241mm; display: grid; grid-template-columns: 1.2fr 1.4fr 0.8fr; gap: 6mm; }
  & .for div { border-top: 1mm solid #f5a623; padding-top: 3mm; }
  & .for span { display: block; font-size: 8pt; text-transform: uppercase; color: #8796aa; }
  & .for b { display: block; font-size: 11.5pt; color: #0b2e57; text-align: left; }
  & .contact { position: absolute; left: 16mm; right: 16mm; bottom: 9mm; font-size: 8.5pt; color: #6b7a8f; text-align: center; }
}
</style>
