-- ============================================================================
-- seed_registered_customers_auth.sql
-- Creates real Supabase Auth accounts (auth.users + auth.identities) for all
-- 42 seeded Filipino customers and links them to:
--   - KAPE ALPAS   : public.customers.auth_user_id + public.profiles
--   - SINAG        : public.customers.auth_user_id + public.profiles
--   - PINOYTECH    : public.profiles (role='customer') + public.orders.user_id
--   - AGILA CORP   : mirrors customers.auth_user_id + pinoytech.profiles/orders
--
-- Safe against crashes: pauses PinoyTech orders triggers during user_id update
-- so zero webhook storm hits agila-corp, then re-enables them automatically.
-- Safe to re-run (idempotent; skips existing emails/IDs; leaves real users alone).
-- ============================================================================
begin;

do $$
declare
  c_kape_org  constant uuid := 'e9239d64-68c8-4487-80a8-67322eb9370c';
  c_sinag_org constant uuid := '56e2dbe7-fc31-42a7-9861-8421924e29db';

  v_is_agila_corp boolean := (to_regclass('pinoytech.orders') is not null);
  v_is_pinoy_db   boolean := (
    to_regclass('pinoytech.orders') is null
    and exists (
      select 1 from information_schema.columns
      where table_schema = 'public' and table_name = 'orders' and column_name = 'request_id'
    )
  );
  v_has_kape  boolean := false;
  v_has_sinag boolean := false;
  v_pw_hash   text;
begin
  if to_regclass('public.organizations') is not null then
    select exists(select 1 from public.organizations where id = c_kape_org)  into v_has_kape;
    select exists(select 1 from public.organizations where id = c_sinag_org) into v_has_sinag;
  end if;

  -- Compute one bcrypt hash via pgcrypto (supports extensions or public schema)
  if not v_is_agila_corp then
    if exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'extensions' and p.proname = 'crypt') then
      execute 'select extensions.crypt($1, extensions.gen_salt($2))' into v_pw_hash using 'AgilaDemo#2026!', 'bf';
    else
      execute 'select public.crypt($1, public.gen_salt($2))' into v_pw_hash using 'AgilaDemo#2026!', 'bf';
    end if;
  end if;

  -- Shared 42-customer catalog
  create temp table _reg_cust_pool (
    idx integer primary key,
    full_name text not null,
    phone text not null,
    street text not null,
    barangay text not null,
    city text not null,
    province text not null,
    zip text not null,
    kape_id uuid not null,
    kape_email text not null,
    sinag_id uuid not null,
    sinag_email text not null,
    pt_id uuid not null,
    pt_email text not null
  ) on commit drop;

  insert into _reg_cust_pool values
    ( 1, 'Luke Cabellon',            '09175551001', '18 Lacson St',          'Mandalagan',    'Bacolod City',  'Negros Occidental', '6100', 'c1000000-0000-4000-8000-000000000001', 'lukemarl.cabellon@kapealpas.ph',   'd2000000-0000-4000-8000-000000000001', 'lukemarl.cabellon@sinagapparel.ph',   'e3000000-0000-4000-8000-000000000001', 'lukemarl.cabellon@client.pinoytech.ph'),
    ( 2, 'Jet Michael Perez',        '09175551002', '42 Ayala Ave',          'Bel-Air',       'Makati City',   'Metro Manila',      '1209', 'c1000000-0000-4000-8000-000000000002', 'perez.jetmichael@kapealpas.ph',    'd2000000-0000-4000-8000-000000000002', 'perez.jetmichael@sinagapparel.ph',    'e3000000-0000-4000-8000-000000000002', 'perez.jetmichael@client.pinoytech.ph'),
    ( 3, 'Maria Clara Santos',       '09175551003', '310 Katipunan Ave',     'Loyola Heights','Quezon City',   'Metro Manila',      '1108', 'c1000000-0000-4000-8000-000000000003', 'mariaclara.santos@kapealpas.ph',   'd2000000-0000-4000-8000-000000000003', 'mariaclara.santos@sinagapparel.ph',   'e3000000-0000-4000-8000-000000000003', 'mariaclara.santos@client.pinoytech.ph'),
    ( 4, 'Juan Carlos Reyes',        '09175551004', '25 Emerald Ave',        'San Antonio',   'Pasig City',    'Metro Manila',      '1605', 'c1000000-0000-4000-8000-000000000004', 'juancarlos.reyes@kapealpas.ph',    'd2000000-0000-4000-8000-000000000004', 'juancarlos.reyes@sinagapparel.ph',    'e3000000-0000-4000-8000-000000000004', 'juancarlos.reyes@client.pinoytech.ph'),
    ( 5, 'Sofia Isabel Mendoza',     '09175551005', '12 Bonifacio High St',  'Fort Bonifacio','Taguig City',   'Metro Manila',      '1634', 'c1000000-0000-4000-8000-000000000005', 'sofia.mendoza@kapealpas.ph',       'd2000000-0000-4000-8000-000000000005', 'sofia.mendoza@sinagapparel.ph',       'e3000000-0000-4000-8000-000000000005', 'sofia.mendoza@client.pinoytech.ph'),
    ( 6, 'Rafael Antonio Bautista',  '09175551006', '101 Session Rd',        'Kabayanihan',   'Baguio City',   'Benguet',           '2600', 'c1000000-0000-4000-8000-000000000006', 'rafael.bautista@kapealpas.ph',     'd2000000-0000-4000-8000-000000000006', 'rafael.bautista@sinagapparel.ph',     'e3000000-0000-4000-8000-000000000006', 'rafael.bautista@client.pinoytech.ph'),
    ( 7, 'Camille Rose Villanueva',  '09175551007', '104 IT Park',           'Apas',          'Cebu City',     'Cebu',              '6000', 'c1000000-0000-4000-8000-000000000007', 'camille.villanueva@kapealpas.ph',  'd2000000-0000-4000-8000-000000000007', 'camille.villanueva@sinagapparel.ph',  'e3000000-0000-4000-8000-000000000007', 'camille.villanueva@client.pinoytech.ph'),
    ( 8, 'Gabriel Miguel Ramos',     '09175551008', '15 Benigno Aquino Ave', 'Mandurriao',    'Iloilo City',   'Iloilo',            '5000', 'c1000000-0000-4000-8000-000000000008', 'gabriel.ramos@kapealpas.ph',       'd2000000-0000-4000-8000-000000000008', 'gabriel.ramos@sinagapparel.ph',       'e3000000-0000-4000-8000-000000000008', 'gabriel.ramos@client.pinoytech.ph'),
    ( 9, 'Andrea Nicole Garcia',     '09175551009', '44 JP Laurel Ave',      'Bajada',        'Davao City',    'Davao del Sur',     '8000', 'c1000000-0000-4000-8000-000000000009', 'andrea.garcia@kapealpas.ph',       'd2000000-0000-4000-8000-000000000009', 'andrea.garcia@sinagapparel.ph',       'e3000000-0000-4000-8000-000000000009', 'andrea.garcia@client.pinoytech.ph'),
    (10, 'Paolo Enriquez Cruz',      '09175551010', '50 Paseo de Roxas',     'San Lorenzo',   'Makati City',   'Metro Manila',      '1223', 'c1000000-0000-4000-8000-000000000010', 'paolo.cruz@kapealpas.ph',          'd2000000-0000-4000-8000-000000000010', 'paolo.cruz@sinagapparel.ph',          'e3000000-0000-4000-8000-000000000010', 'paolo.cruz@client.pinoytech.ph'),
    (11, 'Bianca Mae Torres',        '09175551011', '88 Ortigas Ave',        'Greenhills',    'San Juan',      'Metro Manila',      '1502', 'c1000000-0000-4000-8000-000000000011', 'bianca.torres@kapealpas.ph',       'd2000000-0000-4000-8000-000000000011', 'bianca.torres@sinagapparel.ph',       'e3000000-0000-4000-8000-000000000011', 'bianca.torres@client.pinoytech.ph'),
    (12, 'Mateo Luis Aquino',        '09175551012', '55 Shaw Blvd',          'Wack-Wack',     'Mandaluyong',   'Metro Manila',      '1555', 'c1000000-0000-4000-8000-000000000012', 'mateo.aquino@kapealpas.ph',        'd2000000-0000-4000-8000-000000000012', 'mateo.aquino@sinagapparel.ph',        'e3000000-0000-4000-8000-000000000012', 'mateo.aquino@client.pinoytech.ph'),
    (13, 'Clarissa Joy Navarro',     '09175551013', '65 Circumferential Rd', 'Taculing',      'Bacolod City',  'Negros Occidental', '6100', 'c1000000-0000-4000-8000-000000000013', 'clarissa.navarro@kapealpas.ph',    'd2000000-0000-4000-8000-000000000013', 'clarissa.navarro@sinagapparel.ph',    'e3000000-0000-4000-8000-000000000013', 'clarissa.navarro@client.pinoytech.ph'),
    (14, 'Lorenzo Jose Castillo',    '09175551014', '19 Roxas Blvd',         'Ermita',        'Manila',        'Metro Manila',      '1000', 'c1000000-0000-4000-8000-000000000014', 'lorenzo.castillo@kapealpas.ph',    'd2000000-0000-4000-8000-000000000014', 'lorenzo.castillo@sinagapparel.ph',    'e3000000-0000-4000-8000-000000000014', 'lorenzo.castillo@client.pinoytech.ph'),
    (15, 'Patricia Anne Mercado',    '09175551015', '11 Nuvali Blvd',        'Santo Domingo', 'Santa Rosa',    'Laguna',            '4026', 'c1000000-0000-4000-8000-000000000015', 'patricia.mercado@kapealpas.ph',    'd2000000-0000-4000-8000-000000000015', 'patricia.mercado@sinagapparel.ph',    'e3000000-0000-4000-8000-000000000015', 'patricia.mercado@client.pinoytech.ph'),
    (16, 'Daniel Victor Pangilinan', '09175551016', '77 MacArthur Hwy',      'Balibago',      'Angeles City',  'Pampanga',          '2009', 'c1000000-0000-4000-8000-000000000016', 'daniel.pangilinan@kapealpas.ph',   'd2000000-0000-4000-8000-000000000016', 'daniel.pangilinan@sinagapparel.ph',   'e3000000-0000-4000-8000-000000000016', 'daniel.pangilinan@client.pinoytech.ph'),
    (17, 'Katerina Grace David',     '09175551017', '22 Quezon Ave',         'Poblacion',     'San Fernando',  'La Union',          '2500', 'c1000000-0000-4000-8000-000000000017', 'katerina.david@kapealpas.ph',      'd2000000-0000-4000-8000-000000000017', 'katerina.david@sinagapparel.ph',      'e3000000-0000-4000-8000-000000000017', 'katerina.david@client.pinoytech.ph'),
    (18, 'Miguel Angelo Del Rosario','09175551018', '28 Alabang-Zapote Rd',  'Alabang',       'Muntinlupa',    'Metro Manila',      '1780', 'c1000000-0000-4000-8000-000000000018', 'miguel.delrosario@kapealpas.ph',  'd2000000-0000-4000-8000-000000000018', 'miguel.delrosario@sinagapparel.ph',  'e3000000-0000-4000-8000-000000000018', 'miguel.delrosario@client.pinoytech.ph'),
    (19, 'Gabriela Therese Soriano', '09175551019', '88 Burgos Ave',         'Villamonte',    'Bacolod City',  'Negros Occidental', '6100', 'c1000000-0000-4000-8000-000000000019', 'gabriela.soriano@kapealpas.ph',    'd2000000-0000-4000-8000-000000000019', 'gabriela.soriano@sinagapparel.ph',    'e3000000-0000-4000-8000-000000000019', 'gabriela.soriano@client.pinoytech.ph'),
    (20, 'Nico Sebastian Ramirez',   '09175551020', '7 Rizal St',            'Zone 4',        'Talisay City',  'Negros Occidental', '6115', 'c1000000-0000-4000-8000-000000000020', 'nico.ramirez@kapealpas.ph',        'd2000000-0000-4000-8000-000000000020', 'nico.ramirez@sinagapparel.ph',        'e3000000-0000-4000-8000-000000000020', 'nico.ramirez@client.pinoytech.ph'),
    (21, 'Teresa Mae Flores',        '09175551021', '14 Leonard Wood Rd',    'Cabinet Hill',  'Baguio City',   'Benguet',           '2600', 'c1000000-0000-4000-8000-000000000021', 'teresa.flores@kapealpas.ph',       'd2000000-0000-4000-8000-000000000021', 'teresa.flores@sinagapparel.ph',       'e3000000-0000-4000-8000-000000000021', 'teresa.flores@client.pinoytech.ph'),
    (22, 'Anton Dominic Magbanua',   '09175551022', '120 Ayala Business Pk', 'Mabolo',        'Cebu City',     'Cebu',              '6000', 'c1000000-0000-4000-8000-000000000022', 'anton.magbanua@kapealpas.ph',      'd2000000-0000-4000-8000-000000000022', 'anton.magbanua@sinagapparel.ph',      'e3000000-0000-4000-8000-000000000022', 'anton.magbanua@client.pinoytech.ph'),
    (23, 'Celeste Marie Ocampo',     '09175551023', '22 Araneta St',         'Singcang',      'Bacolod City',  'Negros Occidental', '6100', 'c1000000-0000-4000-8000-000000000023', 'celeste.ocampo@kapealpas.ph',      'd2000000-0000-4000-8000-000000000023', 'celeste.ocampo@sinagapparel.ph',      'e3000000-0000-4000-8000-000000000023', 'celeste.ocampo@client.pinoytech.ph'),
    (24, 'Victor Emmanuel Alcaraz',  '09175551024', '32 McKinley Pkwy',      'Fort Bonifacio','Taguig City',   'Metro Manila',      '1634', 'c1000000-0000-4000-8000-000000000024', 'victor.alcaraz@kapealpas.ph',      'd2000000-0000-4000-8000-000000000024', 'victor.alcaraz@sinagapparel.ph',      'e3000000-0000-4000-8000-000000000024', 'victor.alcaraz@client.pinoytech.ph'),
    (25, 'Lourdes Elena Lim',        '09175551025', '200 Tomas Morato',      'Sacred Heart',  'Quezon City',   'Metro Manila',      '1103', 'c1000000-0000-4000-8000-000000000025', 'lourdes.lim@kapealpas.ph',         'd2000000-0000-4000-8000-000000000025', 'lourdes.lim@sinagapparel.ph',         'e3000000-0000-4000-8000-000000000025', 'lourdes.lim@client.pinoytech.ph'),
    (26, 'Jerome Patrick Fernandez', '09175551026', '15 Luna St',            'Poblacion',     'Iloilo City',   'Iloilo',            '5000', 'c1000000-0000-4000-8000-000000000026', 'jerome.fernandez@kapealpas.ph',    'd2000000-0000-4000-8000-000000000026', 'jerome.fernandez@sinagapparel.ph',    'e3000000-0000-4000-8000-000000000026', 'jerome.fernandez@client.pinoytech.ph'),
    (27, 'Isabel Cristina Velasco',  '09175551027', '16 Estrella St',        'Poblacion',     'Makati City',   'Metro Manila',      '1210', 'c1000000-0000-4000-8000-000000000027', 'isabel.velasco@kapealpas.ph',      'd2000000-0000-4000-8000-000000000027', 'isabel.velasco@sinagapparel.ph',      'e3000000-0000-4000-8000-000000000027', 'isabel.velasco@client.pinoytech.ph'),
    (28, 'Tristan Jude Uy',          '09175551028', '8 Gov Cuenco Ave',      'Banilad',       'Cebu City',     'Cebu',              '6000', 'c1000000-0000-4000-8000-000000000028', 'tristan.uy@kapealpas.ph',          'd2000000-0000-4000-8000-000000000028', 'tristan.uy@sinagapparel.ph',          'e3000000-0000-4000-8000-000000000028', 'tristan.uy@client.pinoytech.ph'),
    (29, 'Noemi Beatrice Salazar',   '09175551029', '9 Mabini St',           'Barangay 3',    'Silay City',    'Negros Occidental', '6116', 'c1000000-0000-4000-8000-000000000029', 'noemi.salazar@kapealpas.ph',       'd2000000-0000-4000-8000-000000000029', 'noemi.salazar@sinagapparel.ph',       'e3000000-0000-4000-8000-000000000029', 'noemi.salazar@client.pinoytech.ph'),
    (30, 'Enrique Rafael Tolentino', '09175551030', '40 CM Recto Ave',       'Sabang',        'Lipa City',     'Batangas',          '4217', 'c1000000-0000-4000-8000-000000000030', 'enrique.tolentino@kapealpas.ph',   'd2000000-0000-4000-8000-000000000030', 'enrique.tolentino@sinagapparel.ph',   'e3000000-0000-4000-8000-000000000030', 'enrique.tolentino@client.pinoytech.ph'),
    (31, 'Marisol Joy Pascual',      '09175551031', '12 Bayan-Bayanan',      'Concepcion Uno','Marikina City', 'Metro Manila',      '1807', 'c1000000-0000-4000-8000-000000000031', 'marisol.pascual@kapealpas.ph',     'd2000000-0000-4000-8000-000000000031', 'marisol.pascual@sinagapparel.ph',     'e3000000-0000-4000-8000-000000000031', 'marisol.pascual@client.pinoytech.ph'),
    (32, 'Diego Fernando Concepcion','09175551032', '90 Aguirre Ave',        'BF Homes',      'Paranaque',     'Metro Manila',      '1720', 'c1000000-0000-4000-8000-000000000032', 'diego.concepcion@kapealpas.ph',    'd2000000-0000-4000-8000-000000000032', 'diego.concepcion@sinagapparel.ph',    'e3000000-0000-4000-8000-000000000032', 'diego.concepcion@client.pinoytech.ph'),
    (33, 'Hannah Camille Dizon',     '09175551033', '55 Sumulong Hwy',       'Mayamot',       'Antipolo',      'Rizal',             '1870', 'c1000000-0000-4000-8000-000000000033', 'hannah.dizon@kapealpas.ph',        'd2000000-0000-4000-8000-000000000033', 'hannah.dizon@sinagapparel.ph',        'e3000000-0000-4000-8000-000000000033', 'hannah.dizon@client.pinoytech.ph'),
    (34, 'Carlo Vincent Morales',    '09175551034', '24 Velez St',           'Barangay 12',   'Cagayan de Oro','Misamis Oriental',  '9000', 'c1000000-0000-4000-8000-000000000034', 'carlo.morales@kapealpas.ph',       'd2000000-0000-4000-8000-000000000034', 'carlo.morales@sinagapparel.ph',       'e3000000-0000-4000-8000-000000000034', 'carlo.morales@client.pinoytech.ph'),
    (35, 'Bea Angelika Evangelista', '09175551035', '18 Taft Ave',           'Malate',        'Manila',        'Metro Manila',      '1004', 'c1000000-0000-4000-8000-000000000035', 'bea.evangelista@kapealpas.ph',     'd2000000-0000-4000-8000-000000000035', 'bea.evangelista@sinagapparel.ph',     'e3000000-0000-4000-8000-000000000035', 'bea.evangelista@client.pinoytech.ph'),
    (36, 'Katrina Louise De Leon',   '09175551036', '33 Alabang-Zapote',     'Pamplona',      'Las Pinas',     'Metro Manila',      '1740', 'c1000000-0000-4000-8000-000000000036', 'katrina.deleon@kapealpas.ph',      'd2000000-0000-4000-8000-000000000036', 'katrina.deleon@sinagapparel.ph',      'e3000000-0000-4000-8000-000000000036', 'katrina.deleon@client.pinoytech.ph'),
    (37, 'Marco Antonio Santiago',   '09175551037', '17 Paseo del Congreso', 'Catmon',        'Malolos',       'Bulacan',           '3000', 'c1000000-0000-4000-8000-000000000037', 'marco.santiago@kapealpas.ph',      'd2000000-0000-4000-8000-000000000037', 'marco.santiago@sinagapparel.ph',      'e3000000-0000-4000-8000-000000000037', 'marco.santiago@client.pinoytech.ph'),
    (38, 'Rhea Denise Padilla',      '09175551038', '61 National Hwy',       'Halang',        'Calamba',       'Laguna',            '4027', 'c1000000-0000-4000-8000-000000000038', 'rhea.padilla@kapealpas.ph',        'd2000000-0000-4000-8000-000000000038', 'rhea.padilla@sinagapparel.ph',        'e3000000-0000-4000-8000-000000000038', 'rhea.padilla@client.pinoytech.ph'),
    (39, 'Christian Paul Gonzaga',   '09175551039', '35 Lacson St',          'Barangay 17',   'Bacolod City',  'Negros Occidental', '6100', 'c1000000-0000-4000-8000-000000000039', 'christian.gonzaga@kapealpas.ph',   'd2000000-0000-4000-8000-000000000039', 'christian.gonzaga@sinagapparel.ph',   'e3000000-0000-4000-8000-000000000039', 'christian.gonzaga@client.pinoytech.ph'),
    (40, 'Samantha Nicole Roxas',    '09175551040', '21 Chino Roces Ave',    'San Lorenzo',   'Makati City',   'Metro Manila',      '1231', 'c1000000-0000-4000-8000-000000000040', 'samantha.roxas@kapealpas.ph',      'd2000000-0000-4000-8000-000000000040', 'samantha.roxas@sinagapparel.ph',      'e3000000-0000-4000-8000-000000000040', 'samantha.roxas@client.pinoytech.ph'),
    (41, 'Eduardo Jose Manalo',      '09175551041', '14 P Burgos St',        'Poblacion',     'Batangas City', 'Batangas',          '4200', 'c1000000-0000-4000-8000-000000000041', 'eduardo.manalo@kapealpas.ph',      'd2000000-0000-4000-8000-000000000041', 'eduardo.manalo@sinagapparel.ph',      'e3000000-0000-4000-8000-000000000041', 'eduardo.manalo@client.pinoytech.ph'),
    (42, 'Clarisse Mae Sarmiento',   '09175551042', '10 Capitol Commons',    'Oranbo',        'Pasig City',    'Metro Manila',      '1600', 'c1000000-0000-4000-8000-000000000042', 'clarisse.sarmiento@kapealpas.ph',  'd2000000-0000-4000-8000-000000000042', 'clarisse.sarmiento@sinagapparel.ph',  'e3000000-0000-4000-8000-000000000042', 'clarisse.sarmiento@client.pinoytech.ph');

  -- ==========================================================================
  -- A. KAPE ALPAS & SINAG APPAREL (auth.users + customers.auth_user_id)
  -- ==========================================================================
  if not v_is_agila_corp and not v_is_pinoy_db and (v_has_kape or v_has_sinag) then
    create temp table _org_target (
      uid uuid primary key, email text not null, full_name text not null, created_at timestamptz not null
    ) on commit drop;

    if v_has_kape then
      insert into _org_target
      select kape_id, lower(kape_email), full_name, '2023-01-01 08:00:00+08'::timestamptz + ((idx - 1) || ' days')::interval
      from _reg_cust_pool;
    else
      insert into _org_target
      select sinag_id, lower(sinag_email), full_name, '2023-01-01 08:00:00+08'::timestamptz + ((idx - 1) || ' days')::interval
      from _reg_cust_pool;
    end if;

    -- Insert auth.users (triggers handle_new_user() -> creates profiles & maybe extra customer row)
    insert into auth.users (
      instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
      raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
      confirmation_token, recovery_token, email_change_token_new, email_change
    )
    select
      '00000000-0000-0000-0000-000000000000'::uuid,
      t.uid, 'authenticated', 'authenticated', t.email, v_pw_hash, t.created_at,
      '{"provider":"email","providers":["email"]}'::jsonb,
      jsonb_build_object('full_name', t.full_name, 'name', t.full_name),
      t.created_at, t.created_at,
      '', '', '', ''
    from _org_target t
    where not exists (select 1 from auth.users u where u.id = t.uid or lower(u.email) = t.email);

    -- Insert auth.identities so email/password sign-in works like real accounts
    insert into auth.identities (
      id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at
    )
    select
      gen_random_uuid(), u.id, u.id::text,
      jsonb_build_object('sub', u.id::text, 'email', lower(u.email), 'email_verified', true, 'phone_verified', false),
      'email', null, u.created_at, u.created_at
    from auth.users u
    join _org_target t on t.uid = u.id
    where not exists (select 1 from auth.identities i where i.user_id = u.id and i.provider = 'email');

    -- Clean any duplicate customer row auto-created by handle_new_user() and link primary row
    delete from public.customers c
    using _org_target t
    where c.auth_user_id = t.uid
      and c.id <> t.uid
      and exists (select 1 from public.customers p where p.id = t.uid)
      and not exists (select 1 from public.orders o where o.customer_id = c.id);

    update public.customers c
    set auth_user_id = u.id
    from auth.users u
    where c.id = u.id
      and c.auth_user_id is distinct from u.id;
  end if;

  -- ==========================================================================
  -- B. PINOYTECH DB (auth.users + profiles + orders.user_id without webhook storm)
  -- ==========================================================================
  if v_is_pinoy_db then
    insert into auth.users (
      instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
      raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
      confirmation_token, recovery_token, email_change_token_new, email_change
    )
    select
      '00000000-0000-0000-0000-000000000000'::uuid,
      p.pt_id, 'authenticated', 'authenticated', lower(p.pt_email), v_pw_hash,
      '2023-01-01 08:00:00+08'::timestamptz + ((p.idx - 1) || ' days')::interval,
      '{"provider":"email","providers":["email"]}'::jsonb,
      jsonb_build_object('name', p.full_name, 'full_name', p.full_name, 'mobile', p.phone, 'address', p.street || ', ' || p.barangay || ', ' || p.city || ', ' || p.province),
      '2023-01-01 08:00:00+08'::timestamptz + ((p.idx - 1) || ' days')::interval,
      '2023-01-01 08:00:00+08'::timestamptz + ((p.idx - 1) || ' days')::interval,
      '', '', '', ''
    from _reg_cust_pool p
    where not exists (select 1 from auth.users u where u.id = p.pt_id or lower(u.email) = lower(p.pt_email));

    insert into auth.identities (
      id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at
    )
    select
      gen_random_uuid(), u.id, u.id::text,
      jsonb_build_object('sub', u.id::text, 'email', lower(u.email), 'email_verified', true, 'phone_verified', false),
      'email', null, u.created_at, u.created_at
    from auth.users u
    join _reg_cust_pool p on p.pt_id = u.id
    where not exists (select 1 from auth.identities i where i.user_id = u.id and i.provider = 'email');

    -- Ensure profiles rows exist (in case handle_new_user didn't exist or skipped)
    insert into public.profiles (id, role, name, email, mobile, property, address, created_at, updated_at)
    select
      u.id, 'customer', p.full_name, lower(p.pt_email), p.phone, 'Homeowner',
      p.street || ', ' || p.barangay || ', ' || p.city || ', ' || p.province,
      u.created_at, u.created_at
    from _reg_cust_pool p
    join auth.users u on u.id = p.pt_id
    on conflict (id) do update
      set name = excluded.name,
          email = excluded.email,
          mobile = excluded.mobile,
          address = excluded.address;

    -- Pause sync_orders webhook trigger during bulk user_id update to prevent webhook burst
    execute 'alter table public.orders disable trigger user';
    begin
      update public.orders o
      set user_id = pr.id
      from public.profiles pr
      where lower(o.contact_email) = lower(pr.email)
        and o.user_id is distinct from pr.id;
    exception when others then
      execute 'alter table public.orders enable trigger user';
      raise;
    end;
    execute 'alter table public.orders enable trigger user';
  end if;

  -- ==========================================================================
  -- C. AGILA-CORP MIRROR DB (sync customers.auth_user_id + pinoytech.profiles/orders)
  -- ==========================================================================
  if v_is_agila_corp then
    update public.customers c
    set auth_user_id = p.kape_id
    from _reg_cust_pool p
    where c.id = p.kape_id and c.auth_user_id is distinct from p.kape_id;

    update public.customers c
    set auth_user_id = p.sinag_id
    from _reg_cust_pool p
    where c.id = p.sinag_id and c.auth_user_id is distinct from p.sinag_id;

    insert into pinoytech.profiles (id, role, name, email, mobile, property, address, created_at, updated_at)
    select
      p.pt_id, 'customer', p.full_name, lower(p.pt_email), p.phone, 'Homeowner',
      p.street || ', ' || p.barangay || ', ' || p.city || ', ' || p.province,
      '2023-01-01 08:00:00+08'::timestamptz + ((p.idx - 1) || ' days')::interval,
      '2023-01-01 08:00:00+08'::timestamptz + ((p.idx - 1) || ' days')::interval
    from _reg_cust_pool p
    on conflict (id) do update
      set name = excluded.name,
          email = excluded.email,
          mobile = excluded.mobile,
          address = excluded.address;

    update pinoytech.orders o
    set user_id = pr.id
    from pinoytech.profiles pr
    where lower(o.contact_email) = lower(pr.email)
      and o.user_id is distinct from pr.id;
  end if;

  drop table if exists pg_temp._reg_verify;
  create temp table _reg_verify (
    database_role text,
    total_auth_users bigint,
    total_public_orders bigint
  );
  insert into _reg_verify
  select
    case
      when v_is_agila_corp then 'agila-corp'
      when v_is_pinoy_db then 'pinoytech'
      when v_has_kape then 'kape'
      else 'sinag'
    end,
    (select count(*) from auth.users),
    (select count(*) from public.orders);
end $$;

commit;

-- ============================================================================
-- VERIFICATION (works on Kape, Sinag, PinoyTech, and agila-corp)
-- ============================================================================
select * from _reg_verify;
