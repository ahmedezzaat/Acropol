<script setup lang="ts">
// The "clients who trust us" page of a printed offer.
const props = defineProps<{ refNo: string; date: string; lang: SolarLang; no: string; page: number; pages: number }>();
const x = computed(() => solarText(props.lang));
const phone = "+2 0100 203 8000";
const countries = ["eg", "sudan", "libya", "morocco", "saudi", "oman", "lebanon", "gaza", "ireland"] as const;
</script>

<template>
  <section class="sq-page">
    <header class="top"><img src="/acropol-logo.png" alt="" /><div class="ref"><b>{{ x.offer }} <bdi dir="ltr">{{ refNo }}</bdi></b><span><bdi dir="ltr">{{ date }}</bdi></span></div></header>
    <div class="title"><i>{{ no }}</i><h2>{{ x.clients }}</h2></div>
    <div class="content">
      <h3><em />{{ x.hotels }}</h3>
      <img class="logos" src="/offer/clients-hotels.jpg" alt="" />
      <h3><em />{{ x.business }}</h3>
      <img class="logos" src="/offer/clients-business.jpg" alt="" />
      <h3><em />{{ x.where }}</h3>
      <div class="lands">
        <div v-for="c in countries" :key="c"><img v-if="c !== 'eg'" :src="`/offer/flags/${c}.jpg`" alt="" /><i v-else class="eg" /><span>{{ x.countries[c] }}</span></div>
      </div>
    </div>
    <footer><span dir="ltr">{{ phone }}</span><span dir="ltr">info@acropol.com.eg</span><span dir="ltr">www.acropol.com.eg</span><span class="pg" dir="ltr">{{ page }} / {{ pages }}</span></footer>
  </section>
</template>
