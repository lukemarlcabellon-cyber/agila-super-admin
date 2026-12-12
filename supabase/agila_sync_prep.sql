-- Agila Super Admin (agila-corp): prepare mirror tables for cross-database webhook sync.
-- Run once in the agila-corp SQL Editor before turning on webhooks from the 3 org databases.
begin;

-- 1. Drop foreign keys on mirrored tables that point to auth.users or subscriptions,
--    because each org now has its own separate auth.users table.
do $$
declare
  r record;
begin
  for r in
    select
      n.nspname as schema_name,
      c.relname as table_name,
      con.conname as constraint_name
    from pg_constraint con
    join pg_class c on c.oid = con.conrelid
    join pg_namespace n on n.oid = c.relnamespace
    join pg_class fc on fc.oid = con.confrelid
    join pg_namespace fn on fn.oid = fc.relnamespace
    where con.contype = 'f'
      and (
        (n.nspname = 'public' and c.relname in ('customers', 'orders', 'stock_adjustments')
         and ((fn.nspname = 'auth' and fc.relname = 'users') or (fn.nspname = 'public' and fc.relname = 'subscriptions')))
        or
        (n.nspname = 'pinoytech' and c.relname in ('profiles', 'orders')
         and fn.nspname = 'auth' and fc.relname = 'users')
      )
  loop
    execute format('alter table %I.%I drop constraint if exists %I', r.schema_name, r.table_name, r.constraint_name);
  end loop;
end $$;

-- 2. Ensure the Edge Function service_role can read/write pinoytech and public mirror tables
grant usage on schema pinoytech to service_role;
grant all on all tables in schema pinoytech to service_role;
grant all on all sequences in schema pinoytech to service_role;

commit;
