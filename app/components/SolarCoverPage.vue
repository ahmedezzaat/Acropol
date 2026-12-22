<script setup lang="ts">
// The cover page of a printed offer (the offer itself, and each file of a tender).
const props = defineProps<{ data: SolarOfferData; refNo: string; lang: SolarLang; label: string; head: string; validText?: string }>();
const d = computed(() => props.data);
const lang = computed(() => props.lang);
const x = computed(() => solarText(props.lang));
const kwp = computed(() => solarActualKwp(d.value.panels, d.value.panelWp));
const date = computed(() => formatDMY(d.value.date));
const until = computed(() => formatDMY(solarValidUntil(d.value.date, d.value.validityDays)));
const mounting = computed(() => (d.value.mounting === "ground" ? x.value.ground : x.value.roof));
const phone = "+2 0100 203 8000";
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
    <section class="sq-page cover">
      <div class="brand">
        <img src="/acropol-logo.png" alt="Acropol" />
        <div class="ref"><b>{{ label }}</b><span><bdi dir="ltr">{{ refNo }} · {{ date }}</bdi></span></div>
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
          <p>{{ head }}</p>
          <h1><bdi dir="ltr">{{ kwp }}<small>kWp</small></bdi></h1>
          <p class="sub">{{ x.coverSub(mounting) }}</p>
        </div>
      </div>
      <div class="for">
        <div><span>{{ x.preparedFor }}</span><b dir="auto">{{ d.clientName }}</b></div>
        <div><span>{{ x.project }}</span><b><bdi dir="ltr">{{ d.targetKwp }} kWp</bdi> {{ x.projectName }}</b></div>
        <div><span>{{ x.validUntil }}</span><b><bdi dir="ltr">{{ validText || until }}</bdi></b></div>
      </div>
      <div v-if="d.agent" class="agent onCover">
        <div><span>{{ x.agent }}</span><b dir="auto">{{ d.agent.name }}</b></div>
        <div v-if="d.agent.phone"><span>{{ x.phone }}</span><b><bdi dir="ltr">{{ d.agent.phone }}</bdi></b></div>
        <div v-if="d.agent.email"><span>{{ x.email }}</span><b><bdi dir="ltr">{{ d.agent.email }}</bdi></b></div>
      </div>
      <div class="contact">{{ x.address }} · <bdi dir="ltr">{{ phone }}</bdi> · <bdi dir="ltr">www.acropol.com.eg</bdi></div>
    </section>
</template>
