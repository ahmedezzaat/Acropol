<script setup lang="ts">
// The printed solar water heater offer: nine A4 pages in the same design as the station offers. English or Arabic.
const props = defineProps<{ data: HeaterOfferData; refNo: string; lang?: SolarLang }>();

const d = computed(() => props.data);
const lang = computed<SolarLang>(() => props.lang ?? d.value.lang ?? "ar");
const x = computed(() => solarText(lang.value)); // the words every offer shares
const h = computed(() => heaterText(lang.value));
const usual = (v: string) => heaterUsual(v, lang.value);
const date = computed(() => formatDMY(d.value.date));
const until = computed(() => formatDMY(solarValidUntil(d.value.date, d.value.validityDays)));
const money = (n: number) => Math.round(n).toLocaleString("en-US");
const phone = "+2 0100 203 8000";
const pages = 9;

const units = computed(() => d.value.items.reduce((s, i) => s + i.qty, 0));
const litres = computed(() => d.value.items.reduce((s, i) => s + i.qty * i.liters, 0));
const area = computed(() => d.value.items.reduce((s, i) => s + i.qty * i.collectors * i.area, 0));
const summary = computed(() => d.value.items.map((i) => `${i.qty} × ${i.liters} ${h.value.litres}`).join(" + "));
const warranty = computed(() => {
  const w = d.value.warranty;
  return [
    { n: w.collectorYears, u: h.value.years, t: h.value.warCollector },
    { n: w.tankYears, u: h.value.years, t: h.value.warTank },
    { n: w.partsYears, u: h.value.year, t: h.value.warParts },
    { n: w.maintenanceMonths, u: h.value.months, t: h.value.warMaintenance },
  ];
});
// the sun sits on the side away from the headline
const sunX = computed(() => (lang.value === "ar" ? 154 : 640));
// three heaters on the roof line of the cover: a tank over a tilted collector
const rigs = [
  { x: 40, y: 410, s: 0.8, o: 0.6 },
  { x: 500, y: 400, s: 0.9, o: 0.75 },
  { x: 220, y: 440, s: 1.25, o: 1 },
];
</script>

<template>
  <div class="sq" :dir="lang === 'ar' ? 'rtl' : 'ltr'" :lang="lang">
    <!-- 1: cover -->
    <section class="sq-page cover">
      <div class="brand">
        <img src="/acropol-logo.png" alt="Acropol" />
        <div class="ref"><b>{{ x.offer }}</b><span><bdi dir="ltr">{{ refNo }} · {{ date }}</bdi></span></div>
      </div>
      <div class="hero">
        <svg viewBox="0 0 794 672" preserveAspectRatio="xMidYMax slice" xmlns="http://www.w3.org/2000/svg">
          <g fill="none" stroke="#FFC24D">
            <circle :cx="sunX" cy="130" r="64" opacity=".55" /><circle :cx="sunX" cy="130" r="88" opacity=".3" /><circle :cx="sunX" cy="130" r="116" opacity=".14" />
          </g>
          <circle :cx="sunX" cy="130" r="44" fill="#FFC24D" />
          <g v-for="(r, i) in rigs" :key="i" :transform="`translate(${r.x} ${r.y}) scale(${r.s})`" :opacity="r.o">
            <path d="M70 62h190l-58 128H12z" fill="#0A3563" stroke="#7FD0F5" stroke-width="2" />
            <path d="M102 62l-58 128M134 62l-58 128M166 62l-58 128M198 62l-58 128M230 62l-58 128" stroke="#7FD0F5" stroke-width="1" opacity=".65" />
            <path d="M12 190v22M202 190l8 22M260 62l6 150" stroke="#B9C9DA" stroke-width="4" fill="none" />
            <rect x="48" y="12" width="236" height="56" rx="28" fill="#E9F1F8" />
            <path d="M76 12v56M256 12v56" stroke="#9FB4C9" stroke-width="2" />
            <text x="166" y="50" text-anchor="middle" font-size="34" font-weight="800" fill="#0A3563" letter-spacing="1">Dimas</text>
          </g>
          <path d="M0 672V640h794v32z" fill="#0b2e57" />
        </svg>
        <div class="head">
          <p>{{ h.system }}</p>
          <h1><bdi dir="ltr">{{ litres }}<small>{{ h.litres }}</small></bdi></h1>
          <p class="sub">{{ h.coverTag }}</p>
          <div class="made"><b dir="ltr">Dimas</b><span>{{ h.madeIn }}</span></div>
        </div>
      </div>
      <div class="for">
        <div><span>{{ x.preparedFor }}</span><b dir="auto">{{ d.clientName }}</b></div>
        <div><span>{{ x.project }}</span><b>{{ h.projectName }} <bdi>{{ summary }}</bdi></b></div>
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
        <h3><em />{{ h.photos }}</h3>
        <figure class="shot banner"><img src="/offer/heater/dimas.jpg" alt="Dimas solar water heater" /></figure>
        <h3><em />{{ h.numbers }}</h3>
        <div class="maker">
          <img src="/offer/heater/factory.jpg" alt="Dimas" />
          <div><p v-for="f in h.facts" :key="f[0]"><b dir="ltr">{{ f[0] }}</b><span>{{ f[1] }}</span></p></div>
        </div>
      </div>
      <footer><span dir="ltr">{{ phone }}</span><span dir="ltr">info@acropol.com.eg</span><span dir="ltr">www.acropol.com.eg</span><span class="pg" dir="ltr">2 / {{ pages }}</span></footer>
    </section>

    <!-- 3: clients -->
    <OfferClientsPage :ref-no="refNo" :date="date" :lang="lang" no="02" :page="3" :pages="pages" />

    <!-- 4: the system -->
    <section class="sq-page">
      <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>{{ x.offer }} <bdi dir="ltr">{{ refNo }}</bdi></b><span><bdi dir="ltr">{{ date }}</bdi></span></div></header>
      <div class="title"><i>03</i><h2>{{ h.glance }}</h2></div>
      <div class="content">
        <p class="lead">{{ h.intro }}</p>
        <div class="kpis">
          <div><b>{{ money(litres) }}</b><span>{{ h.capacity }}</span></div>
          <div><b>{{ units }}</b><span>{{ h.units }}</span></div>
          <div><b>{{ area }}</b><span>{{ h.collectorArea }}</span></div>
          <div><b>{{ d.warranty.collectorYears }}</b><span>{{ h.tankWarranty }}</span></div>
        </div>
        <h3><em />{{ h.how }}</h3>
        <div class="flow">
          <template v-for="(n, i) in h.flow" :key="i">
            <span v-if="i" class="arrow" />
            <div class="node" :class="{ sun: i === 0, grid: i === h.flow.length - 1 }"><b>{{ n[0] }}</b><span><bdi>{{ n[1] }}</bdi></span></div>
          </template>
        </div>
        <p class="note">{{ h.loop }}</p>
        <h3><em />{{ h.contents }}</h3>
        <table class="kv">
          <thead><tr><th>{{ h.item }}</th><th>{{ h.detail }}</th></tr></thead>
          <tbody><tr v-for="r in h.parts" :key="r[0]"><td>{{ r[0] }}</td><td>{{ r[1] }}</td></tr></tbody>
        </table>
        <h3><em />{{ h.certified }}</h3>
        <div class="certs">
          <div v-for="c in h.certs" :key="c.logo"><img :src="`/offer/heater/certs/${c.logo}.png`" :alt="c.name" /><b dir="ltr">{{ c.name }}</b><span>{{ c.note }}</span></div>
        </div>
      </div>
      <footer><span dir="ltr">{{ phone }}</span><span dir="ltr">info@acropol.com.eg</span><span dir="ltr">www.acropol.com.eg</span><span class="pg" dir="ltr">4 / {{ pages }}</span></footer>
    </section>

    <!-- 5: the tank -->
    <section class="sq-page">
      <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>{{ x.offer }} <bdi dir="ltr">{{ refNo }}</bdi></b><span><bdi dir="ltr">{{ date }}</bdi></span></div></header>
      <div class="title"><i>04</i><h2>{{ h.tankTitle }}</h2></div>
      <div class="content">
        <img class="diagram" src="/offer/heater/tank.jpg" alt="" />
        <ol class="specs"><li v-for="(l, i) in h.tank" :key="i"><i>{{ i + 1 }}</i><span><bdi>{{ l }}</bdi></span></li></ol>
      </div>
      <footer><span dir="ltr">{{ phone }}</span><span dir="ltr">info@acropol.com.eg</span><span dir="ltr">www.acropol.com.eg</span><span class="pg" dir="ltr">5 / {{ pages }}</span></footer>
    </section>

    <!-- 6: the collector -->
    <section class="sq-page">
      <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>{{ x.offer }} <bdi dir="ltr">{{ refNo }}</bdi></b><span><bdi dir="ltr">{{ date }}</bdi></span></div></header>
      <div class="title"><i>05</i><h2>{{ h.collectorTitle }}</h2></div>
      <div class="content">
        <img class="diagram tall" src="/offer/heater/collector.jpg" alt="" />
        <ol class="specs"><li v-for="(l, i) in h.collector" :key="i"><i>{{ i + 1 }}</i><span><bdi>{{ l }}</bdi></span></li></ol>
        <div class="spec-blocks">
          <div v-for="b in h.blocks" :key="b.title">
            <h4>{{ b.title }}</h4>
            <p v-for="(p, i) in b.points" :key="i"><bdi>{{ p }}</bdi></p>
          </div>
        </div>
      </div>
      <footer><span dir="ltr">{{ phone }}</span><span dir="ltr">info@acropol.com.eg</span><span dir="ltr">www.acropol.com.eg</span><span class="pg" dir="ltr">6 / {{ pages }}</span></footer>
    </section>

    <!-- 7: price -->
    <section class="sq-page">
      <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>{{ x.offer }} <bdi dir="ltr">{{ refNo }}</bdi></b><span><bdi dir="ltr">{{ date }}</bdi></span></div></header>
      <div class="title"><i>06</i><h2>{{ h.financial }}</h2></div>
      <div class="content">
        <table class="fin heat">
          <thead><tr><th>#</th><th>{{ h.desc }}</th><th>{{ h.qty }}</th><th>{{ h.unitPrice }}</th><th>{{ h.amount }}</th></tr></thead>
          <tbody>
            <tr v-for="(l, i) in d.items" :key="l.liters">
              <td>{{ i + 1 }}</td>
              <td><b><bdi>{{ h.heaterName(l.liters) }}</bdi></b><span><bdi>{{ h.heaterDesc(l.collectors, l.area) }}</bdi></span></td>
              <td>{{ l.qty }}</td><td>{{ money(l.price) }}</td><td>{{ money(l.price * l.qty) }}</td>
            </tr>
          </tbody>
        </table>
        <p class="note">{{ h.greek }}</p>
        <table v-if="d.discount" class="kv less">
          <tbody>
            <tr><td>{{ h.subtotal }}</td><td><bdi>{{ money(d.total + d.discount) }} {{ h.egp }}</bdi></td></tr>
            <tr><td>{{ h.discount }}</td><td><bdi dir="ltr">- {{ money(d.discount) }}</bdi> {{ h.egp }}</td></tr>
          </tbody>
        </table>
        <div class="total"><div><span>{{ d.discount ? h.afterDiscount : h.total }}</span><small>{{ d.vatIncluded ? h.withVat : h.withoutVat }}</small></div><b>{{ money(d.total) }}<small>{{ h.egp }}</small></b></div>
        <p class="covered">{{ h.warrantyLine(d.warranty.collectorYears, d.warranty.tankYears) }}</p>
        <h3><em />{{ h.payment }}</h3>
        <div class="pay">
          <div v-for="(p, i) in d.payments" :key="i" :class="i ? 'b' : 'a'"><b>{{ p.pct }}%</b><span>{{ usual(p.label) }}</span><strong>{{ money((d.total * p.pct) / 100) }} {{ h.egp }}</strong></div>
        </div>
        <template v-if="d.delivery">
          <h3><em />{{ h.delivery }}</h3>
          <p><bdi>{{ usual(d.delivery) }}</bdi></p>
        </template>
        <p class="note">{{ h.validity(d.validityDays, date, until) }}</p>
        <figure class="whole"><img src="/offer/heater/system.jpg" alt="Dimas" /><figcaption>{{ h.illustration }}</figcaption></figure>
      </div>
      <footer><span dir="ltr">{{ phone }}</span><span dir="ltr">info@acropol.com.eg</span><span dir="ltr">www.acropol.com.eg</span><span class="pg" dir="ltr">7 / {{ pages }}</span></footer>
    </section>

    <!-- 8: warranty, conditions and acceptance -->
    <section class="sq-page">
      <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>{{ x.offer }} <bdi dir="ltr">{{ refNo }}</bdi></b><span><bdi dir="ltr">{{ date }}</bdi></span></div></header>
      <div class="title"><i>07</i><h2>{{ h.terms }}</h2></div>
      <div class="content">
        <h3><em />{{ h.warranty }}</h3>
        <div class="kpis">
          <div v-for="w in warranty" :key="w.t"><b>{{ w.n }}<small>{{ w.u }}</small></b><span>{{ w.t }}</span></div>
        </div>
        <div v-if="d.excludes.length" class="box out wide">
          <h4>{{ h.notIncluded }}</h4>
          <ol><li v-for="(l, i) in d.excludes" :key="i"><i>{{ i + 1 }}.</i><span><bdi>{{ usual(l) }}</bdi></span></li></ol>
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
      <footer><span dir="ltr">{{ phone }}</span><span dir="ltr">info@acropol.com.eg</span><span dir="ltr">www.acropol.com.eg</span><span class="pg" dir="ltr">8 / {{ pages }}</span></footer>
    </section>

    <!-- 9: the closing page -->
    <OfferClosingPage :lang="lang" />
  </div>
</template>

<style src="~/assets/css/offer-doc.css"></style>
<style>
.sq {
  & .diagram { display: block; width: auto; height: auto; max-width: 140mm; max-height: 78mm; margin: 0 auto 5mm; border-radius: 3mm; }
  & .made { display: inline-flex; align-items: baseline; gap: 3mm; margin-top: 7mm; padding: 2mm 5mm; border: 0.5mm solid #ffc24d; border-radius: 3mm; color: #fff; }
  & .made b { font-size: 24pt; font-weight: 800; color: #ffc24d; letter-spacing: 0.3mm; }
  & .made span { font-size: 11pt; font-weight: 600; color: #cbe6fa; }
  & .diagram.tall { max-height: 95mm; }
  & .specs { list-style: none; font-size: 9pt; }
  & .specs li { display: flex; gap: 2.5mm; margin-bottom: 1.6mm; }
  & .specs li i { flex: none; width: 5.5mm; height: 5.5mm; border-radius: 50%; background: #0b2e57; color: #fff; font-style: normal; font-size: 8pt; font-weight: 700; text-align: center; line-height: 5.2mm; }
  & .spec-blocks { display: grid; grid-template-columns: 1fr 1fr; gap: 3mm; margin-top: 3mm; }
  & .spec-blocks > div { background: #f6f9fc; border-radius: 2.5mm; padding: 3mm 4mm; font-size: 8.5pt; }
  & .spec-blocks h4 { color: #0b2e57; font-weight: 700; margin-bottom: 1mm; }
  & .fin.heat td:nth-child(2) span { display: block; font-size: 8.5pt; color: #6b7a8f; }
  & .box.wide { margin-top: 2mm; }
  & .kv.less { margin-top: 4mm; }
  & .covered { margin-top: 2mm; font-size: 10pt; font-weight: 700; color: #0b2e57; }
  & figure.whole { margin-top: 1mm; text-align: center; }
  & figure.whole img { display: block; width: auto; height: auto; max-height: 30mm; margin: 0 auto; }
  & figure.whole figcaption { font-size: 7.5pt; color: #6b7a8f; }
  & figure.shot.banner img { width: 88%; margin: 0 auto; }
  & .maker { display: grid; grid-template-columns: 3fr 2fr; gap: 3mm; align-items: stretch; }
  & .maker img { display: block; width: 100%; height: 100%; object-fit: cover; border-radius: 2.5mm; }
  & .maker > div { display: grid; grid-template-columns: 1fr 1fr; gap: 2mm; }
  & .maker p { background: #f6f9fc; border-radius: 2.5mm; padding: 2mm 1mm; text-align: center; }
  & .maker b { display: block; font-size: 13pt; font-weight: 800; color: #0b2e57; }
  & .maker span { display: block; font-size: 7.5pt; color: #6b7a8f; }
  & .certs { display: grid; grid-template-columns: repeat(5, 1fr); gap: 2.5mm; }
  & .certs > div { border: 0.3mm solid #dbe3ee; border-radius: 2.5mm; padding: 2.5mm 1mm; text-align: center; }
  & .certs img { display: block; width: 17mm; height: 17mm; object-fit: contain; margin: 0 auto 1mm; }
  & .certs b { display: block; font-size: 9pt; font-weight: 800; color: #0b2e57; white-space: nowrap; }
  & .certs span { display: block; margin-top: 0.5mm; font-size: 7.5pt; color: #6b7a8f; }
}
</style>
