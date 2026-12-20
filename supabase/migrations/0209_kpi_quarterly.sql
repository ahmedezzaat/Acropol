-- The KPIs are quarterly: a count target is now the target for a whole quarter (the page shows
-- daily / weekly / monthly averages of it when asked). Rates and the first-contact speed are unchanged.
--   calls per day (60)        -> calls in the quarter  = 60 x 78 working days
--   hand-overs per week (8)   -> hand-overs in the quarter = 8 x 13 weeks
-- personal targets already typed are scaled the same way, then the keys are renamed.
update public.kpi_user_targets set value = value * 78 where key = 'tele_calls_per_day';
update public.kpi_user_targets set value = value * 13 where key = 'tele_handoffs_per_week';
update public.kpi_targets set value = value * 78, updated_at = now() where key = 'tele_calls_per_day' and value is not null;
update public.kpi_targets set value = value * 13, updated_at = now() where key = 'tele_handoffs_per_week' and value is not null;
update public.kpi_targets set key = 'tele_calls' where key = 'tele_calls_per_day';
update public.kpi_targets set key = 'tele_handoffs' where key = 'tele_handoffs_per_week';
