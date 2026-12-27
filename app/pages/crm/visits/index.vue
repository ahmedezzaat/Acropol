<script setup lang="ts">
// Field visits now live in the Leave page (a tab). Old links and notifications still arrive here.
definePageMeta({ layout: "dashboard", crmPermission: { module: "crm_visits" } });
const route = useRoute();
await navigateTo({ path: "/leave", query: { ...route.query, tab: "visits" } }, { replace: true });
</script>

<template><div /></template>
