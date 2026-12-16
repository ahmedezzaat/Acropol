-- Prices from more suppliers (Alhoda and Egypta Group, November 2026 lists), Huawei and MUST products, Agrisolar's
-- prices after its discount, and the cheapest price of each product made the one offers use. All include VAT.

-- products added from a list are offered in the choices but never picked by themselves
alter table public.pricing_components add column auto_pick boolean not null default true;

insert into public.suppliers (name) values ('Alhoda'), ('Egypta Group') on conflict (name) do nothing;

insert into public.pricing_components (slot, categories, brand, model, spec, unit, origin, warranty, kw, min_kwp, max_kwp, markup_pct, auto_pick) values
  ('inverter', '{on_grid}', 'Huawei', 'SUN2000-3KTL-M1', 'On-grid 3 kW, 3 phase', 'pc', 'China', '', 3.0, null, 3.0, null, false),
  ('inverter', '{on_grid}', 'Huawei', 'SUN2000-4KTL-M1', 'On-grid 4 kW, 3 phase', 'pc', 'China', '', 4.0, 3.01, 4.0, null, false),
  ('inverter', '{on_grid}', 'Huawei', 'SUN2000-5KTL-M1', 'On-grid 5 kW, 3 phase', 'pc', 'China', '', 5.0, 4.01, 5.0, null, false),
  ('inverter', '{on_grid}', 'Huawei', 'SUN2000-6KTL-M1', 'On-grid 6 kW, 3 phase', 'pc', 'China', '', 6.0, 5.01, 6.0, null, false),
  ('inverter', '{on_grid}', 'Huawei', 'SUN2000-8KTL-M1', 'On-grid 8 kW, 3 phase', 'pc', 'China', '', 8.0, 6.01, 8.0, null, false),
  ('inverter', '{on_grid}', 'Huawei', 'SUN2000-10KTL-M1', 'On-grid 10 kW, 3 phase', 'pc', 'China', '', 10.0, 8.01, 10.0, null, false),
  ('inverter', '{on_grid}', 'Huawei', 'SUN2000-12KTL-M5', 'On-grid 12 kW, 3 phase', 'pc', 'China', '', 12.0, 10.01, 12.0, null, false),
  ('inverter', '{on_grid}', 'Huawei', 'SUN2000-15KTL-M5', 'On-grid 15 kW, 3 phase', 'pc', 'China', '', 15.0, 12.01, 15.0, null, false),
  ('inverter', '{on_grid}', 'Huawei', 'SUN2000-17KTL-M2', 'On-grid 17 kW, 3 phase', 'pc', 'China', '', 17.0, 15.01, 17.0, null, false),
  ('inverter', '{on_grid}', 'Huawei', 'SUN2000-20KTL-M5', 'On-grid 20 kW, 3 phase', 'pc', 'China', '', 20.0, 17.01, 20.0, null, false),
  ('inverter', '{on_grid}', 'Huawei', 'SUN2000-25KTL-M5', 'On-grid 25 kW, 3 phase', 'pc', 'China', '', 25.0, 20.01, 25.0, null, false),
  ('inverter', '{on_grid}', 'Huawei', 'SUN2000-30KTL-M3', 'On-grid 30 kW, 3 phase', 'pc', 'China', '', 30.0, 25.01, 30.0, null, false),
  ('inverter', '{on_grid}', 'Huawei', 'SUN2000-36KTL-M3', 'On-grid 36 kW, 3 phase', 'pc', 'China', '', 36.0, 30.01, 36.0, null, false),
  ('inverter', '{on_grid}', 'Huawei', 'SUN2000-40KTL-M3', 'On-grid 40 kW, 3 phase', 'pc', 'China', '', 40.0, 36.01, 40.0, null, false),
  ('inverter', '{on_grid}', 'Huawei', 'SUN2000-50KTL-M3', 'On-grid 50 kW, 3 phase', 'pc', 'China', '', 50.0, 40.01, 50.0, null, false),
  ('inverter', '{on_grid}', 'Huawei', 'SUN2000-60KTL-MO', 'On-grid 60 kW, 3 phase', 'pc', 'China', '', 60.0, 50.01, 60.0, null, false),
  ('inverter', '{on_grid}', 'Huawei', 'SUN2000-100KTL-M2', 'On-grid 100 kW, 3 phase', 'pc', 'China', '', 100.0, 60.01, 100.0, null, false),
  ('inverter', '{on_grid}', 'Huawei', 'SUN2000-115KTL-M2', 'On-grid 115 kW, 3 phase', 'pc', 'China', '', 115.0, 100.01, 115.0, null, false),
  ('inverter', '{on_grid}', 'Huawei', 'SUN2000-150KTL-MG0', 'On-grid 150 kW, 3 phase', 'pc', 'China', '', 150.0, 115.01, 150.0, null, false),
  ('inverter', '{hybrid}', 'MUST', 'PH11-6.5KL3-EU', 'Hybrid 6.5 kW, 3 phase 380 V, IP66', 'pc', '', '', 6.5, null, null, null, false),
  ('inverter', '{hybrid}', 'MUST', 'PH11-10KL3-EU', 'Hybrid 10 kW, 3 phase 380 V, IP66', 'pc', '', '', 10.0, null, null, null, false),
  ('inverter', '{hybrid}', 'MUST', 'PH11-12KL3-EU', 'Hybrid 12 kW, 3 phase 380 V, IP66', 'pc', '', '', 12.0, null, null, null, false),
  ('inverter', '{hybrid}', 'MUST', 'PH11-15KL3-EU', 'Hybrid 15 kW, 3 phase 380 V, IP66', 'pc', '', '', 15.0, null, null, null, false),
  ('inverter', '{hybrid}', 'MUST', 'PH11-16KL3-EU', 'Hybrid 16 kW, 3 phase 380 V, IP66', 'pc', '', '', 16.0, null, null, null, false),
  ('inverter', '{hybrid}', 'MUST', 'PH11-8KL1-EU', 'Hybrid 8 kW, single phase 220 V, IP66', 'pc', '', '', 8.0, null, null, null, false),
  ('inverter', '{hybrid}', 'MUST', 'PH11-10KL1-EU', 'Hybrid 10 kW, single phase 220 V, IP66', 'pc', '', '', 10.0, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV18-1612 ECO', 'Off-grid 1.6 kW, 12V, 80A MPPT', 'pc', '', '', 1.6, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV18-2012 ECO', 'Off-grid 2 kW, 12V, 80A MPPT', 'pc', '', '', 2.0, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV18-3624 ECO', 'Off-grid 3.6 kW, 24V, 100A MPPT', 'pc', '', '', 3.6, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV18-5548 ECO', 'Off-grid 5.5 kW, 48V, 100A MPPT', 'pc', '', '', 5.5, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV18-6048 ECO', 'Off-grid 6 kW, 48V, 120A MPPT', 'pc', '', '', 6.0, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV18-6248 PREM', 'Off-grid 6.2 kW, 48V, 100A MPPT', 'pc', '', '', 6.2, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV18-1012 VPK', 'Off-grid 1 kW, 12V, 50A PWM', 'pc', '', '', 1.0, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV18-2024 VPK', 'Off-grid 2 kW, 24V, 60A PWM', 'pc', '', '', 2.0, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV18-3024 VPK', 'Off-grid 3 kW, 24V, 60A PWM', 'pc', '', '', 3.0, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV18-5048 VPK', 'Off-grid 5 kW, 48V, 60A PWM', 'pc', '', '', 5.0, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV18-1012 VPM', 'Off-grid 1 kW, 12V, 60A MPPT', 'pc', '', '', 1.0, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV18-2024 VPM', 'Off-grid 2 kW, 24V, 60A MPPT', 'pc', '', '', 2.0, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV18-3024 VPM', 'Off-grid 3 kW, 24V, 60A MPPT', 'pc', '', '', 3.0, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV18-3024 VHM', 'Off-grid 3 kW, 24V, 80A 145V MPPT', 'pc', '', '', 3.0, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV18-5048 VHM', 'Off-grid 5 kW, 48V, 80A 250V MPPT', 'pc', '', '', 5.0, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV19-4024 EXP', 'Off-grid 4 kW, 24V, 100A MPPT', 'pc', '', '', 4.0, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV19-6048 EXP', 'Off-grid 6 kW, 48V, 120A MPPT', 'pc', '', '', 6.0, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV19-6248M EXP', 'Off-grid 6.2 kW, 48V, 120A MPPT', 'pc', '', '', 6.2, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV19-8048 EXP', 'Off-grid 8 kW, 48V, 120A MPPT', 'pc', '', '', 8.0, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV19-10048 EXP', 'Off-grid 10 kW, 48V, 120A MPPT', 'pc', '', '', 10.0, null, null, null, false),
  ('inverter', '{off_grid}', 'MUST', 'PV19-12048 EXP', 'Off-grid 12 kW, 48V, 150A MPPT', 'pc', '', '', 12.0, null, null, null, false),
  ('battery', '{off_grid,hybrid}', 'MUST', 'LP15-12100', '12.8 V 100 Ah LiFePO4', 'pc', '', '3 years', null, null, null, null, false),
  ('battery', '{off_grid,hybrid}', 'MUST', 'LP15-12200', '12.8 V 200 Ah LiFePO4', 'pc', '', '3 years', null, null, null, null, false),
  ('battery', '{off_grid,hybrid}', 'MUST', 'LP16-24100', '25.6 V 100 Ah LiFePO4', 'pc', '', '5 years', null, null, null, null, false),
  ('battery', '{off_grid,hybrid}', 'MUST', 'LP16-24200', '25.6 V 200 Ah LiFePO4', 'pc', '', '5 years', null, null, null, null, false),
  ('battery', '{off_grid,hybrid}', 'MUST', 'LP16-48100', '51.2 V 100 Ah LiFePO4', 'pc', '', '5 years', null, null, null, null, false),
  ('battery', '{off_grid,hybrid}', 'MUST', 'LP16-48200', '51.2 V 200 Ah LiFePO4', 'pc', '', '5 years', null, null, null, null, false),
  ('battery', '{off_grid,hybrid}', 'MUST', 'LP21-48300', '51.2 V 300 Ah LiFePO4', 'pc', '', '5 years', null, null, null, null, false),
  ('battery', '{off_grid,hybrid}', 'MUST', 'LP16-48320', '51.2 V 320 Ah LiFePO4', 'pc', '', '5 years', null, null, null, null, false);

-- [brand, model, supplier, price]; kept inside one statement, with no working table
do $do$
declare
  v_prices jsonb := '[
    ["Huawei", "SUN2000-3KTL-M1", "Egypta Group", 45698.0],
    ["Huawei", "SUN2000-3KTL-M1", "Alhoda", 50080.0],
    ["Huawei", "SUN2000-4KTL-M1", "Egypta Group", 47815.0],
    ["Huawei", "SUN2000-4KTL-M1", "Alhoda", 52400.0],
    ["Huawei", "SUN2000-5KTL-M1", "Egypta Group", 50443.0],
    ["Huawei", "SUN2000-5KTL-M1", "Alhoda", 55280.0],
    ["Huawei", "SUN2000-6KTL-M1", "Egypta Group", 56429.0],
    ["Huawei", "SUN2000-6KTL-M1", "Alhoda", 61840.0],
    ["Huawei", "SUN2000-8KTL-M1", "Egypta Group", 66649.0],
    ["Huawei", "SUN2000-8KTL-M1", "Alhoda", 73040.0],
    ["Huawei", "SUN2000-10KTL-M1", "Egypta Group", 73365.0],
    ["Huawei", "SUN2000-10KTL-M1", "Alhoda", 80400.0],
    ["Huawei", "SUN2000-12KTL-M5", "Egypta Group", 79497.0],
    ["Huawei", "SUN2000-12KTL-M5", "Alhoda", 87120.0],
    ["Huawei", "SUN2000-15KTL-M5", "Egypta Group", 81760.0],
    ["Huawei", "SUN2000-15KTL-M5", "Alhoda", 89600.0],
    ["Huawei", "SUN2000-17KTL-M2", "Egypta Group", 85264.0],
    ["Huawei", "SUN2000-17KTL-M2", "Alhoda", 93440.0],
    ["Huawei", "SUN2000-20KTL-M5", "Egypta Group", 88330.0],
    ["Huawei", "SUN2000-20KTL-M5", "Alhoda", 96800.0],
    ["Huawei", "SUN2000-25KTL-M5", "Egypta Group", 105047.0],
    ["Huawei", "SUN2000-25KTL-M5", "Alhoda", 115120.0],
    ["Huawei", "SUN2000-30KTL-M3", "Egypta Group", 124465.0],
    ["Huawei", "SUN2000-30KTL-M3", "Alhoda", 136400.0],
    ["Huawei", "SUN2000-36KTL-M3", "Egypta Group", 135269.0],
    ["Huawei", "SUN2000-36KTL-M3", "Alhoda", 148240.0],
    ["Huawei", "SUN2000-40KTL-M3", "Egypta Group", 141547.0],
    ["Huawei", "SUN2000-40KTL-M3", "Alhoda", 155120.0],
    ["Huawei", "SUN2000-50KTL-M3", "Egypta Group", 152570.0],
    ["Huawei", "SUN2000-50KTL-M3", "Alhoda", 167200.0],
    ["Huawei", "SUN2000-60KTL-MO", "Egypta Group", 178850.0],
    ["Huawei", "SUN2000-60KTL-MO", "Alhoda", 196000.0],
    ["Huawei", "SUN2000-100KTL-M2", "Egypta Group", 228636.0],
    ["Huawei", "SUN2000-100KTL-M2", "Alhoda", 250560.0],
    ["Huawei", "SUN2000-115KTL-M2", "Egypta Group", 256668.0],
    ["Huawei", "SUN2000-115KTL-M2", "Alhoda", 281280.0],
    ["Huawei", "SUN2000-150KTL-MG0", "Egypta Group", 309739.0],
    ["Huawei", "SUN2000-150KTL-MG0", "Alhoda", 339440.0],
    ["MUST", "PH11-6.5KL3-EU", "Egypta Group", 86782.95],
    ["MUST", "PH11-10KL3-EU", "Egypta Group", 100095.9],
    ["MUST", "PH11-12KL3-EU", "Egypta Group", 109833.0],
    ["MUST", "PH11-15KL3-EU", "Egypta Group", 121490.55],
    ["MUST", "PH11-16KL3-EU", "Egypta Group", 133813.05],
    ["MUST", "PH11-8KL1-EU", "Egypta Group", 72860.85],
    ["MUST", "PH11-10KL1-EU", "Egypta Group", 91730.55],
    ["MUST", "PV18-1612 ECO", "Egypta Group", 11694.75],
    ["MUST", "PV18-2012 ECO", "Egypta Group", 12276.0],
    ["MUST", "PV18-3624 ECO", "Egypta Group", 14136.0],
    ["MUST", "PV18-5548 ECO", "Egypta Group", 19692.75],
    ["MUST", "PV18-6048 ECO", "Egypta Group", 20287.95],
    ["MUST", "PV18-6248 PREM", "Egypta Group", 20832.0],
    ["MUST", "PV18-1012 VPK", "Egypta Group", 7309.8],
    ["MUST", "PV18-2024 VPK", "Egypta Group", 8895.45],
    ["MUST", "PV18-3024 VPK", "Egypta Group", 10509.0],
    ["MUST", "PV18-5048 VPK", "Egypta Group", 19995.0],
    ["MUST", "PV18-1012 VPM", "Egypta Group", 10299.75],
    ["MUST", "PV18-2024 VPM", "Egypta Group", 11076.3],
    ["MUST", "PV18-3024 VPM", "Egypta Group", 13140.9],
    ["MUST", "PV18-3024 VHM", "Egypta Group", 16647.0],
    ["MUST", "PV18-5048 VHM", "Egypta Group", 22281.87],
    ["MUST", "PV19-4024 EXP", "Egypta Group", 21483.0],
    ["MUST", "PV19-6048 EXP", "Egypta Group", 28760.25],
    ["MUST", "PV19-6248M EXP", "Egypta Group", 30397.05],
    ["MUST", "PV19-8048 EXP", "Egypta Group", 41013.0],
    ["MUST", "PV19-10048 EXP", "Egypta Group", 43510.05],
    ["MUST", "PV19-12048 EXP", "Egypta Group", 50034.0],
    ["MUST", "PV18-1612 ECO", "Alhoda", 11946.25],
    ["MUST", "PV18-3624 ECO", "Alhoda", 14440.0],
    ["MUST", "PV18-5548 ECO", "Alhoda", 20116.25],
    ["MUST", "PV18-6048 ECO", "Alhoda", 20724.25],
    ["MUST", "PV19-4024 EXP", "Alhoda", 21945.0],
    ["MUST", "PV19-6048 EXP", "Alhoda", 29378.75],
    ["MUST", "PV19-6248M EXP", "Alhoda", 31050.75],
    ["MUST", "PV19-8048 EXP", "Alhoda", 41895.0],
    ["MUST", "PV19-10048 EXP", "Alhoda", 44445.75],
    ["MUST", "PV19-12048 EXP", "Alhoda", 51110.0],
    ["MUST", "LP15-12100", "Egypta Group", 11894.7],
    ["MUST", "LP15-12200", "Egypta Group", 21831.75],
    ["MUST", "LP16-24100", "Egypta Group", 28690.5],
    ["MUST", "LP16-24200", "Egypta Group", 51893.07],
    ["MUST", "LP16-48100", "Egypta Group", 47104.5],
    ["MUST", "LP16-48200", "Egypta Group", 92023.5],
    ["MUST", "LP21-48300", "Egypta Group", 120900.0],
    ["MUST", "LP16-48320", "Egypta Group", 122388.0],
    ["MUST", "LP15-12100", "Alhoda", 12150.5],
    ["MUST", "LP15-12200", "Alhoda", 22301.25],
    ["MUST", "LP16-24100", "Alhoda", 29307.5],
    ["MUST", "LP16-24200", "Alhoda", 53009.05],
    ["MUST", "LP16-48100", "Alhoda", 48117.5],
    ["MUST", "LP16-48200", "Alhoda", 94002.5],
    ["MUST", "LP21-48300", "Alhoda", 123500.0],
    ["MUST", "LP16-48320", "Alhoda", 125020.0],
    ["INVT", "GD170-2R2G-SS2-PV", "Alhoda", 5629.14],
    ["INVT", "GD170-2R2G-S2-PV", "Alhoda", 5131.17],
    ["INVT", "GD170-004G-4-PV", "Alhoda", 6740.91],
    ["INVT", "GD170-5R5G-4-PV", "Alhoda", 7722.99],
    ["INVT", "GD170-7R5G-4-PV", "Alhoda", 9817.83],
    ["INVT", "GD170-011G-4-PV", "Alhoda", 13024.44],
    ["INVT", "GD170-015G-4-PV", "Alhoda", 15576.66],
    ["INVT", "GD170-018G-4-PV", "Alhoda", 19634.67],
    ["INVT", "GD170-022G-4-PV", "Alhoda", 22808.61],
    ["INVT", "GD170-030G-4-PV", "Alhoda", 28858.5],
    ["INVT", "GD170-037G-4-PV", "Alhoda", 35670.69],
    ["INVT", "GD170-045G-4-PV", "Alhoda", 43056.09],
    ["INVT", "GD170-055G-4-PV", "Alhoda", 57033.9],
    ["INVT", "GD170-075G-4-PV", "Alhoda", 69575.22],
    ["INVT", "GD170-090G-4-PV", "Alhoda", 79695.0],
    ["INVT", "GD170-110G-4-PV", "Alhoda", 92766.96],
    ["INVT", "GD170-132G-4-PV", "Alhoda", 122661.0],
    ["INVT", "GD170-160G-4-PV", "Alhoda", 137214.0],
    ["Dynessolar", "DYS-Premium 1.5 KW/12V", "Agrisolar", 11960.5],
    ["Dynessolar", "DYS-Premium 3 KW/24V", "Agrisolar", 12853.5],
    ["Dynessolar", "DYS-Premium 4.2 KW/24V", "Agrisolar", 15983.75],
    ["Dynessolar", "DYS-Premium 6.2 KW/48V", "Agrisolar", 18439.5],
    ["Dynessolar", "DYS-Premium 8 KW/48V", "Agrisolar", 32414.0],
    ["Dynessolar", "DYS-Premium 12 KW/48V", "Agrisolar", 38000.0],
    ["Dynessolar", "DYS-MAX 8 KW/48V Parallel", "Agrisolar", 38000.0],
    ["Dynessolar", "DYS-MAX 11 KW/48V Parallel", "Agrisolar", 46046.5],
    ["INVT", "GD170-2R2G-S2-PV", "Agrisolar", 4664.7],
    ["INVT", "GD170-2R2G-SS2-PV", "Agrisolar", 5117.4],
    ["INVT", "GD170-004G-4-PV", "Agrisolar", 6128.1],
    ["INVT", "GD170-5R5G-4-PV", "Agrisolar", 7020.9],
    ["INVT", "GD170-7R5G-4-PV", "Agrisolar", 8925.3],
    ["INVT", "GD170-011G-4-PV", "Agrisolar", 11840.4],
    ["INVT", "GD170-015G-4-PV", "Agrisolar", 14160.6],
    ["INVT", "GD170-018G-4-PV", "Agrisolar", 17849.7],
    ["INVT", "GD170-022G-4-PV", "Agrisolar", 20735.1],
    ["INVT", "GD170-030G-4-PV", "Agrisolar", 26235.0],
    ["INVT", "GD170-037G-4-PV", "Agrisolar", 32427.9],
    ["INVT", "GD170-045G-4-PV", "Agrisolar", 39141.9],
    ["INVT", "GD170-055G-4-PV", "Agrisolar", 51849.0],
    ["INVT", "GD170-075G-4-PV", "Agrisolar", 63250.2],
    ["INVT", "GD170-090G-4-PV", "Agrisolar", 72450.0],
    ["INVT", "GD170-110G-4-PV", "Agrisolar", 84333.6],
    ["INVT", "GD170-132G-4-PV", "Agrisolar", 111510.0],
    ["INVT", "GD170-160G-4-PV", "Agrisolar", 124740.0],
    ["INVT", "GD100-200G-4-PV", "Agrisolar", 177273.0],
    ["INVT", "GD100-250G-4-PV", "Agrisolar", 241818.3],
    ["INVT", "SP100-7R5-D4-6-S", "Agrisolar", 11925.0],
    ["INVT", "SP100-011-D4-6-S", "Agrisolar", 15240.6],
    ["INVT", "SP100-015-D4-6-S", "Agrisolar", 18161.1],
    ["INVT", "SP100-018-D4-6-S", "Agrisolar", 22349.7],
    ["INVT", "SP100-022-D4-6-S", "Agrisolar", 26122.5],
    ["Dyness", "LR1.2", "Agrisolar", 11514.0],
    ["Dyness", "DL2.5", "Agrisolar", 26267.5],
    ["Dyness", "DL5.0F", "Agrisolar", 45823.25],
    ["Dyness", "Powerbox Pro IP65", "Agrisolar", 97237.25],
    ["Dyness", "Powerbrick", "Agrisolar", 117353.5],
    ["Dyness", "Powerbrick PRO IP65", "Agrisolar", 127917.5],
    ["Dyness", "Powerbrick SC", "Agrisolar", 125568.15],
    ["Dyness", "Powerbrick Plus IP65", "Agrisolar", 136871.25],
    ["Dyness", "Stack100-S51100", "Agrisolar", 57711.55],
    ["Dyness", "SBDU100", "Agrisolar", 54230.75],
    ["Dyness", "Stack280-S51280", "Agrisolar", 128976.75],
    ["Dyness", "SBDU280", "Agrisolar", 95558.6],
    ["Dyness", "Stack314-S51314", "Agrisolar", 138005.55],
    ["Dyness", "SBDU314", "Agrisolar", 102247.55]
  ]';
begin
  if exists (
    select 1 from jsonb_array_elements(v_prices) e
    where (select count(*) from public.pricing_components c where c.brand = e ->> 0 and c.model = e ->> 1 and c.active) <> 1
  ) then
    raise exception 'a price does not match exactly one product';
  end if;

  insert into public.component_prices (component_id, supplier_id, price, includes_vat)
  select c.id, s.id, (e ->> 3)::numeric, true
  from jsonb_array_elements(v_prices) e
  join public.pricing_components c on c.brand = e ->> 0 and c.model = e ->> 1 and c.active
  join public.suppliers s on s.name = e ->> 2
  on conflict (component_id, supplier_id) do update set price = excluded.price, includes_vat = excluded.includes_vat, updated_at = now();
end
$do$;

-- the cheapest supplier of every product (a price without VAT is compared with VAT added)
with best as (
  select distinct on (component_id) id from public.component_prices
  order by component_id, price * case when includes_vat then 1 else 1.14 end, is_primary desc, id
)
update public.component_prices p set is_primary = true from best where p.id = best.id and not p.is_primary;

create or replace function public.solar_compute_full(p_category text, p_kwp numeric, p_picks jsonb, p_qty jsonb)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  v_cfg jsonb;
  v_vat numeric;
  v_margin numeric;
  v_markup numeric;
  v_step numeric;
  v_line jsonb;
  v_key text;
  v_name text;
  v_c public.pricing_components;
  v_panel public.pricing_components;
  v_inv public.pricing_components;
  v_price record;
  v_options jsonb;
  v_panels integer := 0;
  v_qty numeric;
  v_unit_cost numeric;
  v_cost numeric;
  v_sell numeric;
  v_cost_total numeric := 0;
  v_excl numeric := 0;
  v_incl numeric := 0;
  v_lines jsonb := '[]';
  v_boq jsonb := '[]';
  v_costs jsonb := '[]';
  v_missing jsonb := '[]';
  v_picks jsonb := '{}';
  v_combiner text;
  v_breaker text;
  v_ac text;
begin
  select data into v_cfg from public.solar_offer_settings;
  if v_cfg is null or p_kwp is null or p_kwp <= 0 then
    return null;
  end if;
  v_vat := coalesce((v_cfg ->> 'vatPct')::numeric, 14) / 100;
  v_step := coalesce((v_cfg ->> 'priceRounding')::numeric, 0);
  -- the margin of this station size: the first row that reaches it, or the biggest one
  select (m ->> 'pct')::numeric into v_margin
  from jsonb_array_elements(coalesce(v_cfg -> 'margins' -> p_category, '[]'::jsonb)) m
  order by ((m ->> 'maxKwp')::numeric >= p_kwp) desc,
    case when (m ->> 'maxKwp')::numeric >= p_kwp then (m ->> 'maxKwp')::numeric else -(m ->> 'maxKwp')::numeric end
  limit 1;
  v_margin := coalesce(v_margin, 25);

  -- the module first: its power decides how many there are
  select * into v_panel from public.pricing_components c
  where c.slot = 'panels' and c.active and p_category = any (c.categories)
    and (c.min_kwp is null or p_kwp >= c.min_kwp) and (c.max_kwp is null or p_kwp <= c.max_kwp)
  order by (c.id::text = coalesce(p_picks ->> 'panels', '')) desc, c.is_default desc, c.created_at, c.id
  limit 1;
  if v_panel.watts > 0 then
    v_panels := greatest(1, round(p_kwp * 1000 / v_panel.watts));
  end if;

  for v_line in select value from jsonb_array_elements(coalesce(v_cfg -> 'lines', '[]'::jsonb)) loop
    v_key := v_line ->> 'key';
    v_name := v_line ->> 'component';

    select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'label', concat_ws(' · ', nullif(c.brand, ''), coalesce(nullif(c.model, ''), nullif(c.spec, '')))) order by c.is_default desc, c.kw, c.created_at, c.id), '[]')
    into v_options
    from public.pricing_components c
    where c.slot = v_key and c.active and p_category = any (c.categories)
      and (c.min_kwp is null or p_kwp >= c.min_kwp) and (c.max_kwp is null or p_kwp <= c.max_kwp);

    v_c := null;
    select * into v_c from public.pricing_components c
    where c.slot = v_key and c.active and p_category = any (c.categories)
      and (c.min_kwp is null or p_kwp >= c.min_kwp) and (c.max_kwp is null or p_kwp <= c.max_kwp)
    order by (c.id::text = coalesce(p_picks ->> v_key, '')) desc, c.is_default desc, c.auto_pick desc, c.kw, c.created_at, c.id
    limit 1;

    v_qty := case v_line ->> 'basis'
      when 'per_kwp' then ceil((v_line ->> 'qty')::numeric * p_kwp - 0.001)
      when 'per_panel' then ceil((v_line ->> 'qty')::numeric * v_panels - 0.001)
      else (v_line ->> 'qty')::numeric
    end;
    if jsonb_typeof(p_qty -> v_key) = 'number' then
      v_qty := greatest(0, (p_qty ->> v_key)::numeric);
    end if;

    v_lines := v_lines || jsonb_build_object('key', v_key, 'component', v_name, 'componentId', v_c.id, 'qty', v_qty,
      'unit', coalesce(v_c.unit, ''), 'spec', coalesce(v_c.spec, ''), 'options', v_options);
    continue when v_qty <= 0;
    if v_c.id is null then
      v_missing := v_missing || to_jsonb(v_name);
      continue;
    end if;
    v_picks := v_picks || jsonb_build_object(v_key, v_c.id);
    if v_key = 'inverter' then v_inv := v_c; end if;
    if v_key = 'combiner' then v_combiner := v_c.rating; end if;
    if v_key = 'breaker' then v_breaker := v_c.rating; end if;
    if v_key = 'ac' then v_ac := v_c.spec; end if;
    if coalesce((v_line ->> 'print')::boolean, true) then
      v_boq := v_boq || jsonb_build_object('key', v_key, 'component', v_name, 'brand', v_c.brand, 'spec', v_c.spec, 'qty', v_qty,
        'unit', v_c.unit, 'origin', v_c.origin, 'warranty', v_c.warranty);
    end if;

    v_price := null;
    select p.price, p.includes_vat, s.name as supplier into v_price
    from public.component_prices p join public.suppliers s on s.id = p.supplier_id
    where p.component_id = v_c.id and p.is_primary;
    if v_price.price is null then
      v_missing := v_missing || to_jsonb(v_name);
      continue;
    end if;
    v_unit_cost := case when v_c.vat_applies and v_price.includes_vat then v_price.price / (1 + v_vat) else v_price.price end;
    v_cost := v_unit_cost * v_qty;
    v_markup := coalesce(v_c.markup_pct, v_margin); -- a product's own margin wins over the station's
    v_sell := v_cost * (1 + v_markup / 100);
    v_cost_total := v_cost_total + v_cost;
    v_excl := v_excl + v_sell;
    v_incl := v_incl + v_sell * case when v_c.vat_applies then 1 + v_vat else 1 end;
    v_costs := v_costs || jsonb_build_object('key', v_key, 'component', v_name, 'item', concat_ws(' · ', nullif(v_c.brand, ''), nullif(v_c.spec, '')),
      'qty', v_qty, 'supplier', v_price.supplier, 'unitCost', round(v_unit_cost, 2), 'cost', round(v_cost, 2), 'markup', v_markup, 'sell', round(v_sell, 2));
  end loop;

  -- the price is rounded up to the configured step
  if v_step > 0 then
    v_excl := ceil(v_excl / v_step - 0.000001) * v_step;
    v_incl := ceil(v_incl / v_step - 0.000001) * v_step;
  else
    v_excl := round(v_excl, 2);
    v_incl := round(v_incl, 2);
  end if;

  return jsonb_build_object(
    'lines', v_lines, 'boq', v_boq, 'picks', v_picks, 'missing', v_missing,
    'panels', v_panels, 'panelWp', coalesce(v_panel.watts, 0),
    'panelBrand', regexp_replace(coalesce(v_panel.brand, ''), '\s*or equivalent$', '', 'i'),
    'inverterBrand', regexp_replace(coalesce(v_inv.brand, ''), '\s*(on-grid )?or equivalent$', '', 'i'),
    'inverter', case when v_inv.id is null then null else jsonb_build_object(
      'model', coalesce(v_inv.model, v_inv.spec), 'kw', coalesce(v_inv.kw, 0), 'strings', coalesce(v_inv.strings, ceil(v_panels / 8.0)), 'maxKwp', coalesce(v_inv.max_kwp, p_kwp),
      'combinerBreaker', coalesce(v_combiner, '—'), 'acCable', coalesce(v_ac, '—'), 'acBreaker', coalesce(v_breaker, '—')) end,
    'vatPct', v_vat * 100, 'excl', v_excl, 'incl', v_incl,
    'cost', jsonb_build_object('lines', v_costs, 'cost', round(v_cost_total, 2), 'excl', v_excl, 'margin', round(v_excl - v_cost_total, 2), 'stationMargin', v_margin)
  );
end;
$$;
