-- ============================================================================
-- seed_kape_4y.sql
-- Kape Alpas (cofaztlpfknffqxvjqte.supabase.co)
-- 42 months of deterministic historical orders: Jan 2023 through Jun 2026
-- (Strictly < '2026-07-01'; does NOT overlap existing Jul-Dec 2026 data)
-- Ref format: KA-YYYYMMDD-6HEX  (no 'SAMPLE' anywhere)
-- Safe to re-run (deterministic IDs + ON CONFLICT DO NOTHING)
-- ============================================================================
begin;

do $$
declare
  c_org      constant uuid := 'e9239d64-68c8-4487-80a8-67322eb9370c';
  v_has_cust_addr boolean;
  v_has_ord_channel boolean;
  v_has_ord_disc boolean;
  v_has_ord_upd boolean;
  v_ord_cols text;
  v_ord_vals text;
  v_has_pv_org boolean;
  v_has_pv_lbl boolean;
  v_has_oi_org boolean;
  v_has_pay_org boolean;
  v_has_del_org boolean;
  v_is_ord_tot_gen boolean;
  v_is_oi_line_gen boolean;

  v_sup_id   uuid;
  v_var_cnt  integer;
  r_ord      record;
  v_ymd      text;
  v_salt     integer;
  v_ref      text;
begin
  -- Verify we are on Kape Alpas DB
  if not exists (select 1 from public.organizations where id = c_org) then
    raise exception 'Organization Kape Alpas (%) not found in this database.', c_org;
  end if;

  select exists(select 1 from information_schema.columns where table_schema='public' and table_name='customers' and column_name='delivery_address') into v_has_cust_addr;
  select exists(select 1 from information_schema.columns where table_schema='public' and table_name='orders' and column_name='channel') into v_has_ord_channel;
  select exists(select 1 from information_schema.columns where table_schema='public' and table_name='orders' and column_name='discount_amount') into v_has_ord_disc;
  select exists(select 1 from information_schema.columns where table_schema='public' and table_name='orders' and column_name='updated_at') into v_has_ord_upd;
  select exists(select 1 from information_schema.columns where table_schema='public' and table_name='product_variants' and column_name='organization_id') into v_has_pv_org;
  select exists(select 1 from information_schema.columns where table_schema='public' and table_name='product_variants' and column_name='size_label') into v_has_pv_lbl;
  select exists(select 1 from information_schema.columns where table_schema='public' and table_name='order_items' and column_name='organization_id') into v_has_oi_org;
  select exists(select 1 from information_schema.columns where table_schema='public' and table_name='payments' and column_name='organization_id') into v_has_pay_org;
  select exists(select 1 from information_schema.columns where table_schema='public' and table_name='deliveries' and column_name='organization_id') into v_has_del_org;
  select coalesce((select is_generated <> 'NEVER' from information_schema.columns where table_schema='public' and table_name='orders' and column_name='total_amount'), false) into v_is_ord_tot_gen;
  select coalesce((select is_generated <> 'NEVER' from information_schema.columns where table_schema='public' and table_name='order_items' and column_name='line_total'), false) into v_is_oi_line_gen;

  -- 1. Ensure 42 realistic Filipino repeat customers exist (no auth.users touched)
  create temp table _ka_cust_pool (
    idx integer primary key,
    cust_id uuid not null,
    full_name text not null,
    email text not null,
    phone text not null,
    city text not null,
    province text not null
  ) on commit drop;

  insert into _ka_cust_pool (idx, cust_id, full_name, email, phone, city, province)
  values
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

  if v_has_cust_addr then
    execute format($sql$
      insert into public.customers (id, organization_id, auth_user_id, full_name, email, phone, delivery_address, created_at)
      select
        cust_id, %L::uuid, null, full_name, email, phone,
        jsonb_build_object('recipient_name', full_name, 'phone', phone, 'city', city, 'province', province, 'country', 'Philippines'),
        '2023-01-01 08:00:00+08'::timestamptz + ((idx - 1) || ' days')::interval
      from _ka_cust_pool
      on conflict (id) do nothing
    $sql$, c_org);
  else
    insert into public.customers (id, organization_id, auth_user_id, full_name, email, phone, created_at)
    select
      cust_id, c_org, null, full_name, email, phone,
      '2023-01-01 08:00:00+08'::timestamptz + ((idx - 1) || ' days')::interval
    from _ka_cust_pool
    on conflict (id) do nothing;
  end if;

  -- 2. Collect real 250g/500g variants (P400-P1,150) from existing Kape Alpas catalog
  create temp table _ka_var_pool (
    vidx integer primary key,
    variant_id uuid not null,
    product_name text not null,
    variant_label text not null,
    unit_price numeric not null
  ) on commit drop;

  insert into _ka_var_pool (vidx, variant_id, product_name, variant_label, unit_price)
  select
    row_number() over (order by pv.price asc, p.name asc, pv.id asc) as vidx,
    pv.id,
    p.name,
    case pv.size_grams when 250 then '250g' when 500 then '500g' when 1000 then '1kg' else pv.size_grams::text || 'g' end,
    pv.price
  from public.product_variants pv
  join public.products p on p.id = pv.product_id
  where p.organization_id = c_org
    and p.is_active = true
    and pv.is_active = true
    and pv.price between 300 and 1200;

  select count(*) into v_var_cnt from _ka_var_pool;

  -- Fallback only if catalog had fewer than 4 retail coffee variants
  if v_var_cnt < 4 then
    select id into v_sup_id from public.suppliers where organization_id = c_org order by created_at asc limit 1;
    if v_sup_id is null then
      insert into public.suppliers (id, organization_id, name, contact_name, email, phone, address, notes, is_active)
      values ('c1000000-0001-4000-8000-000000000001', c_org, 'Cordillera Highland Growers', 'Elena Alcaraz', 'growers@kapealpas.ph', '+639178102201', 'La Trinidad, Benguet', 'Single-origin bean partner', true)
      on conflict (id) do nothing;
      v_sup_id := 'c1000000-0001-4000-8000-000000000001';
    end if;

    insert into public.products (id, organization_id, supplier_id, name, slug, origin, roast_level, stock_quantity, low_stock_threshold, is_active, created_at)
    values
      ('c1000000-0002-4000-8000-000000000001', c_org, v_sup_id, 'Benguet Arabica Classic',     'ka-benguet-arabica-classic', 'Benguet, Cordillera',     'Light',       120, 20, true, '2023-01-01 08:00:00+08'),
      ('c1000000-0002-4000-8000-000000000002', c_org, v_sup_id, 'Sagada Arabica Single Roast', 'ka-sagada-single-roast',     'Sagada, Mountain Province','Light',       95,  20, true, '2023-01-01 08:00:00+08'),
      ('c1000000-0002-4000-8000-000000000003', c_org, v_sup_id, 'Batangas Barako Reserve',     'ka-batangas-barako-reserve', 'Batangas',                'Medium-Dark', 110, 20, true, '2023-01-01 08:00:00+08'),
      ('c1000000-0002-4000-8000-000000000004', c_org, v_sup_id, 'Kalinga Dark Roast',          'ka-kalinga-dark-roast',      'Kalinga',                 'Dark',        85,  20, true, '2023-01-01 08:00:00+08')
    on conflict (id) do nothing;

    if v_has_pv_org and v_has_pv_lbl then
      execute format($sql$
        insert into public.product_variants (id, organization_id, product_id, size_grams, size_label, price, is_active) values
          ('c1000000-0003-4000-8000-000000000001', %1$L::uuid, 'c1000000-0002-4000-8000-000000000001', 250, '250g', 520, true),
          ('c1000000-0003-4000-8000-000000000002', %1$L::uuid, 'c1000000-0002-4000-8000-000000000002', 500, '500g', 1060, true),
          ('c1000000-0003-4000-8000-000000000003', %1$L::uuid, 'c1000000-0002-4000-8000-000000000003', 250, '250g', 480, true),
          ('c1000000-0003-4000-8000-000000000004', %1$L::uuid, 'c1000000-0002-4000-8000-000000000004', 500, '500g', 790, true)
        on conflict (id) do nothing
      $sql$, c_org);
    elsif v_has_pv_org then
      execute format($sql$
        insert into public.product_variants (id, organization_id, product_id, size_grams, price, is_active) values
          ('c1000000-0003-4000-8000-000000000001', %1$L::uuid, 'c1000000-0002-4000-8000-000000000001', 250, 520, true),
          ('c1000000-0003-4000-8000-000000000002', %1$L::uuid, 'c1000000-0002-4000-8000-000000000002', 500, 1060, true),
          ('c1000000-0003-4000-8000-000000000003', %1$L::uuid, 'c1000000-0002-4000-8000-000000000003', 250, 480, true),
          ('c1000000-0003-4000-8000-000000000004', %1$L::uuid, 'c1000000-0002-4000-8000-000000000004', 500, 790, true)
        on conflict (id) do nothing
      $sql$, c_org);
    elsif v_has_pv_lbl then
      execute $sql$
        insert into public.product_variants (id, product_id, size_grams, size_label, price, is_active) values
          ('c1000000-0003-4000-8000-000000000001', 'c1000000-0002-4000-8000-000000000001', 250, '250g', 520, true),
          ('c1000000-0003-4000-8000-000000000002', 'c1000000-0002-4000-8000-000000000002', 500, '500g', 1060, true),
          ('c1000000-0003-4000-8000-000000000003', 'c1000000-0002-4000-8000-000000000003', 250, '250g', 480, true),
          ('c1000000-0003-4000-8000-000000000004', 'c1000000-0002-4000-8000-000000000004', 500, '500g', 790, true)
        on conflict (id) do nothing
      $sql$;
    else
      execute $sql$
        insert into public.product_variants (id, product_id, size_grams, price, is_active) values
          ('c1000000-0003-4000-8000-000000000001', 'c1000000-0002-4000-8000-000000000001', 250, 520, true),
          ('c1000000-0003-4000-8000-000000000002', 'c1000000-0002-4000-8000-000000000002', 500, 1060, true),
          ('c1000000-0003-4000-8000-000000000003', 'c1000000-0002-4000-8000-000000000003', 250, 480, true),
          ('c1000000-0003-4000-8000-000000000004', 'c1000000-0002-4000-8000-000000000004', 500, 790, true)
        on conflict (id) do nothing
      $sql$;
    end if;

    truncate _ka_var_pool;
    insert into _ka_var_pool (vidx, variant_id, product_name, variant_label, unit_price)
    select row_number() over (order by pv.price asc, p.name asc, pv.id asc), pv.id, p.name,
      case pv.size_grams when 250 then '250g' when 500 then '500g' when 1000 then '1kg' else pv.size_grams::text || 'g' end, pv.price
    from public.product_variants pv join public.products p on p.id = pv.product_id
    where p.organization_id = c_org and p.is_active = true and pv.is_active = true and pv.price between 300 and 1200;
    select count(*) into v_var_cnt from _ka_var_pool;
  end if;

  -- 3. Generate deterministic orders Jan 2023 - Jun 2026 (40-115 orders/mo, P300-P1,500 baskets)
  create temp table _ka_gen_orders (
    rn integer primary key,
    order_id uuid not null,
    order_number text not null,
    customer_id uuid not null,
    cust_name text not null,
    cust_phone text not null,
    cust_city text not null,
    cust_province text not null,
    placed_at timestamptz not null,
    status text not null,
    channel text not null,
    pay_method text not null,
    pay_status text not null,
    variant_id uuid not null,
    product_name text not null,
    variant_label text not null,
    quantity integer not null,
    unit_price numeric not null,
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
      least(118, greatest(40, round(
        (case yr when 2023 then 50 when 2024 then 62 when 2025 then 76 else 95 end)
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
      mc.m_start,
      mc.n_orders,
      s.seq,
      ('x' || substr(md5('ka-cust|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_cust,
      ('x' || substr(md5('ka-time|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_time,
      ('x' || substr(md5('ka-stat|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_stat,
      ('x' || substr(md5('ka-item|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_item
    from monthly_counts mc
    cross join lateral generate_series(1, mc.n_orders) as s(seq)
  ),
  prepared as (
    select
      e.rn,
      (substr(md5('seed-4y|kape|ord|' || e.rn), 1, 8) || '-' || substr(md5('seed-4y|kape|ord|' || e.rn), 9, 4) || '-4' || substr(md5('seed-4y|kape|ord|' || e.rn), 14, 3) || '-8' || substr(md5('seed-4y|kape|ord|' || e.rn), 18, 3) || '-' || substr(md5('seed-4y|kape|ord|' || e.rn), 21, 12))::uuid as order_id,
      -- Keep Luke Cabellon / Jet Michael Perez < 3% of rows; repeat remaining 40 Filipino customers
      case
        when abs(e.h_cust) % 100 < 3 then 1 + (abs(e.h_cust / 100) % 2)
        else 3 + (abs(e.h_cust) % 40)
      end as cust_idx,
      -- Spread smoothly inside each month (08:00 - 20:59 Asia/Manila)
      (
        (e.m_start + ((least(27, floor(((e.seq - 1)::numeric / greatest(1, e.n_orders)) * 27)))::int || ' days')::interval)::timestamp
        + ((8 + (abs(e.h_time) % 12)) || ' hours')::interval
        + ((abs(e.h_time / 13) % 60) || ' minutes')::interval
      ) at time zone 'Asia/Manila' as placed_at,
      -- ~6.5% cancelled (payment pending -> cancelled); ~93.5% delivered (paid -> completed)
      case when abs(e.h_stat) % 100 < 7 then 'cancelled' else 'delivered' end as status,
      case when abs(e.h_stat / 100) % 5 = 0 then 'direct' else 'online' end as channel,
      case when abs(e.h_stat) % 100 < 7 then 'cod'
           when abs(e.h_stat / 10) % 3 = 0 then 'cod' else 'gcash' end as pay_method,
      1 + (abs(e.h_item) % v_var_cnt) as vidx,
      case when abs(e.h_item / 17) % 10 < 3 then 2 else 1 end as raw_qty,
      case when abs(e.h_item / 29) % 5 = 0 then 0 else 150 end as raw_ship
    from expanded e
  )
  insert into _ka_gen_orders
  select
    p.rn,
    p.order_id,
    '',
    c.cust_id, c.full_name, c.phone, c.city, c.province,
    p.placed_at,
    p.status, p.channel, p.pay_method,
    case when p.status = 'delivered' then 'paid' else 'pending' end as pay_status,
    vp.variant_id, vp.product_name, vp.variant_label,
    case when (p.raw_qty * vp.unit_price) <= 1350 then p.raw_qty else 1 end as quantity,
    vp.unit_price,
    (case when (p.raw_qty * vp.unit_price) <= 1350 then p.raw_qty else 1 end) * vp.unit_price as subtotal,
    case
      when ((case when (p.raw_qty * vp.unit_price) <= 1350 then p.raw_qty else 1 end) * vp.unit_price) + p.raw_ship > 1500 then 0
      else p.raw_ship
    end as shipping_fee
  from prepared p
  join _ka_cust_pool c on c.idx = p.cust_idx
  join _ka_var_pool  vp on vp.vidx = p.vidx;

  -- Resolve deterministic KA-YYYYMMDD-6HEX refs (re-salt if collision with live/batch rows)
  for r_ord in select rn, order_id, placed_at from _ka_gen_orders order by rn loop
    v_ymd := to_char(r_ord.placed_at at time zone 'Asia/Manila', 'YYYYMMDD');
    v_salt := 0;
    loop
      v_ref := 'KA-' || v_ymd || '-' || upper(substr(md5('kape|' || v_ymd || '|' || r_ord.rn::text || '|' || v_salt::text), 1, 6));
      exit when not exists (select 1 from _ka_gen_orders g where g.order_number = v_ref and g.rn <> r_ord.rn)
            and not exists (select 1 from public.orders o where o.order_number = v_ref and o.id <> r_ord.order_id);
      v_salt := v_salt + 1;
      if v_salt > 500 then raise exception 'Kape ref collision loop exceeded for rn %', r_ord.rn; end if;
    end loop;
    update _ka_gen_orders set order_number = v_ref where rn = r_ord.rn;
  end loop;

  -- 4. Insert Orders via dynamic SQL (auto-adapts to optional channel/discount_amount/updated_at/generated total_amount)
  v_ord_cols := 'id, organization_id, customer_id, order_number, status, subtotal, shipping_fee, shipping_address, placed_at'
    || case when v_has_ord_channel then ', channel' else '' end
    || case when v_has_ord_disc    then ', discount_amount' else '' end
    || case when v_has_ord_upd     then ', updated_at' else '' end
    || case when not v_is_ord_tot_gen then ', total_amount' else '' end;

  v_ord_vals := format(
      'order_id, %L::uuid, customer_id, order_number, status, subtotal, shipping_fee, jsonb_build_object(''recipient_name'', cust_name, ''phone'', cust_phone, ''city'', cust_city, ''province'', cust_province), placed_at',
      c_org
    )
    || case when v_has_ord_channel then ', channel' else '' end
    || case when v_has_ord_disc    then ', 0' else '' end
    || case when v_has_ord_upd     then ', placed_at + interval ''2 days''' else '' end
    || case when not v_is_ord_tot_gen then ', subtotal + shipping_fee' else '' end;

  execute 'insert into public.orders (' || v_ord_cols || ') select ' || v_ord_vals || ' from _ka_gen_orders on conflict (id) do nothing';

  -- 5. Insert Order Items, Payments, Deliveries via EXECUTE (avoids compile-time checks on optional columns)
  if v_has_oi_org and v_is_oi_line_gen then
    execute format($sql$
      insert into public.order_items (id, organization_id, order_id, product_variant_id, product_name, variant_label, quantity, unit_price)
      select
        (substr(md5('seed-4y|kape|oi|' || rn), 1, 8) || '-' || substr(md5('seed-4y|kape|oi|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|kape|oi|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|kape|oi|' || rn), 18, 3) || '-' || substr(md5('seed-4y|kape|oi|' || rn), 21, 12))::uuid,
        %L::uuid, order_id, variant_id, product_name, variant_label, quantity, unit_price
      from _ka_gen_orders
      on conflict (id) do nothing
    $sql$, c_org);
  elsif v_has_oi_org then
    execute format($sql$
      insert into public.order_items (id, organization_id, order_id, product_variant_id, product_name, variant_label, quantity, unit_price, line_total)
      select
        (substr(md5('seed-4y|kape|oi|' || rn), 1, 8) || '-' || substr(md5('seed-4y|kape|oi|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|kape|oi|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|kape|oi|' || rn), 18, 3) || '-' || substr(md5('seed-4y|kape|oi|' || rn), 21, 12))::uuid,
        %L::uuid, order_id, variant_id, product_name, variant_label, quantity, unit_price, subtotal
      from _ka_gen_orders
      on conflict (id) do nothing
    $sql$, c_org);
  elsif v_is_oi_line_gen then
    execute $sql$
      insert into public.order_items (id, order_id, product_variant_id, product_name, variant_label, quantity, unit_price)
      select
        (substr(md5('seed-4y|kape|oi|' || rn), 1, 8) || '-' || substr(md5('seed-4y|kape|oi|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|kape|oi|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|kape|oi|' || rn), 18, 3) || '-' || substr(md5('seed-4y|kape|oi|' || rn), 21, 12))::uuid,
        order_id, variant_id, product_name, variant_label, quantity, unit_price
      from _ka_gen_orders
      on conflict (id) do nothing
    $sql$;
  else
    execute $sql$
      insert into public.order_items (id, order_id, product_variant_id, product_name, variant_label, quantity, unit_price, line_total)
      select
        (substr(md5('seed-4y|kape|oi|' || rn), 1, 8) || '-' || substr(md5('seed-4y|kape|oi|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|kape|oi|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|kape|oi|' || rn), 18, 3) || '-' || substr(md5('seed-4y|kape|oi|' || rn), 21, 12))::uuid,
        order_id, variant_id, product_name, variant_label, quantity, unit_price, subtotal
      from _ka_gen_orders
      on conflict (id) do nothing
    $sql$;
  end if;

  if v_has_pay_org then
    execute format($sql$
      insert into public.payments (id, organization_id, order_id, payment_method, status, amount, created_at)
      select
        (substr(md5('seed-4y|kape|pay|' || rn), 1, 8) || '-' || substr(md5('seed-4y|kape|pay|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|kape|pay|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|kape|pay|' || rn), 18, 3) || '-' || substr(md5('seed-4y|kape|pay|' || rn), 21, 12))::uuid,
        %L::uuid, order_id, pay_method, pay_status, subtotal + shipping_fee, placed_at
      from _ka_gen_orders
      on conflict (id) do nothing
    $sql$, c_org);
  else
    execute $sql$
      insert into public.payments (id, order_id, payment_method, status, amount, created_at)
      select
        (substr(md5('seed-4y|kape|pay|' || rn), 1, 8) || '-' || substr(md5('seed-4y|kape|pay|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|kape|pay|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|kape|pay|' || rn), 18, 3) || '-' || substr(md5('seed-4y|kape|pay|' || rn), 21, 12))::uuid,
        order_id, pay_method, pay_status, subtotal + shipping_fee, placed_at
      from _ka_gen_orders
      on conflict (id) do nothing
    $sql$;
  end if;

  if v_has_del_org then
    execute format($sql$
      insert into public.deliveries (id, organization_id, order_id, status, created_at)
      select
        (substr(md5('seed-4y|kape|del|' || rn), 1, 8) || '-' || substr(md5('seed-4y|kape|del|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|kape|del|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|kape|del|' || rn), 18, 3) || '-' || substr(md5('seed-4y|kape|del|' || rn), 21, 12))::uuid,
        %L::uuid, order_id, 'delivered', placed_at + interval '2 days'
      from _ka_gen_orders g
      where g.status = 'delivered'
        and not exists (select 1 from public.deliveries d where d.order_id = g.order_id)
      on conflict (id) do nothing
    $sql$, c_org);
  else
    execute $sql$
      insert into public.deliveries (id, order_id, status, created_at)
      select
        (substr(md5('seed-4y|kape|del|' || rn), 1, 8) || '-' || substr(md5('seed-4y|kape|del|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|kape|del|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|kape|del|' || rn), 18, 3) || '-' || substr(md5('seed-4y|kape|del|' || rn), 21, 12))::uuid,
        order_id, 'delivered', placed_at + interval '2 days'
      from _ka_gen_orders g
      where g.status = 'delivered'
        and not exists (select 1 from public.deliveries d where d.order_id = g.order_id)
      on conflict (id) do nothing
    $sql$;
  end if;
end $$;

commit;

-- Verification summary for Kape Alpas
select
  extract(year from placed_at at time zone 'Asia/Manila')::int as yr,
  count(*)                                                     as total_orders,
  count(*) filter (where status = 'delivered')                 as completed_orders,
  count(*) filter (where status = 'cancelled')                 as cancelled_orders,
  sum(total_amount) filter (where status <> 'cancelled')       as active_revenue_php
from public.orders
where organization_id = 'e9239d64-68c8-4487-80a8-67322eb9370c'
group by 1
order by 1;
