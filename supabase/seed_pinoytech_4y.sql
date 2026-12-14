-- ============================================================================
-- seed_pinoytech_4y.sql
-- PinoyTech Solutions (rbigpkxiuehkqfemkjmi.supabase.co)
-- 42 months of deterministic historical orders: Jan 2023 through Jun 2026
-- (Strictly < '2026-07-01'; does NOT overlap existing Jul-Dec 2026 data)
-- Ref format: PT-YYYY-8HEX  (no 'SAMPLE' anywhere)
-- Safe to re-run (deterministic request_id/id + ON CONFLICT DO NOTHING)
-- ============================================================================
begin;

do $$
declare
  v_user_id  uuid;
  r_ord      record;
  v_yyyy     text;
  v_salt     integer;
  v_ref      text;
begin
  -- Anchor to an existing profile without touching auth.users or real accounts
  select id into v_user_id from public.profiles order by created_at asc limit 1;
  if v_user_id is null then
    raise exception 'At least one existing row in public.profiles is required to anchor orders.user_id.';
  end if;

  -- 1. Ensure core PinoyTech products exist (no overwrites on existing stock/prices)
  insert into public.products (id, sku, name, category, price, stock, description, specs, eligible, bundle, components, warranty, accent, image, low_stock) values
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

  -- 2. 42-customer Filipino pool (properly capitalized, <3% test-style names)
  create temp table _pt_cust_pool (
    idx integer primary key,
    full_name text not null,
    email text not null,
    mobile text not null,
    street text not null,
    barangay text not null,
    city text not null,
    province text not null,
    zip text not null
  ) on commit drop;

  insert into _pt_cust_pool values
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

  -- 3. Generate deterministic orders Jan 2023 - Jun 2026 (20-70/mo, P1,000-P120,000)
  create temp table _pt_gen_orders (
    rn integer primary key,
    order_id text not null,
    cust_name text not null,
    cust_email text not null,
    cust_mobile text not null,
    street text not null,
    barangay text not null,
    city text not null,
    province text not null,
    zip text not null,
    customer_type text not null,
    delivery_method text not null,
    delivery_fee integer not null,
    payment_method text not null,
    paid boolean not null,
    status text not null,
    created_at timestamptz not null,
    prod_id text not null,
    prod_name text not null,
    unit_price integer not null,
    qty integer not null,
    install_flag boolean not null,
    install_date date,
    install_slot text,
    install_property text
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
      least(68, greatest(20, round(
        (case yr when 2023 then 24 when 2024 then 30 when 2025 then 37 else 46 end)
        * (case
            when mo in (2, 3)   then 0.82
            when mo in (11, 12) then 1.32
            when mo = 10        then 1.12
            when mo in (6, 7)   then 1.04
            else 0.97
          end)
      )::int)) as n_orders
    from months
  ),
  expanded as (
    select
      row_number() over (order by mc.m_start, s.seq)::int as rn,
      mc.m_start, mc.n_orders, s.seq,
      ('x' || substr(md5('pt-cust|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_cust,
      ('x' || substr(md5('pt-time|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_time,
      ('x' || substr(md5('pt-stat|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_stat,
      ('x' || substr(md5('pt-tier|' || mc.m_idx || '|' || s.seq), 1, 8))::bit(32)::int as h_tier
    from monthly_counts mc
    cross join lateral generate_series(1, mc.n_orders) as s(seq)
  ),
  shaped as (
    select
      e.rn,
      case
        when abs(e.h_cust) % 100 < 3 then 1 + (abs(e.h_cust / 100) % 2)
        else 3 + (abs(e.h_cust) % 40)
      end as cust_idx,
      (
        (e.m_start + ((least(27, floor(((e.seq - 1)::numeric / greatest(1, e.n_orders)) * 27)))::int || ' days')::interval)::timestamp
        + ((8 + (abs(e.h_time) % 12)) || ' hours')::interval
        + ((abs(e.h_time / 13) % 60) || ' minutes')::interval
      ) at time zone 'Asia/Manila' as created_at,
      -- ~6.5% cancelled (paid=false -> Pending | Cancelled); ~93.5% paid=true -> Completed
      (abs(e.h_stat) % 100 >= 7) as paid,
      case when abs(e.h_stat) % 100 < 7 then 'Cancelled' else 'Completed' end as status,
      case when abs(e.h_stat / 10) % 4 = 0 then 'Express' else 'Standard' end as del_method,
      case when abs(e.h_stat) % 100 < 7 then 'Cash on Delivery'
           when abs(e.h_stat / 20) % 3 = 0 then 'Cash on Delivery' else 'GCash' end as pay_method,
      abs(e.h_tier) % 100 as tier_pct,
      abs(e.h_tier / 100) % 10 as sub_pick
    from expanded e
  ),
  baskets as (
    select
      s.*,
      -- 56% small smart-home (P1,098-P3,899), 35% mid-range/bundles (P5,999-P14,999), 9% large B2B (P19,497-P119,992)
      case
        when s.tier_pct < 56 then
          case (s.sub_pick % 5)
            when 0 then 'tunable-bulb'
            when 1 then 'indoor-mini'
            when 2 then 'smart-hub'
            when 3 then 'video-doorbell'
            else        'outdoor-spotlight'
          end
        when s.tier_pct < 91 then
          case (s.sub_pick % 3)
            when 0 then 'home-security-starter-bundle'
            when 1 then 'pro-ptz-dome-camera'
            else        'complete-smart-home-bundle'
          end
        else
          case (s.sub_pick % 4)
            when 0 then 'pro-ptz-dome-camera'
            else        'complete-smart-home-bundle'
          end
      end as prod_id,
      case
        when s.tier_pct < 56 then
          case when (s.sub_pick % 5) = 0 then 2 else 1 end
        when s.tier_pct < 91 then 1
        else
          case (s.sub_pick % 4)
            when 0 then 3   -- 3 x 6,499 = 19,497
            when 1 then 2   -- 2 x 14,999 = 29,998
            when 2 then 4   -- 4 x 14,999 = 59,996
            else        8   -- 8 x 14,999 = 119,992
          end
      end as qty
    from shaped s
  )
  insert into _pt_gen_orders
  select
    b.rn, '',
    c.full_name, c.email, c.mobile, c.street, c.barangay, c.city, c.province, c.zip,
    case when b.tier_pct >= 91 then 'Business' else 'Individual' end as customer_type,
    b.del_method,
    case when b.del_method = 'Express' then 149 else 0 end as delivery_fee,
    b.pay_method, b.paid, b.status, b.created_at,
    p.id, p.name, p.price, b.qty,
    p.eligible,
    case when p.eligible then (b.created_at at time zone 'Asia/Manila')::date + 5 else null end,
    case when p.eligible then (array['9:00 AM - 12:00 PM', '1:00 PM - 4:00 PM', '4:00 PM - 6:00 PM'])[1 + (b.rn % 3)] else null end,
    case when p.eligible then (case when b.tier_pct >= 91 then 'Small Business' else 'Homeowner' end) else null end
  from baskets b
  join _pt_cust_pool c on c.idx = b.cust_idx
  join public.products p on p.id = b.prod_id;

  -- Resolve deterministic PT-YYYY-8HEX refs (re-salt if collision)
  for r_ord in select rn, created_at from _pt_gen_orders order by rn loop
    v_yyyy := to_char(r_ord.created_at at time zone 'Asia/Manila', 'YYYY');
    v_salt := 0;
    loop
      v_ref := 'PT-' || v_yyyy || '-' || upper(substr(md5('pinoytech|' || to_char(r_ord.created_at at time zone 'Asia/Manila', 'YYYYMMDD') || '|' || r_ord.rn::text || '|' || v_salt::text), 1, 8));
      exit when not exists (select 1 from _pt_gen_orders g where g.order_id = v_ref and g.rn <> r_ord.rn)
            and not exists (select 1 from public.orders o where o.id = v_ref and o.request_id <> ('REQ-' || v_ref));
      v_salt := v_salt + 1;
      if v_salt > 500 then raise exception 'PinoyTech ref collision loop exceeded for rn %', r_ord.rn; end if;
    end loop;
    update _pt_gen_orders set order_id = v_ref where rn = r_ord.rn;
  end loop;

  -- 4. Insert Orders & Order Items idempotently
  insert into public.orders (
    id, user_id, request_id, email, delivery_method, delivery_fee, payment_method,
    paid, status, contact_name, contact_email, contact_mobile, customer_type,
    street, barangay, city, province, zip, install_date, install_slot,
    install_property, install_notes, created_at
  )
  select
    order_id, v_user_id, 'REQ-' || order_id, cust_email, delivery_method, delivery_fee, payment_method,
    paid, status, cust_name, cust_email, cust_mobile, customer_type,
    street, barangay, city, province, zip, install_date, install_slot,
    install_property, 'Historical order record', created_at
  from _pt_gen_orders
  on conflict (id) do nothing;

  insert into public.order_items (
    id, order_id, product_id, product_name, unit_price, qty, selected_option, installation
  )
  select
    (substr(md5('seed-4y|pt|oi|' || rn), 1, 8) || '-' || substr(md5('seed-4y|pt|oi|' || rn), 9, 4) || '-4' || substr(md5('seed-4y|pt|oi|' || rn), 14, 3) || '-8' || substr(md5('seed-4y|pt|oi|' || rn), 18, 3) || '-' || substr(md5('seed-4y|pt|oi|' || rn), 21, 12))::uuid,
    order_id, prod_id, prod_name, unit_price, qty, 'Standard', install_flag
  from _pt_gen_orders
  on conflict (id) do nothing;
end $$;

commit;

-- Verification summary for PinoyTech Solutions
select
  extract(year from o.created_at at time zone 'Asia/Manila')::int as yr,
  count(*)                                                          as total_orders,
  count(*) filter (where o.status = 'Completed')                    as completed_orders,
  count(*) filter (where o.status = 'Cancelled')                    as cancelled_orders,
  sum(coalesce(t.sub, 0) + o.delivery_fee) filter (where o.status <> 'Cancelled') as active_revenue_php
from public.orders o
left join lateral (
  select sum(oi.qty * oi.unit_price) as sub
  from public.order_items oi
  where oi.order_id = o.id
) t on true
group by 1
order by 1;
