-- ============================================================================
-- migration_real_reference_numbers.sql
-- Safe, transactional, idempotent migration to replace all '%-SAMPLE-%' order
-- reference numbers with real org formats, update child FKs, add UNIQUE +
-- CHECK format constraints, and scrub any remaining 'SAMPLE' strings.
--
-- Auto-detects which database it is running on:
--   1. KAPE ALPAS   (cofaztlpfknffqxvjqte) : KA-YYYYMMDD-6HEX
--   2. SINAG        (wjkzsvanblyeepaujugd) : SIN-YYYYMMDD-8HEX
--   3. PINOYTECH    (rbigpkxiuehkqfemkjmi) : PT-YYYY-8HEX
--   4. AGILA CORP   (aqngfahibsbeojustoqx) : cleans mirror public + pinoytech
-- ============================================================================
begin;

-- Persistent mapping table for auditability & rollback
create table if not exists public.ref_migration_map (
  org_code    text        not null,
  old_ref     text        not null,
  new_ref     text        not null,
  migrated_at timestamptz not null default now(),
  primary key (org_code, old_ref),
  unique (org_code, new_ref)
);

alter table public.ref_migration_map enable row level security;
revoke all on table public.ref_migration_map from public, anon, authenticated;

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

  rec       record;
  fk        record;
  v_salt    integer;
  v_date_s  text;
  v_cand    text;
  v_bad_cnt integer;
  v_bad_list text;
  v_uniq_exists boolean;
begin
  if to_regclass('public.organizations') is not null then
    select exists(select 1 from public.organizations where id = c_kape_org)  into v_has_kape;
    select exists(select 1 from public.organizations where id = c_sinag_org) into v_has_sinag;
  end if;

  -- ==========================================================================
  -- A. PINOYTECH DB (public.orders.id is text PK; children ref orders(id))
  -- ==========================================================================
  if v_is_pinoy_db then
    -- Confirm existing non-SAMPLE real rows already pass PT-YYYY-8HEX
    select count(*), string_agg(id, ', ')
    into v_bad_cnt, v_bad_list
    from public.orders
    where id not like '%-SAMPLE-%'
      and id !~ '^PT-\d{4}-[0-9A-F]{8}$';

    if v_bad_cnt > 0 then
      raise exception 'PINOYTECH preflight failed: % non-SAMPLE row(s) violate ^PT-\d{4}-[0-9A-F]{8}$: %', v_bad_cnt, v_bad_list;
    end if;

    -- Replace only '%-SAMPLE-%' order IDs deterministically
    for rec in
      select row_number() over (order by created_at asc, id asc) as rn, *
      from public.orders
      where id like '%-SAMPLE-%'
      order by created_at asc, id asc
    loop
      v_date_s := to_char(rec.created_at at time zone 'Asia/Manila', 'YYYY');
      v_salt := 0;
      loop
        v_cand := 'PT-' || v_date_s || '-' ||
                  upper(substr(md5('pinoytech|' || rec.created_at::text || '|' || rec.rn::text || '|' || v_salt::text), 1, 8));
        exit when not exists (select 1 from public.orders where id = v_cand)
              and not exists (select 1 from public.ref_migration_map where org_code = 'PINOYTECH' and new_ref = v_cand);
        v_salt := v_salt + 1;
        if v_salt > 500 then
          raise exception 'Could not find collision-free PT ref for %', rec.id;
        end if;
      end loop;

      insert into public.ref_migration_map (org_code, old_ref, new_ref)
      values ('PINOYTECH', rec.id, v_cand)
      on conflict (org_code, old_ref) do nothing;

      insert into public.orders (
        id, user_id, request_id, email, delivery_method, delivery_fee, payment_method,
        paid, status, contact_name, contact_email, contact_mobile, customer_type,
        street, barangay, city, province, zip, install_date, install_slot,
        install_property, install_notes, created_at
      ) values (
        v_cand, rec.user_id, 'REQ-' || v_cand,
        regexp_replace(replace(rec.email, '@sample.ph', '@client.pinoytech.ph'), 'sample', 'client', 'gi'),
        rec.delivery_method, rec.delivery_fee, rec.payment_method,
        rec.paid, rec.status,
        regexp_replace(rec.contact_name, 'sample', 'Client', 'gi'),
        regexp_replace(replace(rec.contact_email, '@sample.ph', '@client.pinoytech.ph'), 'sample', 'client', 'gi'),
        rec.contact_mobile, rec.customer_type,
        rec.street, rec.barangay, rec.city, rec.province, rec.zip,
        rec.install_date, rec.install_slot, rec.install_property,
        case when rec.install_notes ~* 'sample' then 'Verified deployment order' else rec.install_notes end,
        rec.created_at
      );

      -- Repoint all child tables referencing public.orders(id)
      for fk in
        select n.nspname as sch, c.relname as tbl, a.attname as col
        from pg_constraint con
        join pg_class c on c.oid = con.conrelid
        join pg_namespace n on n.oid = c.relnamespace
        join pg_attribute a on a.attrelid = con.conrelid and a.attnum = con.conkey[1]
        where con.contype = 'f'
          and con.confrelid = 'public.orders'::regclass
      loop
        execute format('update %I.%I set %I = $1 where %I = $2', fk.sch, fk.tbl, fk.col, fk.col)
        using v_cand, rec.id;
      end loop;

      delete from public.orders where id = rec.id;
    end loop;

    -- Scrub any remaining SAMPLE text in orders / products / profiles / service_requests
    update public.orders
    set
      request_id     = case when request_id ~* 'sample' then 'REQ-' || id else request_id end,
      email          = case when email ~* 'sample' then regexp_replace(replace(email, '@sample.ph', '@client.pinoytech.ph'), 'sample', 'client', 'gi') else email end,
      contact_email  = case when contact_email ~* 'sample' then regexp_replace(replace(contact_email, '@sample.ph', '@client.pinoytech.ph'), 'sample', 'client', 'gi') else contact_email end,
      contact_name   = case when contact_name ~* 'sample' then regexp_replace(contact_name, 'sample', 'Client', 'gi') else contact_name end,
      install_notes  = case when install_notes ~* 'sample' then 'Verified deployment order' else install_notes end
    where request_id ~* 'sample' or email ~* 'sample' or contact_email ~* 'sample' or contact_name ~* 'sample' or coalesce(install_notes,'') ~* 'sample';

    -- Migrate pt-sample-* product IDs safely if present
    for rec in
      select * from public.products where id ~* 'sample' or coalesce(sku,'') ~* 'sample' or name ~* 'sample' or description ~* 'sample'
    loop
      v_cand := case when rec.id ~* 'sample' then regexp_replace(rec.id, 'sample', 'kit', 'gi') else rec.id end;
      if v_cand <> rec.id then
        if not exists (select 1 from public.products where id = v_cand) then
          insert into public.products (
            id, sku, name, category, price, stock, description, specs, eligible, bundle,
            components, warranty, accent, image, low_stock, created_at, updated_at
          ) values (
            v_cand,
            replace(coalesce(rec.sku, ''), 'PT-SMP-', 'PT-KIT-'),
            btrim(regexp_replace(rec.name, '\s*\(Sample Kit\)', '', 'gi')),
            rec.category, rec.price, rec.stock,
            regexp_replace(rec.description, '\msample\M', 'verified', 'gi'),
            rec.specs, rec.eligible, rec.bundle, rec.components, rec.warranty,
            rec.accent, rec.image, rec.low_stock, rec.created_at, now()
          );
        end if;
        update public.order_items set product_id = v_cand, product_name = btrim(regexp_replace(product_name, '\s*\(Sample Kit\)', '', 'gi')) where product_id = rec.id;
        if to_regclass('public.cart_items') is not null then
          update public.cart_items set product_id = v_cand where product_id = rec.id;
        end if;
        delete from public.products where id = rec.id;
      else
        update public.products
        set
          sku         = replace(coalesce(sku, ''), 'PT-SMP-', 'PT-KIT-'),
          name        = btrim(regexp_replace(name, '\s*\(Sample Kit\)', '', 'gi')),
          description = regexp_replace(description, '\msample\M', 'verified', 'gi')
        where id = rec.id;
      end if;
    end loop;

    if to_regclass('public.service_requests') is not null then
      update public.service_requests
      set
        subject = regexp_replace(subject, '\msample\M', 'Client', 'gi'),
        details = regexp_replace(details, '\msample\M', 'Verified', 'gi')
      where subject ~* 'sample' or details ~* 'sample';
    end if;

    -- Final check & add format constraint (id is already PK/UNIQUE)
    select count(*) into v_bad_cnt from public.orders where id !~ '^PT-\d{4}-[0-9A-F]{8}$';
    if v_bad_cnt > 0 then
      raise exception 'PINOYTECH verification failed: % row(s) violate format check', v_bad_cnt;
    end if;

    alter table public.orders drop constraint if exists orders_ref_format_chk;
    alter table public.orders add constraint orders_ref_format_chk check (id ~ '^PT-\d{4}-[0-9A-F]{8}$');
  end if;

  -- ==========================================================================
  -- B. KAPE ALPAS & SINAG APPAREL (public.orders.order_number; children ref uuid id)
  -- ==========================================================================
  if not v_is_agila_corp and not v_is_pinoy_db and (v_has_kape or v_has_sinag) then
    declare
      v_org_id   uuid   := case when v_has_kape then c_kape_org else c_sinag_org end;
      v_org_code text   := case when v_has_kape then 'KAPE' else 'SINAG' end;
      v_prefix   text   := case when v_has_kape then 'KA' else 'SIN' end;
      v_regex    text   := case when v_has_kape then '^KA-\d{8}-[0-9A-F]{6}$' else '^SIN-\d{8}-[0-9A-F]{8}$' end;
      v_hex_len  int    := case when v_has_kape then 6 else 8 end;
      v_seed_tag text   := case when v_has_kape then 'kape' else 'sinag' end;
    begin
      -- Preflight: verify all non-SAMPLE real rows pass format before adding CHECK
      select count(*), string_agg(order_number, ', ')
      into v_bad_cnt, v_bad_list
      from public.orders
      where order_number not like '%-SAMPLE-%'
        and order_number !~ v_regex;

      if v_bad_cnt > 0 then
        raise exception '% preflight failed: % existing row(s) violate %: %', v_org_code, v_bad_cnt, v_regex, v_bad_list;
      end if;

      -- Replace '%-SAMPLE-%' order_numbers deterministically
      for rec in
        select row_number() over (order by placed_at asc, id asc) as rn, id, order_number, placed_at
        from public.orders
        where organization_id = v_org_id
          and order_number like '%-SAMPLE-%'
        order by placed_at asc, id asc
      loop
        v_date_s := to_char(rec.placed_at at time zone 'Asia/Manila', 'YYYYMMDD');
        v_salt := 0;
        loop
          v_cand := v_prefix || '-' || v_date_s || '-' ||
                    upper(substr(md5(v_seed_tag || '|' || rec.placed_at::text || '|' || rec.rn::text || '|' || v_salt::text), 1, v_hex_len));
          exit when not exists (select 1 from public.orders where order_number = v_cand)
                and not exists (select 1 from public.ref_migration_map where org_code = v_org_code and new_ref = v_cand);
          v_salt := v_salt + 1;
          if v_salt > 500 then
            raise exception 'Could not find collision-free % ref for %', v_org_code, rec.order_number;
          end if;
        end loop;

        insert into public.ref_migration_map (org_code, old_ref, new_ref)
        values (v_org_code, rec.order_number, v_cand)
        on conflict (org_code, old_ref) do nothing;

        update public.orders set order_number = v_cand where id = rec.id;

        -- Defensive update if any custom FK references orders(order_number)
        for fk in
          select n.nspname as sch, c.relname as tbl, a.attname as col
          from pg_constraint con
          join pg_class c on c.oid = con.conrelid
          join pg_namespace n on n.oid = c.relnamespace
          join pg_attribute a on a.attrelid = con.conrelid and a.attnum = con.conkey[1]
          join pg_attribute pa on pa.attrelid = con.confrelid and pa.attnum = con.confkey[1]
          where con.contype = 'f'
            and con.confrelid = 'public.orders'::regclass
            and pa.attname = 'order_number'
        loop
          execute format('update %I.%I set %I = $1 where %I = $2', fk.sch, fk.tbl, fk.col, fk.col)
          using v_cand, rec.order_number;
        end loop;
      end loop;

      -- Scrub any remaining SAMPLE text in customers, suppliers, products, orders
      update public.customers
      set
        full_name = case when full_name ~* 'sample' then regexp_replace(full_name, '\msample\M', 'Customer', 'gi') else full_name end,
        email     = case when email ~* 'sample' then regexp_replace(replace(replace(email, '@kapealpas.test', '@kapealpas.ph'), '@sinag.test', '@sinagapparel.ph'), '^sample\.?', '', 'i') else email end
      where organization_id = v_org_id
        and (full_name ~* 'sample' or coalesce(email,'') ~* 'sample');

      update public.suppliers
      set notes = regexp_replace(notes, '\msample\M', 'Partner', 'gi')
      where organization_id = v_org_id and coalesce(notes,'') ~* 'sample';

      update public.products
      set
        name = regexp_replace(name, '\msample\M', 'House', 'gi'),
        slug = regexp_replace(slug, '^sample-', 'house-', 'i')
      where organization_id = v_org_id and (name ~* 'sample' or slug ~* 'sample');

      update public.orders
      set shipping_address = regexp_replace(shipping_address::text, 'sample', 'verified', 'gi')::jsonb
      where organization_id = v_org_id and shipping_address::text ~* 'sample';

      -- Ensure UNIQUE constraint exists on order_number
      select exists (
        select 1
        from pg_constraint con
        join pg_attribute a on a.attrelid = con.conrelid and a.attnum = any(con.conkey)
        where con.conrelid = 'public.orders'::regclass
          and con.contype = 'u'
          and array_length(con.conkey, 1) = 1
          and a.attname = 'order_number'
      ) into v_uniq_exists;

      if not v_uniq_exists then
        alter table public.orders add constraint orders_order_number_key unique (order_number);
      end if;

      -- Final verification before adding format CHECK
      select count(*) into v_bad_cnt from public.orders where order_number !~ v_regex;
      if v_bad_cnt > 0 then
        raise exception '% verification failed: % row(s) violate %', v_org_code, v_bad_cnt, v_regex;
      end if;

      alter table public.orders drop constraint if exists orders_ref_format_chk;
      execute format('alter table public.orders add constraint orders_ref_format_chk check (order_number ~ %L)', v_regex);
    end;
  end if;

  -- ==========================================================================
  -- C. AGILA-CORP MIRROR DB (cleanup if run directly in Super Admin project)
  -- ==========================================================================
  if v_is_agila_corp then
    -- Mirror PinoyTech schema orders & items
    for rec in
      select row_number() over (order by created_at asc, id asc) as rn, *
      from pinoytech.orders
      where id like '%-SAMPLE-%'
      order by created_at asc, id asc
    loop
      v_date_s := to_char(rec.created_at at time zone 'Asia/Manila', 'YYYY');
      v_salt := 0;
      loop
        v_cand := 'PT-' || v_date_s || '-' ||
                  upper(substr(md5('pinoytech|' || rec.created_at::text || '|' || rec.rn::text || '|' || v_salt::text), 1, 8));
        exit when not exists (select 1 from pinoytech.orders where id = v_cand);
        v_salt := v_salt + 1;
      end loop;

      insert into public.ref_migration_map (org_code, old_ref, new_ref)
      values ('PINOYTECH', rec.id, v_cand)
      on conflict (org_code, old_ref) do nothing;

      if not exists (select 1 from pinoytech.orders where id = v_cand) then
        insert into pinoytech.orders (
          id, user_id, request_id, email, delivery_method, delivery_fee, payment_method,
          paid, status, contact_name, contact_email, contact_mobile, customer_type,
          street, barangay, city, province, zip, install_date, install_slot,
          install_property, install_notes, created_at
        ) values (
          v_cand, rec.user_id, 'REQ-' || v_cand,
          regexp_replace(replace(rec.email, '@sample.ph', '@client.pinoytech.ph'), 'sample', 'client', 'gi'),
          rec.delivery_method, rec.delivery_fee, rec.payment_method,
          rec.paid, rec.status, rec.contact_name,
          regexp_replace(replace(rec.contact_email, '@sample.ph', '@client.pinoytech.ph'), 'sample', 'client', 'gi'),
          rec.contact_mobile, rec.customer_type,
          rec.street, rec.barangay, rec.city, rec.province, rec.zip,
          rec.install_date, rec.install_slot, rec.install_property,
          case when rec.install_notes ~* 'sample' then 'Verified deployment order' else rec.install_notes end,
          rec.created_at
        );
      end if;
      update pinoytech.order_items set order_id = v_cand where order_id = rec.id;
      delete from pinoytech.orders where id = rec.id;
    end loop;

    -- Scrub any remaining SAMPLE fields in mirror
    update pinoytech.orders
    set request_id = case when request_id ~* 'sample' then 'REQ-' || id else request_id end,
        email = regexp_replace(replace(email, '@sample.ph', '@client.pinoytech.ph'), 'sample', 'client', 'gi'),
        contact_email = regexp_replace(replace(contact_email, '@sample.ph', '@client.pinoytech.ph'), 'sample', 'client', 'gi'),
        install_notes = case when coalesce(install_notes,'') ~* 'sample' then 'Verified deployment order' else install_notes end
    where request_id ~* 'sample' or email ~* 'sample' or contact_email ~* 'sample' or coalesce(install_notes,'') ~* 'sample';

    update pinoytech.order_items
    set product_id   = regexp_replace(product_id, 'sample', 'kit', 'gi'),
        product_name = btrim(regexp_replace(product_name, '\s*\(Sample Kit\)', '', 'gi'))
    where product_id ~* 'sample' or product_name ~* 'sample';

    delete from pinoytech.products where id ~* 'sample' and exists (select 1 from pinoytech.products p2 where p2.id = regexp_replace(products.id, 'sample', 'kit', 'gi'));
    update pinoytech.products
    set id = regexp_replace(id, 'sample', 'kit', 'gi'),
        sku = replace(coalesce(sku,''), 'PT-SMP-', 'PT-KIT-'),
        name = btrim(regexp_replace(name, '\s*\(Sample Kit\)', '', 'gi'))
    where id ~* 'sample' or coalesce(sku,'') ~* 'sample' or name ~* 'sample';

    -- Mirror public.orders (Kape & Sinag)
    for rec in
      select row_number() over (partition by organization_id order by placed_at asc, id asc) as rn, id, organization_id, order_number, placed_at
      from public.orders
      where order_number like '%-SAMPLE-%'
      order by organization_id, placed_at asc, id asc
    loop
      v_date_s := to_char(rec.placed_at at time zone 'Asia/Manila', 'YYYYMMDD');
      v_salt := 0;
      loop
        if rec.organization_id = c_kape_org then
          v_cand := 'KA-' || v_date_s || '-' || upper(substr(md5('kape|' || rec.placed_at::text || '|' || rec.rn::text || '|' || v_salt::text), 1, 6));
        else
          v_cand := 'SIN-' || v_date_s || '-' || upper(substr(md5('sinag|' || rec.placed_at::text || '|' || rec.rn::text || '|' || v_salt::text), 1, 8));
        end if;
        exit when not exists (select 1 from public.orders where order_number = v_cand);
        v_salt := v_salt + 1;
      end loop;
      insert into public.ref_migration_map (org_code, old_ref, new_ref)
      values (case when rec.organization_id = c_kape_org then 'KAPE' else 'SINAG' end, rec.order_number, v_cand)
      on conflict (org_code, old_ref) do nothing;
      update public.orders set order_number = v_cand where id = rec.id;
    end loop;

    update public.customers
    set email = regexp_replace(replace(replace(email, '@kapealpas.test', '@kapealpas.ph'), '@sinag.test', '@sinagapparel.ph'), '^sample\.?', '', 'i')
    where coalesce(email,'') ~* 'sample';
    update public.suppliers set notes = regexp_replace(notes, '\msample\M', 'Partner', 'gi') where coalesce(notes,'') ~* 'sample';
    update public.products set name = regexp_replace(name, '\msample\M', 'House', 'gi'), slug = regexp_replace(slug, '^sample-', 'house-', 'i') where name ~* 'sample' or slug ~* 'sample';
  end if;
end $$;

commit;

-- ============================================================================
-- VERIFICATION QUERIES (works on Kape, Sinag, PinoyTech, and agila-corp)
-- Expected: rows_with_sample = 0, duplicate_refs = 0, format_violations = 0
-- ============================================================================
with order_rows as (
  select
    coalesce(to_jsonb(o) ->> 'order_number', to_jsonb(o) ->> 'id') as ref,
    to_jsonb(o)::text as row_txt,
    case
      when (to_jsonb(o) ->> 'organization_id') = 'e9239d64-68c8-4487-80a8-67322eb9370c' then '^KA-\d{8}-[0-9A-F]{6}$'
      when (to_jsonb(o) ->> 'organization_id') = '56e2dbe7-fc31-42a7-9861-8421924e29db' then '^SIN-\d{8}-[0-9A-F]{8}$'
      else '^PT-\d{4}-[0-9A-F]{8}$'
    end as pat
  from public.orders o
)
select
  count(*)                                                     as total_orders,
  count(*) filter (where ref ~* 'sample' or row_txt ~* 'sample') as rows_with_sample,
  count(*) - count(distinct ref)                               as duplicate_refs,
  count(*) filter (where ref !~ pat)                           as format_violations,
  (select count(*) from public.ref_migration_map)              as mapped_refs_count
from order_rows;
