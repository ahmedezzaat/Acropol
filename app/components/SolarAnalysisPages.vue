<script setup lang="ts">
// The two optional pages: yearly savings, payback and the net position year by year. Used by the offer and by the tender's financial file.
const props = defineProps<{ data: SolarOfferData; refNo: string; lang: SolarLang; no?: string; page: number; total: number }>();
const d = computed(() => props.data);
const lang = computed(() => props.lang);
const x = computed(() => solarText(props.lang));
const date = computed(() => formatDMY(d.value.date));
const phone = "+2 0100 203 8000";
const money = (n: number) => new Intl.NumberFormat("en-US", { maximumFractionDigits: 2 }).format(n);
const whole = (n: number) => Math.round(n).toLocaleString("en-US");
// the optional savings, payback and investment pages (two)
const an = computed(() => (d.value.analysis ? solarAnalysis(d.value.analysis, d.value.total) : null));
const anFirst = computed(() => an.value?.rows.slice(0, 8) ?? []);
const anRest = computed(() => an.value?.rows.slice(8) ?? []);
const anPayback = computed(() => {
  const a = an.value;
  if (!a) return "";
  if (a.payback === null) return x.value.an.moreThan(40);
  const y = a.paybackYears;
  const m = a.paybackMonths;
  return (y ? x.value.an.years(y) : "") + (y && m ? x.value.an.and : "") + (m ? x.value.an.months(m) : "") || x.value.an.lessThanMonth;
});
const sign = (n: number) => (n < 0 ? "-" : "") + whole(Math.abs(n));
// the bars of the net position: the zero line sits where the negatives end
const bars = computed(() => {
  const rows = an.value?.rows ?? [];
  const lo = Math.min(0, ...rows.map((r) => r.net));
  const hi = Math.max(0, ...rows.map((r) => r.net));
  const span = hi - lo || 1;
  const W = 660;
  const H = 250;
  const top = 18;
  const bottom = 26;
  const ih = H - top - bottom;
  const y = (v: number) => top + ih * (1 - (v - lo) / span);
  const bw = (W - 70) / (rows.length || 1);
  return {
    W, H, zero: y(0),
    items: rows.map((r, i) => ({ x: 62 + i * bw + bw * 0.18, w: bw * 0.64, y: Math.min(y(r.net), y(0)), h: Math.max(1, Math.abs(y(r.net) - y(0))), neg: r.net < 0, label: r.fy.replace(/^\d\d(\d\d)\/\d\d(\d\d)$/, "$1/$2"), cx: 62 + i * bw + bw / 2, value: `${Math.round(r.net / 1000)}k`, ty: r.net >= 0 ? y(r.net) - 3 : y(r.net) + 11 })),
    ticks: [lo, lo + span / 2, hi].map((v) => ({ v: Math.round(v), y: y(v) })),
  };
});
</script>

<template>
    <template v-if="an && d.analysis">
      <section class="sq-page">
        <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>{{ x.offer }} <bdi dir="ltr">{{ refNo }}</bdi></b><span><bdi dir="ltr">{{ date }}</bdi></span></div></header>
        <div class="title"><i v-if="no">{{ no }}</i><h2>{{ x.an.title }}</h2></div>
        <div class="content">
          <table class="an kv">
            <thead><tr><th colspan="2">{{ x.an.inputs }}</th></tr></thead>
            <tbody>
              <tr><td>{{ x.an.monthlyKwh }}</td><td dir="ltr">{{ money(d.analysis.monthlyKwh) }}</td></tr>
              <tr><td>{{ x.an.tariff }}</td><td dir="ltr">{{ d.analysis.tariff.toFixed(2) }}</td></tr>
              <tr><td>{{ x.an.escalation }}</td><td dir="ltr">{{ d.analysis.escalationPct }}%</td></tr>
              <tr><td>{{ x.an.price }}</td><td dir="ltr">{{ whole(d.total) }}</td></tr>
              <tr><td>{{ x.an.startYear }}</td><td dir="ltr">{{ d.analysis.startYear }}</td></tr>
              <tr v-if="d.analysis.degradationPct > 0"><td>{{ x.an.degradation }}</td><td dir="ltr">{{ d.analysis.degradationPct }}%</td></tr>
            </tbody>
          </table>
          <table class="an kv">
            <thead><tr><th colspan="2">{{ x.an.results }}</th></tr></thead>
            <tbody>
              <tr><td>{{ x.an.monthlySaving }}</td><td dir="ltr">{{ money(an.monthlySaving) }}</td></tr>
              <tr><td>{{ x.an.firstYear }}</td><td dir="ltr">{{ whole(an.firstYear) }}</td></tr>
              <tr><td>{{ x.an.paybackYears }}</td><td dir="ltr">{{ an.payback === null ? "—" : an.payback.toFixed(3) }}</td></tr>
              <tr><td>{{ x.an.paybackPeriod }}</td><td>{{ anPayback }}</td></tr>
              <tr><td>{{ x.an.total(an.rows.length) }}</td><td dir="ltr">{{ whole(an.totalSaving) }}</td></tr>
              <tr><td>{{ x.an.net }}</td><td dir="ltr">{{ sign(an.netGain) }}</td></tr>
              <tr v-if="an.irr !== null"><td>{{ x.an.irr }}</td><td dir="ltr">{{ (an.irr * 100).toFixed(1) }}%</td></tr>
            </tbody>
          </table>
          <h3><em />{{ x.an.kv }}</h3>
          <table class="an yr">
            <thead><tr><th>{{ x.an.fy }}</th><th>{{ lang === "ar" ? "ترتيب السنة" : "Year" }}</th><th>{{ x.an.expTariff }}</th><th>{{ x.an.yearSaving }}</th><th>{{ x.an.cum }}</th><th>{{ x.an.netPos }}</th></tr></thead>
            <tbody>
              <tr v-for="r in anFirst" :key="r.n"><td dir="ltr">{{ r.fy }}</td><td>{{ x.an.order(r.n) }}</td><td dir="ltr">{{ r.tariff.toFixed(2) }}</td><td dir="ltr">{{ whole(r.saving) }}</td><td dir="ltr">{{ whole(r.cumulative) }}</td><td dir="ltr" :class="r.net >= 0 ? 'pos' : 'neg'">{{ sign(r.net) }}</td></tr>
            </tbody>
          </table>
        </div>
        <footer><span dir="ltr">{{ phone }}</span><span dir="ltr">info@acropol.com.eg</span><span dir="ltr">www.acropol.com.eg</span><span class="pg" dir="ltr">{{ page }} / {{ total }}</span></footer>
      </section>

      <section class="sq-page">
        <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>{{ x.offer }} <bdi dir="ltr">{{ refNo }}</bdi></b><span><bdi dir="ltr">{{ date }}</bdi></span></div></header>
        <div class="content">
          <table v-if="anRest.length" class="an yr">
            <thead><tr><th>{{ x.an.fy }}</th><th>{{ lang === "ar" ? "ترتيب السنة" : "Year" }}</th><th>{{ x.an.expTariff }}</th><th>{{ x.an.yearSaving }}</th><th>{{ x.an.cum }}</th><th>{{ x.an.netPos }}</th></tr></thead>
            <tbody>
              <tr v-for="r in anRest" :key="r.n"><td dir="ltr">{{ r.fy }}</td><td>{{ x.an.order(r.n) }}</td><td dir="ltr">{{ r.tariff.toFixed(2) }}</td><td dir="ltr">{{ whole(r.saving) }}</td><td dir="ltr">{{ whole(r.cumulative) }}</td><td dir="ltr" :class="r.net >= 0 ? 'pos' : 'neg'">{{ sign(r.net) }}</td></tr>
            </tbody>
          </table>
          <h3><em />{{ x.an.chart }}</h3>
          <svg :viewBox="`0 0 ${bars.W} ${bars.H}`" class="anchart" direction="ltr">
            <g v-for="t in bars.ticks" :key="t.v"><line :x1="56" :x2="bars.W - 6" :y1="t.y" :y2="t.y" stroke="#e3eaf5" /><text :x="52" :y="t.y + 3" text-anchor="end" font-size="9" fill="#4f6f9f">{{ t.v.toLocaleString("en-US") }}</text></g>
            <line :x1="56" :x2="bars.W - 6" :y1="bars.zero" :y2="bars.zero" stroke="#5b6b86" stroke-width="1.2" />
            <g v-for="(b, i) in bars.items" :key="i">
              <rect :x="b.x" :y="b.y" :width="b.w" :height="b.h" rx="1.5" :fill="b.neg ? '#d9534f' : '#1f4d8f'" />
              <text :x="b.cx" :y="b.ty" text-anchor="middle" font-size="8" :fill="b.neg ? '#b03a2e' : '#1f4d8f'">{{ b.value }}</text>
              <text :x="b.cx" :y="bars.H - 8" text-anchor="middle" font-size="9" fill="#4f6f9f">{{ b.label }}</text>
            </g>
          </svg>
          <p class="note">{{ x.an.note(!!d.vatIncluded) }}</p>
        </div>
        <footer><span dir="ltr">{{ phone }}</span><span dir="ltr">info@acropol.com.eg</span><span dir="ltr">www.acropol.com.eg</span><span class="pg" dir="ltr">{{ page + 1 }} / {{ total }}</span></footer>
      </section>
    </template>
</template>
