// Which kinds of price offer this person may make. Off-grid and hybrid have their permission already, but no form yet.
export const OFFER_CREATE_ACTIONS = ["create_on_grid", "create_water_heater"];
export function useOfferTypes() {
  const { t } = useI18n();
  const { hasPermission } = usePermissions();
  const canMake = (type: string) => hasPermission("crm_offers", `create_${type}`);
  const canMakeAny = computed(() => OFFER_CREATE_ACTIONS.some((a) => hasPermission("crm_offers", a)));
  const typeItems = computed(() =>
    [
      { label: "On-Grid Solar PV", value: "on_grid" },
      { label: t("offers.heater.name"), value: "water_heater" },
    ].filter((x) => canMake(x.value)),
  );
  return { canMake, canMakeAny, typeItems };
}
