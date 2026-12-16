<script setup lang="ts">
// The last page of a printed offer.
const props = defineProps<{ lang: SolarLang }>();
const x = computed(() => solarText(props.lang));
const phone = "+2 0100 203 8000";
</script>

<template>
  <section class="sq-page bye">
    <div class="mark"><img src="/acropol-logo.png" alt="Acropol" /></div>
    <h2>{{ x.thanks }}</h2>
    <p class="lead">{{ x.forward }}</p>
    <p class="motto">{{ x.motto }}</p>
    <div class="reach">
      <div><span>{{ x.sales }}</span><b><bdi dir="ltr">{{ phone }}</bdi></b></div>
      <div><span>{{ x.maintenance }}</span><b v-for="n in MAINTENANCE_PHONES" :key="n"><bdi dir="ltr">{{ n }}</bdi></b></div>
      <div><span>{{ x.email }}</span><b><bdi dir="ltr">info@acropol.com.eg</bdi></b></div>
      <div><span>{{ x.website }}</span><b><bdi dir="ltr">www.acropol.com.eg</bdi></b></div>
    </div>
    <div class="place"><bdi dir="ltr">{{ x.company }}</bdi> · {{ x.address }}{{ lang === 'ar' ? '،' : ',' }} {{ x.egypt }}</div>
  </section>
</template>
