-- ============================================================================
-- seed_sinag_4y.sql
-- Sinag Apparel (wjkzsvanblyeepaujugd.supabase.co)
-- 42 months of deterministic historical orders: Jan 2023 through Jun 2026
-- (Strictly < '2026-07-01'; does NOT overlap existing Jul-Dec 2026 data)
-- Ref format: SIN-YYYYMMDD-8HEX  (no 'SAMPLE' anywhere)
-- Safe to re-run (deterministic IDs + ON CONFLICT DO NOTHING)
-- ============================================================================
begin;

do $$
declare
  c_org      constant uuid := '56e2dbe7-fc31-42a7-9861-8421924e29db';
  v_var_cnt  integer;
  r_ord      record;
  v_ymd      text;
  v_salt     integer;
  v_ref      text;
begin
  if not exists (select 1 from public.organizations where id = c_org) then
    raise exception 'Organization Sinag Apparel (%) not found in this database.', c_org;
  end if;

  -- 1. Ensure real apparel suppliers, products & size variants exist
  insert into public.suppliers (id, organization_id, name, contact_name, email, phone, address, notes, is_active) values
    ('56e20001-0000-4000-8000-000000000001', c_org, 'Vigan Abel Weavers Guild', 'Elena Marcos', 'guild@viganabel.ph', '+63 917 510 1122', 'Vigan City, Ilocos Sur', 'materials: Inabel Cotton, Binakol | lead_time: 7 days | Traditional Ilocos handloom partners', true),
    ('56e20001-0000-4000-8000-000000000002', c_org, 'Iloilo Hablon Cooperative', 'Rosa Villanueva', 'coop@iloilohablon.ph', '+63 917 510 3344', 'Miagao, Iloilo', 'materials: Hablon, Pina Silk | lead_time: 10 days | Panay handwoven textiles', true),
    ('56e20001-0000-4000-8000-000000000003', c_org, 'Lake Sebu T''nalak Collective', 'Lita Dulay', 'collective@lakesebu.ph', '+63 917 510 5566', 'Lake Sebu, South Cotabato', 'materials: T''nalak Abaca, Kalinga Cotton | lead_time: 14 days | Artisanal abaca weaves', true)
  on conflict (id) do nothing;

  insert into public.products (id, organization_id, supplier_id, name, slug, origin, roast_level, stock_quantity, low_stock_threshold, is_active) values
    ('56e20002-0000-4000-8000-000000000001', c_org, '56e20001-0000-4000-8000-000000000001', 'Inabel Floral Terno Top', 'inabel-floral-terno-top', 'Ilocos Region', 'Ternos', 24, 5, true),
    ('56e20002-0000-4000-8000-000000000002', c_org, '56e20001-0000-4000-8000-000000000002', 'Piña Barong Tagalog Shirt', 'pina-barong-tagalog-shirt', 'Western Visayas', 'Barongs', 18, 5, true),
    ('56e20002-0000-4000-8000-000000000003', c_org, '56e20001-0000-4000-8000-000000000001', 'Handwoven Inabel Blazer', 'handwoven-inabel-blazer', 'Ilocos Region', 'Outerwear', 15, 5, true),
    ('56e20002-0000-4000-8000-000000000004', c_org, '56e20001-0000-4000-8000-000000000001', 'Binakol Heritage Kimono', 'binakol-heritage-kimono', 'Ilocos Region', 'Outerwear', 20, 5, true),
    ('56e20002-0000-4000-8000-000000000005', c_org, '56e20001-0000-4000-8000-000000000002', 'Hablon Linen Wrap Skirt', 'hablon-linen-wrap-skirt', 'Western Visayas', 'Ternos', 22, 5, true),
    ('56e20002-0000-4000-8000-000000000006', c_org, '56e20001-0000-4000-8000-000000000001', 'Abel Iloko Heritage Scarf', 'abel-iloko-heritage-scarf', 'Ilocos Region', 'Accessories', 45, 10, true),
    ('56e20002-0000-4000-8000-000000000007', c_org, '56e20001-0000-4000-8000-000000000003', 'Kalinga Handwoven Table Runner', 'kalinga-handwoven-table-runner', 'Cordillera (CAR)', 'Home Textiles', 30, 8, true),
    ('56e20002-0000-4000-8000-000000000008', c_org, '56e20001-0000-4000-8000-000000000003', 'T''nalak Placemat Set', 'tnalak-placemat-set', 'Mindanao', 'Home Textiles', 28, 8, true)
  on conflict (id) do nothing;

  insert into public.product_variants (organization_id, product_id, size_grams, size_label, price, is_active)
  select c_org, p_id, s_idx, s_label, s_price, true
  from (values
    ('56e20002-0000-4000-8000-000000000001'::uuid, 1, 'S', 2400),
    ('56e20002-0000-4000-8000-000000000001'::uuid, 2, 'M', 2400),
    ('56e20002-0000-4000-8000-000000000001'::uuid, 3, 'L', 2400),
    ('56e20002-0000-4000-8000-000000000001'::uuid, 4, 'XL', 2550),
    ('56e20002-0000-4000-8000-000000000002'::uuid, 1, 'S', 4200),
    ('56e20002-0000-4000-8000-000000000002'::uuid, 2, 'M', 4200),
    ('56e20002-0000-4000-8000-000000000002'::uuid, 3, 'L', 4200),
    ('56e20002-0000-4000-8000-000000000002'::uuid, 4, 'XL', 4400),
    ('56e20002-0000-4000-8000-000000000003'::uuid, 1, 'S', 3450),
    ('56e20002-0000-4000-8000-000000000003'::uuid, 2, 'M', 3450),
    ('56e20002-0000-4000-8000-000000000003'::uuid, 3, 'L', 3450),
    ('56e20002-0000-4000-8000-000000000004'::uuid, 1, 'S', 2950),
    ('56e20002-0000-4000-8000-000000000004'::uuid, 2, 'M', 2950),
    ('56e20002-0000-4000-8000-000000000004'::uuid, 3, 'L', 2950),
    ('56e20002-0000-4000-8000-000000000005'::uuid, 1, 'S', 2890),
    ('56e20002-0000-4000-8000-000000000005'::uuid, 2, 'M', 2890),
    ('56e20002-0000-4000-8000-000000000005'::uuid, 3, 'L', 2890),
    ('56e20002-0000-4000-8000-000000000006'::uuid, 1, 'One Size', 890),
    ('56e20002-0000-4000-8000-000000000007'::uuid, 1, '35 x 180 cm', 1450),
    ('56e20002-0000-4000-8000-000000000008'::uuid, 1, 'Set of 4 (30 x 45 cm)', 1680)
  ) as v(p_id, s_idx, s_label, s_price)
  where not exists (
    select 1 from public.product_variants pv where pv.product_id = v.p_id and pv.size_label = v.s_label
  );

  -- 2. Build 42-customer Filipino repeat pool (no auth.users touched)
  create temp table _sin_cust_pool (
    idx integer primary key,
    cust_id uuid not null,
    full_name text not null,
    email text not null,
    phone text not null,
    address text not null
  ) on commit drop;

  insert into _sin_cust_pool (idx, cust_id, full_name, email, phone, address)
  values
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
  select
    cust_id, c_org, null, full_name, email, phone,
    jsonb_build_object('address', address),
    '2023-01-01 08:00:00+08'::timestamptz + ((idx - 1) || ' days')::interval
  from _sin_cust_pool
  on conflict (id) do nothing;

  create temp table _sin_var_pool (
    vidx integer primary key,
    variant_id uuid not null,
    product_name text not null,
    size_label text not null,
    unit_price numeric not null
  ) on commit drop;

  insert into _sin_var_pool (vidx, variant_id, product_name, size_label, unit_price)
  select
    row_number() over (order by pv.price asc, p.name asc, pv.size_grams asc, pv.id asc),
    pv.id, p.name, coalesce(nullif(btrim(pv.size_label), ''), 'Standard'), pv.price
  from public.product_variants pv
  join public.products p on p.id = pv.product_id
  where p.organization_id = c_org and pv.organization_id = c_org
    and p.is_active = true and pv.is_active = true
    and pv.price between 800 and 4500;

  select count(*) into v_var_cnt from _sin_var_pool;

  -- 3. Generate deterministic orders Jan 2023 - Jun 2026 (15-60/mo, P800-P6,000 baskets)
  create temp table _sin_gen_orders (
    rn integer primary key,
    order_id uuid not null,
    order_number text not null,
    customer_id uuid not null,
    cust_name text not null,
    cust_phone text not null,
    cust_addr text not null,
    placed_at timestamptz not null,
    status text not null,
    channel text not null,
    pay_method text not null,
    pay_status text not null,
    v1_id uuid not null,
    v1_prod text not null,
    v1_lbl text not null,
    v1_price numeric not null,
    v2_id uuid,
    v2_prod text,
    v2_lbl text,
    v2_price numeric,
    subtotal numeric not null,
    shipping_fee numeric not null
  ) on commit drop;

  with months as (
    select
      gs as m_idx,
      ('2023-01-01'::date + (gs || ' months')::interval)::date as m_start,
      extract(year  from ('2023-01-01'::date + (gs || ' months')::interval))::int as yr,
      extract(month from ('2023-01-01'::date + (gs || ' months')::interval))::int as mo
    from generate_series(0, 41) gs
  ),
  monthly_counts as (
    select
      m_idx, m_start, yr, mo,
      least(58, greatest(15, round(
        (case yr when 2023 then 18 when 2024 then 22 when 2025 then 27 else 33 end)
        * (case
            when mo in (2, 3)   then 0.82
            when mo in (11, 12) then 1.32
            when mo = 10        then 1.12
            when mo in (6, 7)   then 1.03
            else 0.97
          end)
      )::int)) as n_orders
    from months
  ),
  expanded as (
    select
      row_number() over (order by mc.m_start, s.seq)::int as rn,
      mc.m_start, mc.n_orders, s.seq,
      ('x' || substr(md5('sin-cust|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_cust,
      ('x' || substr(md5('sin-time|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_time,
      ('x' || substr(md5('sin-stat|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_stat,
      ('x' || substr(md5('sin-item|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_item
    from monthly_counts mc
    cross join lateral generate_series(1, mc.n_orders) as s(seq)
  ),
  prepared as (
    select
      e.rn,
      (substr(md5('seed-4y|sinag|ord|' || e.rn), 1, 8) || '-' || substr(md5('seed-4y|sinag|ord|' || e.rn), 9, 4) || '-4' || substr(md5('seed-4y|sinag|ord|' || e.rn), 14, 3) || '-8' || substr(md5('seed-4y|sinag|ord|' || e.rn), 18, 3) || '-' || substr(md5('seed-4y|sinag|ord|' || e.rn), 21, 12))::uuid as order_id,
      case
        when abs(e.h_cust) % 100 < 3 then 1 + (abs(e.h_cust / 100) % 2)
        else 3 + (abs(e.h_cust) % 40)
      end as cust_idx,
      (
        (e.m_start + ((least(27, floor(((e.seq - 1)::numeric / greatest(1, e.n_orders)) * 27)))::int || ' days')::interval)::timestamp
        + ((9 + (abs(e.h_time) % 12)) || ' hours')::interval
        + ((abs(e.h_time / 13) % 60) || ' minutes')::interval
      ) at time zone 'Asia/Manila' as placed_at,
      case when abs(e.h_stat) % 100 < 7 then 'cancelled' else 'delivered' end as status,
      case when abs(e.h_stat / 100) % 4 = 0 then 'pop-up' else 'direct' end as channel,
      case when abs(e.h_stat) % 100 < 7 then 'cod'
           else (array['gcash', 'maya', 'card', 'cod'])[1 + (abs(e.h_stat / 10) % 4)] end as pay_method,
      1 + (abs(e.h_item) % v_var_cnt) as vidx1,
      -- Second variant (~22% of orders) guaranteed distinct via offset & price cap <= P6,000
      1 + ((abs(e.h_item) + 1 + (abs(e.h_item / 7) % greatest(1, v_var_cnt - 1))) % v_var_cnt) as vidx2,
      (abs(e.h_item / 31) % 10 < 2) as want_second
    from expanded e
  )
  insert into _sin_gen_orders
  select
    p.rn, p.order_id, '',
    c.cust_id, c.full_name, c.phone, c.address,
    p.placed_at, p.status, p.channel, p.pay_method,
    case when p.status = 'delivered' then 'paid' else 'pending' end as pay_status,
    v1.variant_id, v1.product_name, v1.size_label, v1.unit_price,
    case when p.want_second and v2.variant_id <> v1.variant_id and (v1.unit_price + v2.unit_price) <= 5800 then v2.variant_id else null end,
    case when p.want_second and v2.variant_id <> v1.variant_id and (v1.unit_price + v2.unit_price) <= 5800 then v2.product_name else null end,
    case when p.want_second and v2.variant_id <> v1.variant_id and (v1.unit_price + v2.unit_price) <= 5800 then v2.size_label else null end,
    case when p.want_second and v2.variant_id <> v1.variant_id and (v1.unit_price + v2.unit_price) <= 5800 then v2.unit_price else null end,
    v1.unit_price + case when p.want_second and v2.variant_id <> v1.variant_id and (v1.unit_price + v2.unit_price) <= 5800 then v2.unit_price else 0 end as subtotal,
    case when (v1.unit_price + case when p.want_second and v2.variant_id <> v1.variant_id and (v1.unit_price + v2.unit_price) <= 5800 then v2.unit_price else 0 end) >= 3000 then 0 else 180 end as shipping_fee
  from prepared p
  join _sin_cust_pool c  on c.idx = p.cust_idx
  join _sin_var_pool  v1 on v1.vidx = p.vidx1
  join _sin_var_pool  v2 on v2.vidx = p.vidx2;

  -- Resolve deterministic SIN-YYYYMMDD-8HEX refs
  for r_ord in select rn, order_id, placed_at from _sin_gen_orders order by rn loop
    v_ymd := to_char(r_ord.placed_at at time zone 'Asia/Manila', 'YYYYMMDD');
    v_salt := 0;
    loop
      v_ref := 'SIN-' || v_ymd || '-' || upper(substr(md5('sinag|' || v_ymd || '|' || r_ord.rn::text || '|' || v_salt::text), 1, 8));
      exit when not exists (select 1 from _sin_gen_orders g where g.order_number = v_ref and g.rn <> r_ord.rn)
            and not exists (select 1 from public.orders o where o.order_number = v_ref and o.id <> r_ord.order_id);
      v_salt := v_salt + 1;
      if v_salt > 500 then raise exception 'Sinag ref collision loop exceeded for rn %', r_ord.rn; end if;
    end loop;
    update _sin_gen_orders set order_number = v_ref where rn = r_ord.rn;
  end loop;

  -- 4. Insert Orders, Order Items, Payments & Deliveries (total_amount/line_total are GENERATED ALWAYS)
  insert into public.orders
    (id, organization_id, customer_id, order_number, status, channel, subtotal, discount_amount, shipping_fee, shipping_address, placed_at, updated_at)
  select
    order_id, c_org, customer_id, order_number, status, channel, subtotal, 0, shipping_fee,
    jsonb_build_object('name', cust_name, 'phone', cust_phone, 'address', cust_addr),
    placed_at, placed_at + interval '3 days'
  from _sin_gen_orders
  on conflict (id) do nothing;

  insert into public.order_items
    (id, organization_id, order_id, product_variant_id, product_name, variant_label, quantity, unit_price)
  select
    (substr(md5('seed-4y|sinag|oi1|' || rn), 1, 8) || '-' || substr(md5('seed-4y|sinag|oi1|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|sinag|oi1|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|sinag|oi1|' || rn), 18, 3) || '-' || substr(md5('seed-4y|sinag|oi1|' || rn), 21, 12))::uuid,
    c_org, order_id, v1_id, v1_prod, v1_lbl, 1, v1_price
  from _sin_gen_orders
  on conflict (order_id, product_variant_id) do nothing;

  insert into public.order_items
    (id, organization_id, order_id, product_variant_id, product_name, variant_label, quantity, unit_price)
  select
    (substr(md5('seed-4y|sinag|oi2|' || rn), 1, 8) || '-' || substr(md5('seed-4y|sinag|oi2|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|sinag|oi2|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|sinag|oi2|' || rn), 18, 3) || '-' || substr(md5('seed-4y|sinag|oi2|' || rn), 21, 12))::uuid,
    c_org, order_id, v2_id, v2_prod, v2_lbl, 1, v2_price
  from _sin_gen_orders
  where v2_id is not null
  on conflict (order_id, product_variant_id) do nothing;

  insert into public.payments (id, organization_id, order_id, payment_method, status, amount, created_at)
  select
    (substr(md5('seed-4y|sinag|pay|' || rn), 1, 8) || '-' || substr(md5('seed-4y|sinag|pay|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|sinag|pay|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|sinag|pay|' || rn), 18, 3) || '-' || substr(md5('seed-4y|sinag|pay|' || rn), 21, 12))::uuid,
    c_org, order_id, pay_method, pay_status, subtotal + shipping_fee, placed_at
  from _sin_gen_orders
  on conflict (id) do nothing;

  insert into public.deliveries (id, organization_id, order_id, status, created_at)
  select
    (substr(md5('seed-4y|sinag|del|' || rn), 1, 8) || '-' || substr(md5('seed-4y|sinag|del|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|sinag|del|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|sinag|del|' || rn), 18, 3) || '-' || substr(md5('seed-4y|sinag|del|' || rn), 21, 12))::uuid,
    c_org, order_id, status, placed_at + interval '3 days'
  from _sin_gen_orders
  on conflict (order_id) do nothing;
end $$;

commit;

-- Verification summary for Sinag Apparel
select
  extract(year from placed_at at time zone 'Asia/Manila')::int as yr,
  count(*)                                                     as total_orders,
  count(*) filter (where status = 'delivered')                 as completed_orders,
  count(*) filter (where status = 'cancelled')                 as cancelled_orders,
  sum(total_amount) filter (where status <> 'cancelled')       as active_revenue_php
from public.orders
where organization_id = '56e2dbe7-fc31-42a7-9861-8421924e29db'
group by 1
order by 1;
