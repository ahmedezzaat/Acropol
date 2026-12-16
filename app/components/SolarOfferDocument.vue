<script setup lang="ts">
// The printed On-Grid Solar PV offer: nine A4 pages (the company, its clients and countries come from the company profile), ten with the savings page. English or Arabic (right to left); names of components and brands stay as they are.
const props = defineProps<{ data: SolarOfferData; refNo: string; lang?: SolarLang }>();

const d = computed(() => props.data);
const lang = computed<SolarLang>(() => props.lang ?? d.value.lang ?? "en");
const x = computed(() => solarText(lang.value));
const value = (v: string) => solarValue(v, lang.value);
const usual = (v: string) => solarUsualLine(v, lang.value);
const kwp = computed(() => solarActualKwp(d.value.panels, d.value.panelWp));
const date = computed(() => formatDMY(d.value.date));
const until = computed(() => formatDMY(solarValidUntil(d.value.date, d.value.validityDays)));
const mounting = computed(() => (d.value.mounting === "ground" ? x.value.ground : x.value.roof));
const lines = computed(() => [
  ...d.value.boq.map((r) => ({ item: r.component, description: `${r.brand.replace(/ or equivalent$/i, "")} · ${r.spec}`, qty: r.qty ?? 0, unit: value(r.unit) })),
  { item: x.value.install, description: x.value.installDesc, qty: 1, unit: value("set") },
]);
const money = (n: number) => new Intl.NumberFormat("en-US", { maximumFractionDigits: 2 }).format(n);
const down = computed(() => Math.round(d.value.total * d.value.downPaymentPct) / 100);
const phone = "+2 0100 203 8000";

// savings and payback, when the client's bill or consumption was given
const saved = computed(() => (d.value.savings ? solarSavingsYears(d.value.savings, kwp.value, d.value.total) : null));
const pages = computed(() => (saved.value ? 10 : 9));
const whole = (n: number) => Math.round(n).toLocaleString("en-US");
const barTop = computed(() => Math.max(saved.value?.total ?? 0, d.value.total));
const milestones = computed(() => saved.value?.years.filter((y) => [1, 2, 3, 5, 10, 15, 20, 25].includes(y.year)) ?? []);

const flow = computed(() => [
  { t: "PV modules", s: `${d.value.panels} × ${d.value.panelWp} Wp`, c: "sun" },
  { t: "DC combiner", s: `${d.value.inverter.strings} ${x.value.strings} · ${d.value.inverter.combinerBreaker}`, c: "" },
  { t: "Inverter", s: `${d.value.inverterBrand} ${d.value.inverter.model}`, c: "" },
  { t: x.value.protection, s: `MCCB ${d.value.inverter.acBreaker}`, c: "" },
  { t: x.value.grid, s: x.value.metering, c: "grid" },
]);
// [label, value, whether the value reads left to right]
const description = computed<[string, string, boolean][]>(() => [
  [x.value.type, x.value.onGrid, false],
  [x.value.mountingLabel, mounting.value, false],
  [x.value.size, `${kwp.value} kWp (${x.value.target} ${d.value.targetKwp} kWp)`, false],
  ["PV modules", `${d.value.panels} × ${d.value.panelWp} Wp`, true],
  ["Inverter", `1 × ${d.value.inverter.model} (${d.value.inverter.kw} kW)`, true],
  [x.value.stringsBoxes, `${d.value.inverter.strings} / 1`, true],
  [x.value.battery, x.value.notIncluded, false],
]);
const warranty = computed(() => {
  const w = d.value.warranty;
  return [
    { n: w.systemMonths, u: x.value.months, t: x.value.warSystem },
    { n: w.panelPerformanceYears, u: x.value.years, t: x.value.warPanels(w.panelProductYears) },
    { n: w.structureYears, u: x.value.years, t: x.value.warStructure },
    { n: w.inverterYears, u: x.value.years, t: x.value.warInverter },
  ];
});
// the sun sits on the side away from the headline
const sunX = computed(() => (lang.value === "ar" ? 154 : 640));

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
  <div class="sq" :dir="lang === 'ar' ? 'rtl' : 'ltr'" :lang="lang">
    <!-- 1: cover -->
    <section class="sq-page cover">
      <div class="brand">
        <img src="/acropol-logo.png" alt="Acropol" />
        <div class="ref"><b>{{ x.preliminary }}</b><span><bdi dir="ltr">{{ refNo }} · {{ date }}</bdi></span></div>
      </div>
      <div class="hero">
        <svg viewBox="0 0 794 672" preserveAspectRatio="xMidYMax slice" xmlns="http://www.w3.org/2000/svg">
          <defs>
            <linearGradient id="sq-cell" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#1668A8" /><stop offset="1" stop-color="#0A3563" /></linearGradient>
          </defs>
          <g fill="none" stroke="#FFC24D">
            <circle :cx="sunX" cy="130" r="64" opacity=".55" /><circle :cx="sunX" cy="130" r="88" opacity=".3" /><circle :cx="sunX" cy="130" r="116" opacity=".14" />
          </g>
          <circle :cx="sunX" cy="130" r="44" fill="#FFC24D" />
          <g transform="translate(0 132)">
            <g v-for="(p, i) in panels" :key="i" :opacity="p.o">
              <path :d="p.face" fill="url(#sq-cell)" stroke="#7FD0F5" stroke-width="1" />
              <path :d="p.grid" fill="none" stroke="#7FD0F5" stroke-width=".5" opacity=".6" />
            </g>
          </g>
        </svg>
        <div class="head">
          <p>{{ x.system }}</p>
          <h1><bdi dir="ltr">{{ kwp }}<small>kWp</small></bdi></h1>
          <p class="sub">{{ x.coverSub(mounting) }}</p>
        </div>
      </div>
      <div class="for">
        <div><span>{{ x.preparedFor }}</span><b dir="auto">{{ d.clientName }}</b></div>
        <div><span>{{ x.project }}</span><b><bdi dir="ltr">{{ d.targetKwp }} kWp</bdi> {{ x.projectName }}</b></div>
        <div><span>{{ x.validUntil }}</span><b><bdi dir="ltr">{{ until }}</bdi></b></div>
      </div>
      <div v-if="d.agent" class="agent onCover">
        <div><span>{{ x.agent }}</span><b dir="auto">{{ d.agent.name }}</b></div>
        <div v-if="d.agent.phone"><span>{{ x.phone }}</span><b><bdi dir="ltr">{{ d.agent.phone }}</bdi></b></div>
        <div v-if="d.agent.email"><span>{{ x.email }}</span><b><bdi dir="ltr">{{ d.agent.email }}</bdi></b></div>
      </div>
      <div class="contact">{{ x.address }} · <bdi dir="ltr">{{ phone }}</bdi> · <bdi dir="ltr">www.acropol.com.eg</bdi></div>
    </section>

    <!-- 2: the company -->
    <section class="sq-page">
      <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>{{ x.offer }} <bdi dir="ltr">{{ refNo }}</bdi></b><span><bdi dir="ltr">{{ date }}</bdi></span></div></header>
      <div class="title"><i>01</i><h2>{{ x.why }}</h2></div>
      <div class="content">
        <p class="lead">{{ x.about }}</p>
        <div class="kpis">
          <div><b>2006</b><span>{{ x.founded }}</span></div>
          <div><b>9+</b><span>{{ x.countriesKpi }}</span></div>
          <div><b>6,000+</b><span>{{ x.heaters }}</span></div>
          <div><b>17,000+</b><span>{{ x.collectors }}</span></div>
        </div>
        <h3><em />{{ x.projects }}</h3>
        <figure class="shot"><img src="/offer/aswan-100kwp.jpg" alt="" /><figcaption><b><bdi dir="ltr">100 kWp</bdi></b> On-Grid · {{ x.aswan }}</figcaption></figure>
        <div class="shots">
          <figure class="shot"><img src="/offer/pgesco-10kwp.jpg" alt="" /><figcaption><b><bdi dir="ltr">10 kWp</bdi></b> On-Grid · PGESCo</figcaption></figure>
          <figure class="shot"><img src="/offer/farm-10kwp.jpg" alt="" /><figcaption><b><bdi dir="ltr">10 kWp</bdi></b> On-Grid · {{ x.olive }}</figcaption></figure>
        </div>
        <p class="note">{{ x.also }} <bdi dir="ltr">{{ MAINTENANCE_PHONES.join(" · ") }}</bdi>.</p>
      </div>
      <footer><span dir="ltr">{{ phone }}</span><span dir="ltr">info@acropol.com.eg</span><span dir="ltr">www.acropol.com.eg</span><span class="pg" dir="ltr">2 / {{ pages }}</span></footer>
    </section>

    <!-- 3: clients -->
    <OfferClientsPage :ref-no="refNo" :date="date" :lang="lang" no="02" :page="3" :pages="pages" />

    <!-- 4: the system -->
    <section class="sq-page">
      <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>{{ x.offer }} <bdi dir="ltr">{{ refNo }}</bdi></b><span><bdi dir="ltr">{{ date }}</bdi></span></div></header>
      <div class="title"><i>03</i><h2>{{ x.glance }}</h2></div>
      <div class="content">
        <p class="lead">{{ x.intro }}</p>
        <div class="kpis">
          <div><b>{{ kwp }}</b><span>{{ x.installed }}</span></div>
          <div><b>{{ d.panels }}</b><span>{{ x.modulesKpi }} · <bdi dir="ltr">{{ d.panelWp }} Wp</bdi></span></div>
          <div><b>{{ d.inverter.kw }}</b><span>{{ x.inverterKpi }}</span></div>
          <div><b>{{ solarDcAc(kwp, d.inverter.kw) }}</b><span>{{ x.ratio }}</span></div>
        </div>
        <h3><em />{{ x.how }}</h3>
        <div class="flow">
          <template v-for="(n, i) in flow" :key="n.t">
            <span v-if="i" class="arrow" />
            <div class="node" :class="n.c"><b>{{ n.t }}</b><span><bdi>{{ n.s }}</bdi></span></div>
          </template>
        </div>
        <h3><em />{{ x.description }}</h3>
        <table class="kv">
          <thead><tr><th>{{ x.item }}</th><th>{{ x.detail }}</th></tr></thead>
          <tbody><tr v-for="r in description" :key="r[0]"><td>{{ r[0] }}</td><td><bdi :dir="r[2] ? 'ltr' : undefined">{{ r[1] }}</bdi></td></tr></tbody>
        </table>
      </div>
      <footer><span dir="ltr">{{ phone }}</span><span dir="ltr">info@acropol.com.eg</span><span dir="ltr">www.acropol.com.eg</span><span class="pg" dir="ltr">4 / {{ pages }}</span></footer>
    </section>

    <!-- 5: bill of quantities -->
    <section class="sq-page">
      <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>{{ x.offer }} <bdi dir="ltr">{{ refNo }}</bdi></b><span><bdi dir="ltr">{{ date }}</bdi></span></div></header>
      <div class="title"><i>04</i><h2>{{ x.boq }}</h2></div>
      <div class="content">
        <table class="boq" :class="{ dense: d.boq.length > 12 }">
          <thead><tr><th>{{ x.component }}</th><th>{{ x.brand }}</th><th>{{ x.spec }}</th><th>{{ x.qty }}</th><th>{{ x.origin }}</th><th>{{ x.warranty }}</th></tr></thead>
          <tbody>
            <tr v-for="r in d.boq" :key="r.key"><td><bdi>{{ r.component }}</bdi></td><td><bdi>{{ r.brand }}</bdi></td><td><bdi>{{ r.spec }}</bdi></td><td><bdi>{{ r.qty ?? 0 }} {{ value(r.unit) }}</bdi></td><td>{{ value(r.origin) }}</td><td>{{ value(r.warranty) }}</td></tr>
          </tbody>
        </table>
      </div>
      <footer><span dir="ltr">{{ phone }}</span><span dir="ltr">info@acropol.com.eg</span><span dir="ltr">www.acropol.com.eg</span><span class="pg" dir="ltr">5 / {{ pages }}</span></footer>
    </section>

    <!-- 6: scope and warranty -->
    <section class="sq-page">
      <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>{{ x.offer }} <bdi dir="ltr">{{ refNo }}</bdi></b><span><bdi dir="ltr">{{ date }}</bdi></span></div></header>
      <div class="title"><i>05</i><h2>{{ x.scopeTitle }}</h2></div>
      <div class="content">
        <table class="scope">
          <thead><tr><th>{{ x.work }}</th><th>{{ x.desc }}</th><th>{{ x.included }}</th></tr></thead>
          <tbody>
            <tr v-for="w in d.scope" :key="w.work"><td><b dir="auto">{{ usual(w.work) }}</b></td><td><bdi>{{ usual(w.description) }}</bdi></td><td><span :class="w.included ? 'yes' : 'no'">{{ w.included ? x.yes : x.no }}</span></td></tr>
          </tbody>
        </table>
        <h3><em />{{ x.basis }}</h3>
        <ul class="two">
          <li v-for="b in d.designBasis" :key="b">{{ solarBasisLine(b, lang) }}</li>
        </ul>
        <h3><em />{{ x.warranty }}</h3>
        <div class="war">
          <div v-for="w in warranty" :key="w.t"><b>{{ w.n }}<small>{{ w.u }}</small></b><span>{{ w.t }}</span></div>
        </div>
      </div>
      <footer><span dir="ltr">{{ phone }}</span><span dir="ltr">info@acropol.com.eg</span><span dir="ltr">www.acropol.com.eg</span><span class="pg" dir="ltr">6 / {{ pages }}</span></footer>
    </section>

    <!-- 7: price -->
    <section class="sq-page">
      <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>{{ x.offer }} <bdi dir="ltr">{{ refNo }}</bdi></b><span><bdi dir="ltr">{{ date }}</bdi></span></div></header>
      <div class="title"><i>06</i><h2>{{ x.investment }}</h2></div>
      <div class="content">
        <table class="fin">
          <thead><tr><th>#</th><th>{{ x.item }}</th><th>{{ x.desc }}</th><th>{{ x.qty }}</th></tr></thead>
          <tbody><tr v-for="(l, i) in lines" :key="i"><td>{{ i + 1 }}</td><td><bdi>{{ l.item }}</bdi></td><td><bdi>{{ l.description }}</bdi></td><td><bdi>{{ l.qty }} {{ l.unit }}</bdi></td></tr></tbody>
        </table>
        <div class="total"><div><span>{{ x.total }}</span><small>{{ d.vatIncluded ? x.withVat(d.vatPct ?? 14) : x.withoutVat }}</small></div><b>{{ money(d.total) }}<small>{{ x.egp }}</small></b></div>
        <h3><em />{{ x.payment }}</h3>
        <div class="pay">
          <div class="a"><b>{{ d.downPaymentPct }}%</b><span>{{ x.down }}</span><strong>{{ money(down) }} {{ x.egp }}</strong></div>
          <div v-if="d.downPaymentPct < 100" class="b"><b>{{ 100 - d.downPaymentPct }}%</b><span>{{ x.onSupply }}</span><strong>{{ money(Math.round((d.total - down) * 100) / 100) }} {{ x.egp }}</strong></div>
        </div>
        <p class="note">{{ x.validity(d.validityDays, date, until) }}</p>
      </div>
      <footer><span dir="ltr">{{ phone }}</span><span dir="ltr">info@acropol.com.eg</span><span dir="ltr">www.acropol.com.eg</span><span class="pg" dir="ltr">7 / {{ pages }}</span></footer>
    </section>

    <!-- savings and payback -->
    <section v-if="saved && d.savings" class="sq-page">
      <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>{{ x.offer }} <bdi dir="ltr">{{ refNo }}</bdi></b><span><bdi dir="ltr">{{ date }}</bdi></span></div></header>
      <div class="title"><i>07</i><h2>{{ x.savings }}</h2></div>
      <div class="content">
        <p class="lead">{{ x.basedOn(d.savings.basis, whole(d.savings.annual), d.savings.price) }}</p>
        <div class="kpis three">
          <div><b>{{ saved.payback != null ? saved.payback.toFixed(1) : "25+" }}</b><span>{{ x.payback }}</span></div>
          <div><b>{{ whole(saved.years[0]!.saving) }}</b><span>{{ x.firstYear }}</span></div>
          <div><b>{{ (saved.total / 1000000).toFixed(2) }}<small>{{ x.million }}</small></b><span>{{ x.over25 }}</span></div>
        </div>
        <h3><em />{{ x.chart }}</h3>
        <div class="chart">
          <div class="cost" :style="{ bottom: `${(d.total / barTop) * 100}%` }"><span>{{ x.systemPrice }} {{ whole(d.total) }} {{ x.egp }}</span></div>
          <i v-for="y in saved.years" :key="y.year" :class="{ paid: y.cumulative >= d.total }" :style="{ height: `${Math.max(0, (y.cumulative / barTop) * 100)}%` }" />
        </div>
        <div class="axis"><span v-for="y in saved.years" :key="y.year">{{ y.year }}</span></div>
        <table class="years">
          <thead><tr><th>{{ x.year }}</th><th>{{ x.production }}</th><th>{{ x.tariff }}</th><th>{{ x.saving }}</th><th>{{ x.saved }}</th></tr></thead>
          <tbody><tr v-for="y in milestones" :key="y.year"><td>{{ y.year }}</td><td>{{ whole(y.kwh) }}</td><td>{{ y.price.toFixed(2) }}</td><td>{{ whole(y.saving) }}</td><td>{{ whole(y.cumulative) }}</td></tr></tbody>
        </table>
        <p class="note">{{ x.estimates(whole(d.savings.yieldPerKwp), d.savings.degradeFirstPct, d.savings.degradePct, !!d.vatIncluded) }}</p>
      </div>
      <footer><span dir="ltr">{{ phone }}</span><span dir="ltr">info@acropol.com.eg</span><span dir="ltr">www.acropol.com.eg</span><span class="pg" dir="ltr">8 / {{ pages }}</span></footer>
    </section>

    <!-- last: conditions and acceptance -->
    <section class="sq-page">
      <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>{{ x.offer }} <bdi dir="ltr">{{ refNo }}</bdi></b><span><bdi dir="ltr">{{ date }}</bdi></span></div></header>
      <div class="title"><i>{{ saved ? "08" : "07" }}</i><h2>{{ x.conditions }}</h2></div>
      <div class="content">
        <p class="lead">{{ x.preliminaryNote }}</p>
        <div class="cols">
          <div class="box ok">
            <h4>{{ x.needed }}</h4>
            <ol><li v-for="(l, i) in d.prerequisites" :key="l"><i>{{ i + 1 }}.</i><span><bdi>{{ usual(l) }}</bdi></span></li></ol>
          </div>
          <div class="box out">
            <h4>{{ x.notIncluded }}</h4>
            <ol><li v-for="(l, i) in d.excludes" :key="l"><i>{{ i + 1 }}.</i><span><bdi>{{ usual(l) }}</bdi></span></li></ol>
          </div>
        </div>
        <template v-if="d.agent">
          <h3><em />{{ x.help }}</h3>
          <p class="help">{{ x.helpText }}</p>
          <div class="agent">
            <div><span>{{ x.agent }}</span><b dir="auto">{{ d.agent.name }}</b></div>
            <div v-if="d.agent.phone"><span>{{ x.phone }}</span><b><bdi dir="ltr">{{ d.agent.phone }}</bdi></b></div>
            <div v-if="d.agent.email"><span>{{ x.email }}</span><b><bdi dir="ltr">{{ d.agent.email }}</bdi></b></div>
          </div>
        </template>
        <h3><em />{{ x.acceptance }}</h3>
        <div class="sign">
          <div><b>{{ x.forClient }}</b><p>{{ x.name }}</p><p>{{ x.signature }}</p><p>{{ x.date }}</p></div>
          <div><b>{{ x.forUs }}</b><p>{{ x.name }}</p><p>{{ x.signature }}</p><p>{{ x.date }}</p></div>
        </div>
      </div>
      <footer><span dir="ltr">{{ phone }}</span><span dir="ltr">info@acropol.com.eg</span><span dir="ltr">www.acropol.com.eg</span><span class="pg" dir="ltr">{{ pages - 1 }} / {{ pages }}</span></footer>
    </section>

    <!-- the closing page -->
    <OfferClosingPage :lang="lang" />
  </div>
</template>

<style src="~/assets/css/offer-doc.css"></style>
