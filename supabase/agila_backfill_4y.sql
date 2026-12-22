-- ============================================================================
-- agila_backfill_4y.sql
-- Run in: Agila Corp (aqngfahibsbeojustoqx.supabase.co) -> SQL Editor
-- Directly backfills Jan 2023 - Jun 2026 historical rows for Kape Alpas,
-- Sinag Apparel, and PinoyTech Solutions in ~2 seconds with ZERO webhooks.
-- Uses the exact same deterministic IDs & refs as seed_*_4y.sql.
-- Safe to re-run (ON CONFLICT DO NOTHING; preserves all Jul-Dec 2026 rows).
-- ============================================================================
begin;

-- ============================================================================
-- 1. KAPE ALPAS BACKFILL (public.* mirror)
-- ============================================================================
do $$
declare
  c_org      constant uuid := 'e9239d64-68c8-4487-80a8-67322eb9370c';
  v_var_cnt  integer;
  r_ord      record;
  v_ymd      text;
  v_salt     integer;
  v_ref      text;
begin
  create temp table _ag_ka_cust (
    idx integer primary key, cust_id uuid not null, full_name text not null,
    email text not null, phone text not null, city text not null, province text not null
  ) on commit drop;

  insert into _ag_ka_cust values
    ( 1, 'c1000000-0000-4000-8000-000000000001', 'Luke Cabellon',            'lukemarl.cabellon@kapealpas.ph',   '+639178010001', 'Bacolod',     'Negros Occidental'),
    ( 2, 'c1000000-0000-4000-8000-000000000002', 'Jet Michael Perez',        'perez.jetmichael@kapealpas.ph',    '+639178010002', 'Makati',      'Metro Manila'),
    ( 3, 'c1000000-0000-4000-8000-000000000003', 'Maria Clara Santos',       'mariaclara.santos@kapealpas.ph',   '+639178010003', 'Quezon City', 'Metro Manila'),
    ( 4, 'c1000000-0000-4000-8000-000000000004', 'Juan Carlos Reyes',        'juancarlos.reyes@kapealpas.ph',    '+639178010004', 'Pasig',       'Metro Manila'),
    ( 5, 'c1000000-0000-4000-8000-000000000005', 'Sofia Isabel Mendoza',     'sofia.mendoza@kapealpas.ph',       '+639178010005', 'Taguig',      'Metro Manila'),
    ( 6, 'c1000000-0000-4000-8000-000000000006', 'Rafael Antonio Bautista',  'rafael.bautista@kapealpas.ph',     '+639178010006', 'Baguio',      'Benguet'),
    ( 7, 'c1000000-0000-4000-8000-000000000007', 'Camille Rose Villanueva',  'camille.villanueva@kapealpas.ph',  '+639178010007', 'Cebu City',   'Cebu'),
    ( 8, 'c1000000-0000-4000-8000-000000000008', 'Gabriel Miguel Ramos',     'gabriel.ramos@kapealpas.ph',       '+639178010008', 'Iloilo City', 'Iloilo'),
    ( 9, 'c1000000-0000-4000-8000-000000000009', 'Andrea Nicole Garcia',     'andrea.garcia@kapealpas.ph',       '+639178010009', 'Davao City',  'Davao del Sur'),
    (10, 'c1000000-0000-4000-8000-000000000010', 'Paolo Enriquez Cruz',      'paolo.cruz@kapealpas.ph',          '+639178010010', 'Makati',      'Metro Manila'),
    (11, 'c1000000-0000-4000-8000-000000000011', 'Bianca Mae Torres',        'bianca.torres@kapealpas.ph',       '+639178010011', 'San Juan',    'Metro Manila'),
    (12, 'c1000000-0000-4000-8000-000000000012', 'Mateo Luis Aquino',        'mateo.aquino@kapealpas.ph',        '+639178010012', 'Mandaluyong', 'Metro Manila'),
    (13, 'c1000000-0000-4000-8000-000000000013', 'Clarissa Joy Navarro',     'clarissa.navarro@kapealpas.ph',    '+639178010013', 'Tagaytay',    'Cavite'),
    (14, 'c1000000-0000-4000-8000-000000000014', 'Lorenzo Jose Castillo',    'lorenzo.castillo@kapealpas.ph',    '+639178010014', 'Pasay',       'Metro Manila'),
    (15, 'c1000000-0000-4000-8000-000000000015', 'Patricia Anne Mercado',    'patricia.mercado@kapealpas.ph',    '+639178010015', 'Santa Rosa',  'Laguna'),
    (16, 'c1000000-0000-4000-8000-000000000016', 'Daniel Victor Pangilinan', 'daniel.pangilinan@kapealpas.ph',   '+639178010016', 'Angeles',     'Pampanga'),
    (17, 'c1000000-0000-4000-8000-000000000017', 'Katerina Grace David',     'katerina.david@kapealpas.ph',      '+639178010017', 'San Fernando','La Union'),
    (18, 'c1000000-0000-4000-8000-000000000018', 'Miguel Angelo Del Rosario','miguel.delrosario@kapealpas.ph',  '+639178010018', 'Alabang',     'Metro Manila'),
    (19, 'c1000000-0000-4000-8000-000000000019', 'Gabriela Therese Soriano', 'gabriela.soriano@kapealpas.ph',    '+639178010019', 'Naga',        'Camarines Sur'),
    (20, 'c1000000-0000-4000-8000-000000000020', 'Nico Sebastian Ramirez',   'nico.ramirez@kapealpas.ph',        '+639178010020', 'Antipolo',    'Rizal'),
    (21, 'c1000000-0000-4000-8000-000000000021', 'Teresa Mae Flores',        'teresa.flores@kapealpas.ph',       '+639178010021', 'Baguio',      'Benguet'),
    (22, 'c1000000-0000-4000-8000-000000000022', 'Anton Dominic Magbanua',   'anton.magbanua@kapealpas.ph',      '+639178010022', 'Cebu City',   'Cebu'),
    (23, 'c1000000-0000-4000-8000-000000000023', 'Celeste Marie Ocampo',     'celeste.ocampo@kapealpas.ph',      '+639178010023', 'Bacolod',     'Negros Occidental'),
    (24, 'c1000000-0000-4000-8000-000000000024', 'Victor Emmanuel Alcaraz',  'victor.alcaraz@kapealpas.ph',      '+639178010024', 'Taguig',      'Metro Manila'),
    (25, 'c1000000-0000-4000-8000-000000000025', 'Lourdes Elena Lim',        'lourdes.lim@kapealpas.ph',         '+639178010025', 'Quezon City', 'Metro Manila'),
    (26, 'c1000000-0000-4000-8000-000000000026', 'Jerome Patrick Fernandez', 'jerome.fernandez@kapealpas.ph',    '+639178010026', 'Iloilo City', 'Iloilo'),
    (27, 'c1000000-0000-4000-8000-000000000027', 'Isabel Cristina Velasco',  'isabel.velasco@kapealpas.ph',      '+639178010027', 'Makati',      'Metro Manila'),
    (28, 'c1000000-0000-4000-8000-000000000028', 'Tristan Jude Uy',          'tristan.uy@kapealpas.ph',          '+639178010028', 'Cebu City',   'Cebu'),
    (29, 'c1000000-0000-4000-8000-000000000029', 'Noemi Beatrice Salazar',   'noemi.salazar@kapealpas.ph',       '+639178010029', 'Dumaguete',   'Negros Oriental'),
    (30, 'c1000000-0000-4000-8000-000000000030', 'Enrique Rafael Tolentino', 'enrique.tolentino@kapealpas.ph',   '+639178010030', 'Lipa',        'Batangas'),
    (31, 'c1000000-0000-4000-8000-000000000031', 'Marisol Joy Pascual',      'marisol.pascual@kapealpas.ph',     '+639178010031', 'Marikina',    'Metro Manila'),
    (32, 'c1000000-0000-4000-8000-000000000032', 'Diego Fernando Concepcion','diego.concepcion@kapealpas.ph',    '+639178010032', 'Paranaque',   'Metro Manila'),
    (33, 'c1000000-0000-4000-8000-000000000033', 'Hannah Camille Dizon',     'hannah.dizon@kapealpas.ph',        '+639178010033', 'La Trinidad', 'Benguet'),
    (34, 'c1000000-0000-4000-8000-000000000034', 'Carlo Vincent Morales',    'carlo.morales@kapealpas.ph',       '+639178010034', 'Cagayan de Oro','Misamis Oriental'),
    (35, 'c1000000-0000-4000-8000-000000000035', 'Bea Angelika Evangelista', 'bea.evangelista@kapealpas.ph',     '+639178010035', 'Manila',      'Metro Manila'),
    (36, 'c1000000-0000-4000-8000-000000000036', 'Katrina Louise De Leon',   'katrina.deleon@kapealpas.ph',      '+639178010036', 'Las Pinas',   'Metro Manila'),
    (37, 'c1000000-0000-4000-8000-000000000037', 'Marco Antonio Santiago',   'marco.santiago@kapealpas.ph',      '+639178010037', 'Malolos',     'Bulacan'),
    (38, 'c1000000-0000-4000-8000-000000000038', 'Rhea Denise Padilla',      'rhea.padilla@kapealpas.ph',        '+639178010038', 'Calamba',     'Laguna'),
    (39, 'c1000000-0000-4000-8000-000000000039', 'Christian Paul Gonzaga',   'christian.gonzaga@kapealpas.ph',   '+639178010039', 'Silay',       'Negros Occidental'),
    (40, 'c1000000-0000-4000-8000-000000000040', 'Samantha Nicole Roxas',    'samantha.roxas@kapealpas.ph',      '+639178010040', 'Makati',      'Metro Manila'),
    (41, 'c1000000-0000-4000-8000-000000000041', 'Eduardo Jose Manalo',      'eduardo.manalo@kapealpas.ph',      '+639178010041', 'Batangas City','Batangas'),
    (42, 'c1000000-0000-4000-8000-000000000042', 'Clarisse Mae Sarmiento',   'clarisse.sarmiento@kapealpas.ph',  '+639178010042', 'Pasig',       'Metro Manila');

  insert into public.customers (id, organization_id, auth_user_id, full_name, email, phone, delivery_address, created_at)
  select
    cust_id, c_org, null, full_name, email, phone,
    jsonb_build_object('recipient_name', full_name, 'phone', phone, 'city', city, 'province', province, 'country', 'Philippines'),
    '2023-01-01 08:00:00+08'::timestamptz + ((idx - 1) || ' days')::interval
  from _ag_ka_cust
  on conflict (id) do nothing;

  create temp table _ag_ka_var (
    vidx integer primary key, variant_id uuid not null, product_name text not null, variant_label text not null, unit_price numeric not null
  ) on commit drop;

  insert into _ag_ka_var
  select row_number() over (order by pv.price asc, p.name asc, pv.id asc), pv.id, p.name,
    case pv.size_grams when 250 then '250g' when 500 then '500g' when 1000 then '1kg' else pv.size_grams::text || 'g' end, pv.price
  from public.product_variants pv join public.products p on p.id = pv.product_id
  where p.organization_id = c_org and p.is_active = true and pv.is_active = true and pv.price between 300 and 1200;

  select count(*) into v_var_cnt from _ag_ka_var;
  if v_var_cnt < 4 then
    insert into public.products (id, organization_id, name, slug, origin, roast_level, stock_quantity, low_stock_threshold, is_active, created_at) values
      ('c1000000-0002-4000-8000-000000000001', c_org, 'Benguet Arabica Classic',     'ka-benguet-arabica-classic', 'Benguet, Cordillera',     'Light',       120, 20, true, '2023-01-01 08:00:00+08'),
      ('c1000000-0002-4000-8000-000000000002', c_org, 'Sagada Arabica Single Roast', 'ka-sagada-single-roast',     'Sagada, Mountain Province','Light',       95,  20, true, '2023-01-01 08:00:00+08'),
      ('c1000000-0002-4000-8000-000000000003', c_org, 'Batangas Barako Reserve',     'ka-batangas-barako-reserve', 'Batangas',                'Medium-Dark', 110, 20, true, '2023-01-01 08:00:00+08'),
      ('c1000000-0002-4000-8000-000000000004', c_org, 'Kalinga Dark Roast',          'ka-kalinga-dark-roast',      'Kalinga',                 'Dark',        85,  20, true, '2023-01-01 08:00:00+08')
    on conflict (id) do nothing;
    insert into public.product_variants (id, organization_id, product_id, size_grams, size_label, price, is_active) values
      ('c1000000-0003-4000-8000-000000000001', c_org, 'c1000000-0002-4000-8000-000000000001', 250, '250g', 520, true),
      ('c1000000-0003-4000-8000-000000000002', c_org, 'c1000000-0002-4000-8000-000000000002', 500, '500g', 1060, true),
      ('c1000000-0003-4000-8000-000000000003', c_org, 'c1000000-0002-4000-8000-000000000003', 250, '250g', 480, true),
      ('c1000000-0003-4000-8000-000000000004', c_org, 'c1000000-0002-4000-8000-000000000004', 500, '500g', 790, true)
    on conflict (id) do nothing;
    truncate _ag_ka_var;
    insert into _ag_ka_var
    select row_number() over (order by pv.price asc, p.name asc, pv.id asc), pv.id, p.name,
      case pv.size_grams when 250 then '250g' when 500 then '500g' when 1000 then '1kg' else pv.size_grams::text || 'g' end, pv.price
    from public.product_variants pv join public.products p on p.id = pv.product_id
    where p.organization_id = c_org and p.is_active = true and pv.is_active = true and pv.price between 300 and 1200;
    select count(*) into v_var_cnt from _ag_ka_var;
  end if;

  create temp table _ag_ka_ord (
    rn integer primary key, order_id uuid not null, order_number text not null,
    customer_id uuid not null, cust_name text not null, cust_phone text not null, cust_city text not null, cust_province text not null,
    placed_at timestamptz not null, status text not null, channel text not null, pay_method text not null, pay_status text not null,
    variant_id uuid not null, product_name text not null, variant_label text not null, quantity integer not null, unit_price numeric not null,
    subtotal numeric not null, shipping_fee numeric not null
  ) on commit drop;

  with months as (
    select gs as m_idx, ('2023-01-01'::date + (gs || ' months')::interval)::date as m_start,
      extract(year from ('2023-01-01'::date + (gs || ' months')::interval))::int as yr,
      extract(month from ('2023-01-01'::date + (gs || ' months')::interval))::int as mo
    from generate_series(0, 41) gs
  ),
  monthly_counts as (
    select m_idx, m_start, yr, mo,
      least(118, greatest(40, round((case yr when 2023 then 50 when 2024 then 62 when 2025 then 76 else 95 end)
        * (case when mo in (2,3) then 0.82 when mo in (11,12) then 1.32 when mo = 10 then 1.12 when mo in (6,7) then 1.03 else 0.97 end))::int)) as n_orders
    from months
  ),
  expanded as (
    select row_number() over (order by mc.m_start, s.seq)::int as rn, mc.m_start, mc.n_orders, s.seq,
      ('x' || substr(md5('ka-cust|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_cust,
      ('x' || substr(md5('ka-time|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_time,
      ('x' || substr(md5('ka-stat|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_stat,
      ('x' || substr(md5('ka-item|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_item
    from monthly_counts mc cross join lateral generate_series(1, mc.n_orders) as s(seq)
  ),
  prepared as (
    select e.rn,
      (substr(md5('seed-4y|kape|ord|' || e.rn), 1, 8) || '-' || substr(md5('seed-4y|kape|ord|' || e.rn), 9, 4) || '-4' || substr(md5('seed-4y|kape|ord|' || e.rn), 14, 3) || '-8' || substr(md5('seed-4y|kape|ord|' || e.rn), 18, 3) || '-' || substr(md5('seed-4y|kape|ord|' || e.rn), 21, 12))::uuid as order_id,
      case when abs(e.h_cust) % 100 < 3 then 1 + (abs(e.h_cust / 100) % 2) else 3 + (abs(e.h_cust) % 40) end as cust_idx,
      ((e.m_start + ((least(27, floor(((e.seq - 1)::numeric / greatest(1, e.n_orders)) * 27)))::int || ' days')::interval)::timestamp
        + ((8 + (abs(e.h_time) % 12)) || ' hours')::interval + ((abs(e.h_time / 13) % 60) || ' minutes')::interval) at time zone 'Asia/Manila' as placed_at,
      case when abs(e.h_stat) % 100 < 7 then 'cancelled' else 'delivered' end as status,
      'direct'::text as channel,
      case when abs(e.h_stat) % 100 < 7 then 'cod' when abs(e.h_stat / 10) % 3 = 0 then 'cod' else 'gcash' end as pay_method,
      1 + (abs(e.h_item) % v_var_cnt) as vidx,
      case when abs(e.h_item / 17) % 10 < 3 then 2 else 1 end as raw_qty,
      case when abs(e.h_item / 29) % 5 = 0 then 0 else 150 end as raw_ship
    from expanded e
  )
  insert into _ag_ka_ord
  select p.rn, p.order_id, '', c.cust_id, c.full_name, c.phone, c.city, c.province, p.placed_at, p.status, p.channel, p.pay_method,
    case when p.status = 'delivered' then 'paid' else 'pending' end,
    vp.variant_id, vp.product_name, vp.variant_label,
    case when (p.raw_qty * vp.unit_price) <= 1350 then p.raw_qty else 1 end, vp.unit_price,
    (case when (p.raw_qty * vp.unit_price) <= 1350 then p.raw_qty else 1 end) * vp.unit_price,
    case when ((case when (p.raw_qty * vp.unit_price) <= 1350 then p.raw_qty else 1 end) * vp.unit_price) + p.raw_ship > 1500 then 0 else p.raw_ship end
  from prepared p join _ag_ka_cust c on c.idx = p.cust_idx join _ag_ka_var vp on vp.vidx = p.vidx;

  for r_ord in select rn, order_id, placed_at from _ag_ka_ord order by rn loop
    v_ymd := to_char(r_ord.placed_at at time zone 'Asia/Manila', 'YYYYMMDD');
    v_salt := 0;
    loop
      v_ref := 'KA-' || v_ymd || '-' || upper(substr(md5('kape|' || v_ymd || '|' || r_ord.rn::text || '|' || v_salt::text), 1, 6));
      exit when not exists (select 1 from _ag_ka_ord g where g.order_number = v_ref and g.rn <> r_ord.rn)
            and not exists (select 1 from public.orders o where o.order_number = v_ref and o.id <> r_ord.order_id);
      v_salt := v_salt + 1;
    end loop;
    update _ag_ka_ord set order_number = v_ref where rn = r_ord.rn;
  end loop;

  insert into public.orders (id, organization_id, customer_id, order_number, status, channel, subtotal, discount_amount, shipping_fee, shipping_address, placed_at, updated_at)
  select order_id, c_org, customer_id, order_number, status, channel, subtotal, 0, shipping_fee,
    jsonb_build_object('recipient_name', cust_name, 'phone', cust_phone, 'city', cust_city, 'province', cust_province), placed_at, placed_at + interval '2 days'
  from _ag_ka_ord on conflict (id) do nothing;

  insert into public.order_items (id, organization_id, order_id, product_variant_id, product_name, variant_label, quantity, unit_price)
  select (substr(md5('seed-4y|kape|oi|' || rn), 1, 8) || '-' || substr(md5('seed-4y|kape|oi|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|kape|oi|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|kape|oi|' || rn), 18, 3) || '-' || substr(md5('seed-4y|kape|oi|' || rn), 21, 12))::uuid,
    c_org, order_id, variant_id, product_name, variant_label, quantity, unit_price
  from _ag_ka_ord on conflict (id) do nothing;

  insert into public.payments (id, organization_id, order_id, payment_method, status, amount, created_at)
  select (substr(md5('seed-4y|kape|pay|' || rn), 1, 8) || '-' || substr(md5('seed-4y|kape|pay|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|kape|pay|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|kape|pay|' || rn), 18, 3) || '-' || substr(md5('seed-4y|kape|pay|' || rn), 21, 12))::uuid,
    c_org, order_id, pay_method, pay_status, subtotal + shipping_fee, placed_at
  from _ag_ka_ord on conflict (id) do nothing;

  insert into public.deliveries (id, organization_id, order_id, status, created_at)
  select (substr(md5('seed-4y|kape|del|' || rn), 1, 8) || '-' || substr(md5('seed-4y|kape|del|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|kape|del|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|kape|del|' || rn), 18, 3) || '-' || substr(md5('seed-4y|kape|del|' || rn), 21, 12))::uuid,
    c_org, order_id, 'delivered', placed_at + interval '2 days'
  from _ag_ka_ord g where g.status = 'delivered' and not exists (select 1 from public.deliveries d where d.order_id = g.order_id)
  on conflict (id) do nothing;
end $$;

-- ============================================================================
-- 2. SINAG APPAREL BACKFILL (public.* mirror)
-- ============================================================================
do $$
declare
  c_org      constant uuid := '56e2dbe7-fc31-42a7-9861-8421924e29db';
  v_var_cnt  integer;
  r_ord      record;
  v_ymd      text;
  v_salt     integer;
  v_ref      text;
begin
  create temp table _ag_sin_cust (
    idx integer primary key, cust_id uuid not null, full_name text not null, email text not null, phone text not null, address text not null
  ) on commit drop;

  insert into _ag_sin_cust values
    ( 1, 'd2000000-0000-4000-8000-000000000001', 'Luke Cabellon',            'lukemarl.cabellon@sinagapparel.ph',   '+639176210001', 'Lacson St, Bacolod City, Negros Occidental'),
    ( 2, 'd2000000-0000-4000-8000-000000000002', 'Jet Michael Perez',        'perez.jetmichael@sinagapparel.ph',    '+639176210002', 'Legazpi Village, Makati City, Metro Manila'),
    ( 3, 'd2000000-0000-4000-8000-000000000003', 'Maria Clara Santos',       'mariaclara.santos@sinagapparel.ph',   '+639176210003', 'Katipunan Ave, Quezon City, Metro Manila'),
    ( 4, 'd2000000-0000-4000-8000-000000000004', 'Juan Carlos Reyes',        'juancarlos.reyes@sinagapparel.ph',    '+639176210004', 'Ortigas Center, Pasig City, Metro Manila'),
    ( 5, 'd2000000-0000-4000-8000-000000000005', 'Sofia Isabel Mendoza',     'sofia.mendoza@sinagapparel.ph',       '+639176210005', 'BGC High St, Taguig City, Metro Manila'),
    ( 6, 'd2000000-0000-4000-8000-000000000006', 'Rafael Antonio Bautista',  'rafael.bautista@sinagapparel.ph',     '+639176210006', 'Session Rd, Baguio City, Benguet'),
    ( 7, 'd2000000-0000-4000-8000-000000000007', 'Camille Rose Villanueva',  'camille.villanueva@sinagapparel.ph',  '+639176210007', 'IT Park, Cebu City, Cebu'),
    ( 8, 'd2000000-0000-4000-8000-000000000008', 'Gabriel Miguel Ramos',     'gabriel.ramos@sinagapparel.ph',       '+639176210008', 'Mandurriao, Iloilo City, Iloilo'),
    ( 9, 'd2000000-0000-4000-8000-000000000009', 'Andrea Nicole Garcia',     'andrea.garcia@sinagapparel.ph',       '+639176210009', 'Bajada, Davao City, Davao del Sur'),
    (10, 'd2000000-0000-4000-8000-000000000010', 'Paolo Enriquez Cruz',      'paolo.cruz@sinagapparel.ph',          '+639176210010', 'Salcedo Village, Makati City, Metro Manila'),
    (11, 'd2000000-0000-4000-8000-000000000011', 'Bianca Mae Torres',        'bianca.torres@sinagapparel.ph',       '+639176210011', 'Greenhills, San Juan, Metro Manila'),
    (12, 'd2000000-0000-4000-8000-000000000012', 'Mateo Luis Aquino',        'mateo.aquino@sinagapparel.ph',        '+639176210012', 'Wack-Wack, Mandaluyong, Metro Manila'),
    (13, 'd2000000-0000-4000-8000-000000000013', 'Clarissa Joy Navarro',     'clarissa.navarro@sinagapparel.ph',    '+639176210013', 'Calle Crisologo, Vigan City, Ilocos Sur'),
    (14, 'd2000000-0000-4000-8000-000000000014', 'Lorenzo Jose Castillo',    'lorenzo.castillo@sinagapparel.ph',    '+639176210014', 'Bay City, Pasay City, Metro Manila'),
    (15, 'd2000000-0000-4000-8000-000000000015', 'Patricia Anne Mercado',    'patricia.mercado@sinagapparel.ph',    '+639176210015', 'Nuvali, Santa Rosa, Laguna'),
    (16, 'd2000000-0000-4000-8000-000000000016', 'Daniel Victor Pangilinan', 'daniel.pangilinan@sinagapparel.ph',   '+639176210016', 'Balibago, Angeles City, Pampanga'),
    (17, 'd2000000-0000-4000-8000-000000000017', 'Katerina Grace David',     'katerina.david@sinagapparel.ph',      '+639176210017', 'San Juan, La Union'),
    (18, 'd2000000-0000-4000-8000-000000000018', 'Miguel Angelo Del Rosario','miguel.delrosario@sinagapparel.ph',  '+639176210018', 'Alabang, Muntinlupa City, Metro Manila'),
    (19, 'd2000000-0000-4000-8000-000000000019', 'Gabriela Therese Soriano', 'gabriela.soriano@sinagapparel.ph',    '+639176210019', 'Magsaysay Ave, Naga City, Camarines Sur'),
    (20, 'd2000000-0000-4000-8000-000000000020', 'Nico Sebastian Ramirez',   'nico.ramirez@sinagapparel.ph',        '+639176210020', 'Sumulong Hwy, Antipolo, Rizal'),
    (21, 'd2000000-0000-4000-8000-000000000021', 'Teresa Mae Flores',        'teresa.flores@sinagapparel.ph',       '+639176210021', 'Camp John Hay, Baguio City, Benguet'),
    (22, 'd2000000-0000-4000-8000-000000000022', 'Anton Dominic Magbanua',   'anton.magbanua@sinagapparel.ph',      '+639176210022', 'Lahug, Cebu City, Cebu'),
    (23, 'd2000000-0000-4000-8000-000000000023', 'Celeste Marie Ocampo',     'celeste.ocampo@sinagapparel.ph',      '+639176210023', 'Mandalagan, Bacolod City, Negros Occidental'),
    (24, 'd2000000-0000-4000-8000-000000000024', 'Victor Emmanuel Alcaraz',  'victor.alcaraz@sinagapparel.ph',      '+639176210024', 'McKinley Hill, Taguig City, Metro Manila'),
    (25, 'd2000000-0000-4000-8000-000000000025', 'Lourdes Elena Lim',        'lourdes.lim@sinagapparel.ph',         '+639176210025', 'Tomas Morato, Quezon City, Metro Manila'),
    (26, 'd2000000-0000-4000-8000-000000000026', 'Jerome Patrick Fernandez', 'jerome.fernandez@sinagapparel.ph',    '+639176210026', 'Jaro, Iloilo City, Iloilo'),
    (27, 'd2000000-0000-4000-8000-000000000027', 'Isabel Cristina Velasco',  'isabel.velasco@sinagapparel.ph',      '+639176210027', 'Rockwell Center, Makati City, Metro Manila'),
    (28, 'd2000000-0000-4000-8000-000000000028', 'Tristan Jude Uy',          'tristan.uy@sinagapparel.ph',          '+639176210028', 'Banilad, Cebu City, Cebu'),
    (29, 'd2000000-0000-4000-8000-000000000029', 'Noemi Beatrice Salazar',   'noemi.salazar@sinagapparel.ph',       '+639176210029', 'Rizal Blvd, Dumaguete City, Negros Oriental'),
    (30, 'd2000000-0000-4000-8000-000000000030', 'Enrique Rafael Tolentino', 'enrique.tolentino@sinagapparel.ph',   '+639176210030', 'Sabang, Lipa City, Batangas'),
    (31, 'd2000000-0000-4000-8000-000000000031', 'Marisol Joy Pascual',      'marisol.pascual@sinagapparel.ph',     '+639176210031', 'Concepcion, Marikina City, Metro Manila'),
    (32, 'd2000000-0000-4000-8000-000000000032', 'Diego Fernando Concepcion','diego.concepcion@sinagapparel.ph',    '+639176210032', 'BF Homes, Paranaque City, Metro Manila'),
    (33, 'd2000000-0000-4000-8000-000000000033', 'Hannah Camille Dizon',     'hannah.dizon@sinagapparel.ph',        '+639176210033', 'Laoag City, Ilocos Norte'),
    (34, 'd2000000-0000-4000-8000-000000000034', 'Carlo Vincent Morales',    'carlo.morales@sinagapparel.ph',       '+639176210034', 'Divisoria, Cagayan de Oro, Misamis Oriental'),
    (35, 'd2000000-0000-4000-8000-000000000035', 'Bea Angelika Evangelista', 'bea.evangelista@sinagapparel.ph',     '+639176210035', 'Ermita, Manila, Metro Manila'),
    (36, 'd2000000-0000-4000-8000-000000000036', 'Katrina Louise De Leon',   'katrina.deleon@sinagapparel.ph',      '+639176210036', 'Almanza, Las Pinas City, Metro Manila'),
    (37, 'd2000000-0000-4000-8000-000000000037', 'Marco Antonio Santiago',   'marco.santiago@sinagapparel.ph',      '+639176210037', 'Guinhawa, Malolos, Bulacan'),
    (38, 'd2000000-0000-4000-8000-000000000038', 'Rhea Denise Padilla',      'rhea.padilla@sinagapparel.ph',        '+639176210038', 'Pansol, Calamba City, Laguna'),
    (39, 'd2000000-0000-4000-8000-000000000039', 'Christian Paul Gonzaga',   'christian.gonzaga@sinagapparel.ph',   '+639176210039', 'Rizal St, Silay City, Negros Occidental'),
    (40, 'd2000000-0000-4000-8000-000000000040', 'Samantha Nicole Roxas',    'samantha.roxas@sinagapparel.ph',      '+639176210040', 'San Lorenzo Village, Makati, Metro Manila'),
    (41, 'd2000000-0000-4000-8000-000000000041', 'Eduardo Jose Manalo',      'eduardo.manalo@sinagapparel.ph',      '+639176210041', 'Kumintang, Batangas City, Batangas'),
    (42, 'd2000000-0000-4000-8000-000000000042', 'Clarisse Mae Sarmiento',   'clarisse.sarmiento@sinagapparel.ph',  '+639176210042', 'Kapitolyo, Pasig City, Metro Manila');

  insert into public.customers (id, organization_id, auth_user_id, full_name, email, phone, delivery_address, created_at)
  select cust_id, c_org, null, full_name, email, phone, jsonb_build_object('address', address),
    '2023-01-01 08:00:00+08'::timestamptz + ((idx - 1) || ' days')::interval
  from _ag_sin_cust on conflict (id) do nothing;

  create temp table _ag_sin_var (
    vidx integer primary key, variant_id uuid not null, product_name text not null, size_label text not null, unit_price numeric not null
  ) on commit drop;

  insert into _ag_sin_var
  select row_number() over (order by pv.price asc, p.name asc, pv.size_grams asc, pv.id asc),
    pv.id, p.name, coalesce(nullif(btrim(pv.size_label), ''), 'Standard'), pv.price
  from public.product_variants pv join public.products p on p.id = pv.product_id
  where p.organization_id = c_org and pv.organization_id = c_org and p.is_active = true and pv.is_active = true and pv.price between 800 and 4500;
  select count(*) into v_var_cnt from _ag_sin_var;

  create temp table _ag_sin_ord (
    rn integer primary key, order_id uuid not null, order_number text not null,
    customer_id uuid not null, cust_name text not null, cust_phone text not null, cust_addr text not null,
    placed_at timestamptz not null, status text not null, channel text not null, pay_method text not null, pay_status text not null,
    v1_id uuid not null, v1_prod text not null, v1_lbl text not null, v1_price numeric not null,
    v2_id uuid, v2_prod text, v2_lbl text, v2_price numeric, subtotal numeric not null, shipping_fee numeric not null
  ) on commit drop;

  with months as (
    select gs as m_idx, ('2023-01-01'::date + (gs || ' months')::interval)::date as m_start,
      extract(year from ('2023-01-01'::date + (gs || ' months')::interval))::int as yr,
      extract(month from ('2023-01-01'::date + (gs || ' months')::interval))::int as mo
    from generate_series(0, 41) gs
  ),
  monthly_counts as (
    select m_idx, m_start, yr, mo,
      least(58, greatest(15, round((case yr when 2023 then 18 when 2024 then 22 when 2025 then 27 else 33 end)
        * (case when mo in (2,3) then 0.82 when mo in (11,12) then 1.32 when mo = 10 then 1.12 when mo in (6,7) then 1.03 else 0.97 end))::int)) as n_orders
    from months
  ),
  expanded as (
    select row_number() over (order by mc.m_start, s.seq)::int as rn, mc.m_start, mc.n_orders, s.seq,
      ('x' || substr(md5('sin-cust|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_cust,
      ('x' || substr(md5('sin-time|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_time,
      ('x' || substr(md5('sin-stat|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_stat,
      ('x' || substr(md5('sin-item|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_item
    from monthly_counts mc cross join lateral generate_series(1, mc.n_orders) as s(seq)
  ),
  prepared as (
    select e.rn,
      (substr(md5('seed-4y|sinag|ord|' || e.rn), 1, 8) || '-' || substr(md5('seed-4y|sinag|ord|' || e.rn), 9, 4) || '-4' || substr(md5('seed-4y|sinag|ord|' || e.rn), 14, 3) || '-8' || substr(md5('seed-4y|sinag|ord|' || e.rn), 18, 3) || '-' || substr(md5('seed-4y|sinag|ord|' || e.rn), 21, 12))::uuid as order_id,
      case when abs(e.h_cust) % 100 < 3 then 1 + (abs(e.h_cust / 100) % 2) else 3 + (abs(e.h_cust) % 40) end as cust_idx,
      ((e.m_start + ((least(27, floor(((e.seq - 1)::numeric / greatest(1, e.n_orders)) * 27)))::int || ' days')::interval)::timestamp
        + ((9 + (abs(e.h_time) % 12)) || ' hours')::interval + ((abs(e.h_time / 13) % 60) || ' minutes')::interval) at time zone 'Asia/Manila' as placed_at,
      case when abs(e.h_stat) % 100 < 7 then 'cancelled' else 'delivered' end as status,
      'direct'::text as channel,
      case when abs(e.h_stat) % 100 < 7 then 'cod' else (array['gcash', 'maya', 'card', 'cod'])[1 + (abs(e.h_stat / 10) % 4)] end as pay_method,
      1 + (abs(e.h_item) % v_var_cnt) as vidx1,
      1 + ((abs(e.h_item) + 1 + (abs(e.h_item / 7) % greatest(1, v_var_cnt - 1))) % v_var_cnt) as vidx2,
      (abs(e.h_item / 31) % 10 < 2) as want_second
    from expanded e
  )
  insert into _ag_sin_ord
  select p.rn, p.order_id, '', c.cust_id, c.full_name, c.phone, c.address, p.placed_at, p.status, p.channel, p.pay_method,
    case when p.status = 'delivered' then 'paid' else 'pending' end,
    v1.variant_id, v1.product_name, v1.size_label, v1.unit_price,
    case when p.want_second and v2.variant_id <> v1.variant_id and (v1.unit_price + v2.unit_price) <= 5800 then v2.variant_id else null end,
    case when p.want_second and v2.variant_id <> v1.variant_id and (v1.unit_price + v2.unit_price) <= 5800 then v2.product_name else null end,
    case when p.want_second and v2.variant_id <> v1.variant_id and (v1.unit_price + v2.unit_price) <= 5800 then v2.size_label else null end,
    case when p.want_second and v2.variant_id <> v1.variant_id and (v1.unit_price + v2.unit_price) <= 5800 then v2.unit_price else null end,
    v1.unit_price + case when p.want_second and v2.variant_id <> v1.variant_id and (v1.unit_price + v2.unit_price) <= 5800 then v2.unit_price else 0 end,
    case when (v1.unit_price + case when p.want_second and v2.variant_id <> v1.variant_id and (v1.unit_price + v2.unit_price) <= 5800 then v2.unit_price else 0 end) >= 3000 then 0 else 180 end
  from prepared p join _ag_sin_cust c on c.idx = p.cust_idx join _ag_sin_var v1 on v1.vidx = p.vidx1 join _ag_sin_var v2 on v2.vidx = p.vidx2;

  for r_ord in select rn, order_id, placed_at from _ag_sin_ord order by rn loop
    v_ymd := to_char(r_ord.placed_at at time zone 'Asia/Manila', 'YYYYMMDD');
    v_salt := 0;
    loop
      v_ref := 'SIN-' || v_ymd || '-' || upper(substr(md5('sinag|' || v_ymd || '|' || r_ord.rn::text || '|' || v_salt::text), 1, 8));
      exit when not exists (select 1 from _ag_sin_ord g where g.order_number = v_ref and g.rn <> r_ord.rn)
            and not exists (select 1 from public.orders o where o.order_number = v_ref and o.id <> r_ord.order_id);
      v_salt := v_salt + 1;
    end loop;
    update _ag_sin_ord set order_number = v_ref where rn = r_ord.rn;
  end loop;

  insert into public.orders (id, organization_id, customer_id, order_number, status, channel, subtotal, discount_amount, shipping_fee, shipping_address, placed_at, updated_at)
  select order_id, c_org, customer_id, order_number, status, channel, subtotal, 0, shipping_fee,
    jsonb_build_object('name', cust_name, 'phone', cust_phone, 'address', cust_addr), placed_at, placed_at + interval '3 days'
  from _ag_sin_ord on conflict (id) do nothing;

  insert into public.order_items (id, organization_id, order_id, product_variant_id, product_name, variant_label, quantity, unit_price)
  select (substr(md5('seed-4y|sinag|oi1|' || rn), 1, 8) || '-' || substr(md5('seed-4y|sinag|oi1|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|sinag|oi1|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|sinag|oi1|' || rn), 18, 3) || '-' || substr(md5('seed-4y|sinag|oi1|' || rn), 21, 12))::uuid,
    c_org, order_id, v1_id, v1_prod, v1_lbl, 1, v1_price
  from _ag_sin_ord on conflict do nothing;

  insert into public.order_items (id, organization_id, order_id, product_variant_id, product_name, variant_label, quantity, unit_price)
  select (substr(md5('seed-4y|sinag|oi2|' || rn), 1, 8) || '-' || substr(md5('seed-4y|sinag|oi2|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|sinag|oi2|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|sinag|oi2|' || rn), 18, 3) || '-' || substr(md5('seed-4y|sinag|oi2|' || rn), 21, 12))::uuid,
    c_org, order_id, v2_id, v2_prod, v2_lbl, 1, v2_price
  from _ag_sin_ord where v2_id is not null on conflict do nothing;

  insert into public.payments (id, organization_id, order_id, payment_method, status, amount, created_at)
  select (substr(md5('seed-4y|sinag|pay|' || rn), 1, 8) || '-' || substr(md5('seed-4y|sinag|pay|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|sinag|pay|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|sinag|pay|' || rn), 18, 3) || '-' || substr(md5('seed-4y|sinag|pay|' || rn), 21, 12))::uuid,
    c_org, order_id, pay_method, pay_status, subtotal + shipping_fee, placed_at
  from _ag_sin_ord on conflict (id) do nothing;

  insert into public.deliveries (id, organization_id, order_id, status, created_at)
  select (substr(md5('seed-4y|sinag|del|' || rn), 1, 8) || '-' || substr(md5('seed-4y|sinag|del|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|sinag|del|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|sinag|del|' || rn), 18, 3) || '-' || substr(md5('seed-4y|sinag|del|' || rn), 21, 12))::uuid,
    c_org, order_id, 'delivered', placed_at + interval '3 days'
  from _ag_sin_ord g where g.status = 'delivered' and not exists (select 1 from public.deliveries d where d.order_id = g.order_id)
  on conflict (id) do nothing;
end $$;

-- ============================================================================
-- 3. PINOYTECH SOLUTIONS BACKFILL (pinoytech.* mirror)
-- ============================================================================
do $$
declare
  v_user_id  uuid;
  r_ord      record;
  v_yyyy     text;
  v_salt     integer;
  v_ref      text;
begin
  select coalesce((select id from pinoytech.profiles order by created_at asc limit 1), '00000000-0000-4000-8000-000000000001'::uuid) into v_user_id;

  insert into pinoytech.products (id, sku, name, category, price, stock, description, specs, eligible, bundle, components, warranty, accent, image, low_stock) values
    ('pro-ptz-dome-camera',         null,     'PinoyTech Pro PTZ Dome Camera',         'Smart Cameras',  6499,  18, 'Professional pan, tilt, and zoom monitoring for wide indoor and outdoor coverage.', array['Pan, tilt, and zoom', 'High-definition video', 'Night vision', 'Remote monitoring'], true,  false, null, 12, 'blue',   '/products/pro-ptz-dome-camera.png', false),
    ('dual-lens-wifi-ptz-camera',   null,     'PinoyTech Dual-Lens Wi-Fi PTZ Camera',    'Smart Cameras',  3299,  14, 'Dual-lens Wi-Fi security with floodlights, two-way viewing, and flexible coverage.', array['Dual-lens viewing', 'Wi-Fi connectivity', 'Built-in floodlights', 'Pan and tilt control'], true, false, null, 12, 'indigo', '/products/dual-lens-wifi-ptz-camera.png', false),
    ('wifi-smart-plug',             null,     'PinoyTech Wi-Fi Smart Plug',             'Smart Plugs',    499,   8,  'Simple app-based control for everyday appliances, schedules, and home routines.',     array['Wi-Fi control', 'App scheduling', 'Voice control', 'Compact socket design'], false, false, null, 12, 'teal', '/products/wifi-smart-plug.png', true),
    ('smart-rgb-led-bulb',          null,     'PinoyTech Smart RGB LED Bulb',          'Smart Lighting', 699,   24, 'App-controlled color lighting with adjustable brightness and easy scheduling.',      array['RGB color lighting', 'Adjustable brightness', 'App control', 'Lighting schedules'], false, false, null, 12, 'amber', '/products/smart-rgb-led-bulb.png', false),
    ('home-security-starter-bundle',null,     'PinoyTech Home Security Starter Bundle','Bundles',        5999,  7,  'An essential security set for monitoring entrances, movement, and activity at home.', array['Security camera', 'Door and window sensors', 'Motion sensor', 'Control hub'], true, true, null, 12, 'violet', '/products/home-security-starter-bundle.png', false),
    ('complete-smart-home-bundle',  null,     'PinoyTech Complete Smart Home Bundle',  'Bundles',        14999, 0,  'A complete connected-home set for lighting, security, sensing, and central control.', array['Smart wall switches', 'Control hub', 'Security cameras', 'Sensors and smart speaker'], true, true, null, 12, 'rose', '/products/complete-smart-home-bundle.png', false),
    ('indoor-mini',                 'PT-C03', 'PinoyTech Indoor Mini Camera',          'Smart Cameras',  1599,  22, 'Check on pets and indoor spaces from your phone.',                                  array['1080p video', 'Two-way audio', 'Privacy mode'], true, false, null, 12, 'blue', '/products/indoor-mini.webp', false),
    ('video-doorbell',              'PT-C04', 'PinoyTech Video Doorbell',              'Smart Cameras',  2799,  9,  'See visitors and answer the door remotely.',                                        array['1440p video', 'Motion notifications', 'Rechargeable battery'], true, false, null, 12, 'blue', '/products/video-doorbell.webp', false),
    ('outdoor-spotlight',           'PT-C05', 'PinoyTech Outdoor Spotlight Camera',    'Smart Cameras',  3899,  6,  'Light up outdoor activity as it happens.',                                          array['2K video', 'IP65 housing', 'Motion-activated spotlight'], true, false, null, 24, 'blue', '/products/outdoor-spotlight.webp', false),
    ('tunable-bulb',                'PT-L02', 'PinoyTech Tunable White Bulb',          'Smart Lighting', 549,   30, 'Shift from warm evening light to crisp task lighting.',                             array['E27 base', '9 W', '2700-6500 K'], false, false, null, 12, 'blue', '/products/tunable-bulb.webp', false),
    ('smart-hub',                   'PT-S03', 'PinoyTech Smart Home Hub',              'Sensors & Hubs', 1899,  8,  'Connect compatible sensors and coordinate home routines.',                          array['Zigbee 3.0', 'Ethernet', 'Local routines'], false, false, null, 12, 'blue', '/products/smart-hub.webp', false)
  on conflict (id) do nothing;

  create temp table _ag_pt_cust (
    idx integer primary key, full_name text not null, email text not null, mobile text not null,
    street text not null, barangay text not null, city text not null, province text not null, zip text not null
  ) on commit drop;

  insert into _ag_pt_cust values
    ( 1, 'Luke Cabellon',            'lukemarl.cabellon@client.pinoytech.ph',   '09175551001', '18 Lacson St',          'Mandalagan',    'Bacolod City',  'Negros Occidental', '6100'),
    ( 2, 'Jet Michael Perez',        'perez.jetmichael@client.pinoytech.ph',    '09175551002', '42 Ayala Ave',          'Bel-Air',       'Makati City',   'Metro Manila',      '1209'),
    ( 3, 'Maria Clara Santos',       'mariaclara.santos@client.pinoytech.ph',   '09175551003', '310 Katipunan Ave',     'Loyola Heights','Quezon City',   'Metro Manila',      '1108'),
    ( 4, 'Juan Carlos Reyes',        'juancarlos.reyes@client.pinoytech.ph',    '09175551004', '25 Emerald Ave',        'San Antonio',   'Pasig City',    'Metro Manila',      '1605'),
    ( 5, 'Sofia Isabel Mendoza',     'sofia.mendoza@client.pinoytech.ph',       '09175551005', '12 Bonifacio High St',  'Fort Bonifacio','Taguig City',   'Metro Manila',      '1634'),
    ( 6, 'Rafael Antonio Bautista',  'rafael.bautista@client.pinoytech.ph',     '09175551006', '101 Session Rd',        'Kabayanihan',   'Baguio City',   'Benguet',           '2600'),
    ( 7, 'Camille Rose Villanueva',  'camille.villanueva@client.pinoytech.ph',  '09175551007', '104 IT Park',           'Apas',          'Cebu City',     'Cebu',              '6000'),
    ( 8, 'Gabriel Miguel Ramos',     'gabriel.ramos@client.pinoytech.ph',       '09175551008', '15 Benigno Aquino Ave', 'Mandurriao',    'Iloilo City',   'Iloilo',            '5000'),
    ( 9, 'Andrea Nicole Garcia',     'andrea.garcia@client.pinoytech.ph',       '09175551009', '44 JP Laurel Ave',      'Bajada',        'Davao City',    'Davao del Sur',     '8000'),
    (10, 'Paolo Enriquez Cruz',      'paolo.cruz@client.pinoytech.ph',          '09175551010', '50 Paseo de Roxas',     'San Lorenzo',   'Makati City',   'Metro Manila',      '1223'),
    (11, 'Bianca Mae Torres',        'bianca.torres@client.pinoytech.ph',       '09175551011', '88 Ortigas Ave',        'Greenhills',    'San Juan',      'Metro Manila',      '1502'),
    (12, 'Mateo Luis Aquino',        'mateo.aquino@client.pinoytech.ph',        '09175551012', '55 Shaw Blvd',          'Wack-Wack',     'Mandaluyong',   'Metro Manila',      '1555'),
    (13, 'Clarissa Joy Navarro',     'clarissa.navarro@client.pinoytech.ph',    '09175551013', '65 Circumferential Rd', 'Taculing',      'Bacolod City',  'Negros Occidental', '6100'),
    (14, 'Lorenzo Jose Castillo',    'lorenzo.castillo@client.pinoytech.ph',    '09175551014', '19 Roxas Blvd',         'Ermita',        'Manila',        'Metro Manila',      '1000'),
    (15, 'Patricia Anne Mercado',    'patricia.mercado@client.pinoytech.ph',    '09175551015', '11 Nuvali Blvd',        'Santo Domingo', 'Santa Rosa',    'Laguna',            '4026'),
    (16, 'Daniel Victor Pangilinan', 'daniel.pangilinan@client.pinoytech.ph',   '09175551016', '77 MacArthur Hwy',      'Balibago',      'Angeles City',  'Pampanga',          '2009'),
    (17, 'Katerina Grace David',     'katerina.david@client.pinoytech.ph',      '09175551017', '22 Quezon Ave',         'Poblacion',     'San Fernando',  'La Union',          '2500'),
    (18, 'Miguel Angelo Del Rosario','miguel.delrosario@client.pinoytech.ph',  '09175551018', '28 Alabang-Zapote Rd',  'Alabang',       'Muntinlupa',    'Metro Manila',      '1780'),
    (19, 'Gabriela Therese Soriano', 'gabriela.soriano@client.pinoytech.ph',    '09175551019', '88 Burgos Ave',         'Villamonte',    'Bacolod City',  'Negros Occidental', '6100'),
    (20, 'Nico Sebastian Ramirez',   'nico.ramirez@client.pinoytech.ph',        '09175551020', '7 Rizal St',            'Zone 4',        'Talisay City',  'Negros Occidental', '6115'),
    (21, 'Teresa Mae Flores',        'teresa.flores@client.pinoytech.ph',       '09175551021', '14 Leonard Wood Rd',    'Cabinet Hill',  'Baguio City',   'Benguet',           '2600'),
    (22, 'Anton Dominic Magbanua',   'anton.magbanua@client.pinoytech.ph',      '09175551022', '120 Ayala Business Pk', 'Mabolo',        'Cebu City',     'Cebu',              '6000'),
    (23, 'Celeste Marie Ocampo',     'celeste.ocampo@client.pinoytech.ph',      '09175551023', '22 Araneta St',         'Singcang',      'Bacolod City',  'Negros Occidental', '6100'),
    (24, 'Victor Emmanuel Alcaraz',  'victor.alcaraz@client.pinoytech.ph',      '09175551024', '32 McKinley Pkwy',      'Fort Bonifacio','Taguig City',   'Metro Manila',      '1634'),
    (25, 'Lourdes Elena Lim',        'lourdes.lim@client.pinoytech.ph',         '09175551025', '200 Tomas Morato',      'Sacred Heart',  'Quezon City',   'Metro Manila',      '1103'),
    (26, 'Jerome Patrick Fernandez', 'jerome.fernandez@client.pinoytech.ph',    '09175551026', '15 Luna St',            'Poblacion',     'Iloilo City',   'Iloilo',            '5000'),
    (27, 'Isabel Cristina Velasco',  'isabel.velasco@client.pinoytech.ph',      '09175551027', '16 Estrella St',        'Poblacion',     'Makati City',   'Metro Manila',      '1210'),
    (28, 'Tristan Jude Uy',          'tristan.uy@client.pinoytech.ph',          '09175551028', '8 Gov Cuenco Ave',      'Banilad',       'Cebu City',     'Cebu',              '6000'),
    (29, 'Noemi Beatrice Salazar',   'noemi.salazar@client.pinoytech.ph',       '09175551029', '9 Mabini St',           'Barangay 3',    'Silay City',    'Negros Occidental', '6116'),
    (30, 'Enrique Rafael Tolentino', 'enrique.tolentino@client.pinoytech.ph',   '09175551030', '40 CM Recto Ave',       'Sabang',        'Lipa City',     'Batangas',          '4217'),
    (31, 'Marisol Joy Pascual',      'marisol.pascual@client.pinoytech.ph',     '09175551031', '12 Bayan-Bayanan',      'Concepcion Uno','Marikina City', 'Metro Manila',      '1807'),
    (32, 'Diego Fernando Concepcion','diego.concepcion@client.pinoytech.ph',    '09175551032', '90 Aguirre Ave',        'BF Homes',      'Paranaque',     'Metro Manila',      '1720'),
    (33, 'Hannah Camille Dizon',     'hannah.dizon@client.pinoytech.ph',        '09175551033', '55 Sumulong Hwy',       'Mayamot',       'Antipolo',      'Rizal',             '1870'),
    (34, 'Carlo Vincent Morales',    'carlo.morales@client.pinoytech.ph',       '09175551034', '24 Velez St',           'Barangay 12',   'Cagayan de Oro','Misamis Oriental',  '9000'),
    (35, 'Bea Angelika Evangelista', 'bea.evangelista@client.pinoytech.ph',     '09175551035', '18 Taft Ave',           'Malate',        'Manila',        'Metro Manila',      '1004'),
    (36, 'Katrina Louise De Leon',   'katrina.deleon@client.pinoytech.ph',      '09175551036', '33 Alabang-Zapote',     'Pamplona',      'Las Pinas',     'Metro Manila',      '1740'),
    (37, 'Marco Antonio Santiago',   'marco.santiago@client.pinoytech.ph',      '09175551037', '17 Paseo del Congreso', 'Catmon',        'Malolos',       'Bulacan',           '3000'),
    (38, 'Rhea Denise Padilla',      'rhea.padilla@client.pinoytech.ph',        '09175551038', '61 National Hwy',       'Halang',        'Calamba',       'Laguna',            '4027'),
    (39, 'Christian Paul Gonzaga',   'christian.gonzaga@client.pinoytech.ph',   '09175551039', '35 Lacson St',          'Barangay 17',   'Bacolod City',  'Negros Occidental', '6100'),
    (40, 'Samantha Nicole Roxas',    'samantha.roxas@client.pinoytech.ph',      '09175551040', '21 Chino Roces Ave',    'San Lorenzo',   'Makati City',   'Metro Manila',      '1231'),
    (41, 'Eduardo Jose Manalo',      'eduardo.manalo@client.pinoytech.ph',      '09175551041', '14 P Burgos St',        'Poblacion',     'Batangas City', 'Batangas',          '4200'),
    (42, 'Clarisse Mae Sarmiento',   'clarisse.sarmiento@client.pinoytech.ph',  '09175551042', '10 Capitol Commons',    'Oranbo',        'Pasig City',    'Metro Manila',      '1600');

  create temp table _ag_pt_ord (
    rn integer primary key, order_id text not null, cust_name text not null, cust_email text not null, cust_mobile text not null,
    street text not null, barangay text not null, city text not null, province text not null, zip text not null,
    customer_type text not null, delivery_method text not null, delivery_fee integer not null, payment_method text not null,
    paid boolean not null, status text not null, created_at timestamptz not null,
    prod_id text not null, prod_name text not null, unit_price integer not null, qty integer not null,
    install_flag boolean not null, install_date date, install_slot text, install_property text
  ) on commit drop;

  with months as (
    select gs as m_idx, ('2023-01-01'::date + (gs || ' months')::interval)::date as m_start,
      extract(year from ('2023-01-01'::date + (gs || ' months')::interval))::int as yr,
      extract(month from ('2023-01-01'::date + (gs || ' months')::interval))::int as mo
    from generate_series(0, 41) gs
  ),
  monthly_counts as (
    select m_idx, m_start, yr, mo,
      least(68, greatest(20, round((case yr when 2023 then 24 when 2024 then 30 when 2025 then 37 else 46 end)
        * (case when mo in (2,3) then 0.82 when mo in (11,12) then 1.32 when mo = 10 then 1.12 when mo in (6,7) then 1.04 else 0.97 end))::int)) as n_orders
    from months
  ),
  expanded as (
    select row_number() over (order by mc.m_start, s.seq)::int as rn, mc.m_start, mc.n_orders, s.seq,
      ('x' || substr(md5('pt-cust|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_cust,
      ('x' || substr(md5('pt-time|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_time,
      ('x' || substr(md5('pt-stat|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_stat,
      ('x' || substr(md5('pt-tier|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_tier
    from monthly_counts mc cross join lateral generate_series(1, mc.n_orders) as s(seq)
  ),
  shaped as (
    select e.rn,
      case when abs(e.h_cust) % 100 < 3 then 1 + (abs(e.h_cust / 100) % 2) else 3 + (abs(e.h_cust) % 40) end as cust_idx,
      ((e.m_start + ((least(27, floor(((e.seq - 1)::numeric / greatest(1, e.n_orders)) * 27)))::int || ' days')::interval)::timestamp
        + ((8 + (abs(e.h_time) % 12)) || ' hours')::interval + ((abs(e.h_time / 13) % 60) || ' minutes')::interval) at time zone 'Asia/Manila' as created_at,
      (abs(e.h_stat) % 100 >= 7) as paid,
      case when abs(e.h_stat) % 100 < 7 then 'Cancelled' else 'Completed' end as status,
      case when abs(e.h_stat / 10) % 4 = 0 then 'Express' else 'Standard' end as del_method,
      case when abs(e.h_stat) % 100 < 7 then 'Cash on Delivery' when abs(e.h_stat / 20) % 3 = 0 then 'Cash on Delivery' else 'GCash' end as pay_method,
      abs(e.h_tier) % 100 as tier_pct, abs(e.h_tier / 100) % 10 as sub_pick
    from expanded e
  ),
  baskets as (
    select s.*,
      case
        when s.tier_pct < 56 then case (s.sub_pick % 5) when 0 then 'tunable-bulb' when 1 then 'indoor-mini' when 2 then 'smart-hub' when 3 then 'video-doorbell' else 'outdoor-spotlight' end
        when s.tier_pct < 91 then case (s.sub_pick % 3) when 0 then 'home-security-starter-bundle' when 1 then 'pro-ptz-dome-camera' else 'complete-smart-home-bundle' end
        else case (s.sub_pick % 4) when 0 then 'pro-ptz-dome-camera' else 'complete-smart-home-bundle' end
      end as prod_id,
      case
        when s.tier_pct < 56 then case when (s.sub_pick % 5) = 0 then 2 else 1 end
        when s.tier_pct < 91 then 1
        else case (s.sub_pick % 4) when 0 then 3 when 1 then 2 when 2 then 4 else 8 end
      end as qty
    from shaped s
  )
  insert into _ag_pt_ord
  select b.rn, '', c.full_name, c.email, c.mobile, c.street, c.barangay, c.city, c.province, c.zip,
    case when b.tier_pct >= 91 then 'Business' else 'Individual' end,
    b.del_method, case when b.del_method = 'Express' then 149 else 0 end,
    b.pay_method, b.paid, b.status, b.created_at,
    p.id, p.name, p.price, b.qty, p.eligible,
    case when p.eligible then (b.created_at at time zone 'Asia/Manila')::date + 5 else null end,
    case when p.eligible then (array['9:00 AM - 12:00 PM', '1:00 PM - 4:00 PM', '4:00 PM - 6:00 PM'])[1 + (b.rn % 3)] else null end,
    case when p.eligible then (case when b.tier_pct >= 91 then 'Small Business' else 'Homeowner' end) else null end
  from baskets b join _ag_pt_cust c on c.idx = b.cust_idx join pinoytech.products p on p.id = b.prod_id;

  for r_ord in select rn, created_at from _ag_pt_ord order by rn loop
    v_yyyy := to_char(r_ord.created_at at time zone 'Asia/Manila', 'YYYY');
    v_salt := 0;
    loop
      v_ref := 'PT-' || v_yyyy || '-' || upper(substr(md5('pinoytech|' || to_char(r_ord.created_at at time zone 'Asia/Manila', 'YYYYMMDD') || '|' || r_ord.rn::text || '|' || v_salt::text), 1, 8));
      exit when not exists (select 1 from _ag_pt_ord g where g.order_id = v_ref and g.rn <> r_ord.rn)
            and not exists (select 1 from pinoytech.orders o where o.id = v_ref and o.request_id <> ('REQ-' || v_ref));
      v_salt := v_salt + 1;
    end loop;
    update _ag_pt_ord set order_id = v_ref where rn = r_ord.rn;
  end loop;

  insert into pinoytech.orders (
    id, user_id, request_id, email, delivery_method, delivery_fee, payment_method,
    paid, status, contact_name, contact_email, contact_mobile, customer_type,
    street, barangay, city, province, zip, install_date, install_slot,
    install_property, install_notes, created_at
  )
  select order_id, v_user_id, 'REQ-' || order_id, cust_email, delivery_method, delivery_fee, payment_method,
    paid, status, cust_name, cust_email, cust_mobile, customer_type,
    street, barangay, city, province, zip, install_date, install_slot,
    install_property, 'Historical order record', created_at
  from _ag_pt_ord on conflict (id) do nothing;

  insert into pinoytech.order_items (
    id, order_id, product_id, product_name, unit_price, qty, selected_option, installation
  )
  select (substr(md5('seed-4y|pt|oi|' || rn), 1, 8) || '-' || substr(md5('seed-4y|pt|oi|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|pt|oi|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|pt|oi|' || rn), 18, 3) || '-' || substr(md5('seed-4y|pt|oi|' || rn), 21, 12))::uuid,
    order_id, prod_id, prod_name, unit_price, qty, 'Standard', install_flag
  from _ag_pt_ord on conflict (id) do nothing;
end $$;

commit;

-- ============================================================================
-- VERIFICATION IN AGILA CORP (direct mirror tables)
-- ============================================================================
with all_orders as (
  select org.name as source_org, o.placed_at, o.status, coalesce(o.total_amount, 0) as total_amount
  from public.orders o join public.organizations org on org.id = o.organization_id
  union all
  select 'PinoyTech Solutions'::text, o.created_at, o.status, coalesce(t.sub, 0) + o.delivery_fee
  from pinoytech.orders o
  left join lateral (select sum(i.qty * i.unit_price) as sub from pinoytech.order_items i where i.order_id = o.id) t on true
)
select
  source_org,
  extract(year from placed_at at time zone 'Asia/Manila')::int as yr,
  count(*)                                                     as total_orders,
  count(*) filter (where lower(status) !~ 'cancel|refund|void') as active_orders,
  sum(total_amount) filter (where lower(status) !~ 'cancel|refund|void') as active_revenue_php
from all_orders
group by 1, 2
order by 2, active_revenue_php desc;
