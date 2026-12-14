-- ============================================================================
-- PinoyTech Solutions (rbigpkxiuehkqfemkjmi.supabase.co)
-- 1. Expand profiles.role check constraint -> owner, admin, manager, staff, customer
-- 2. Keep owner/admin/manager permitted in public.is_admin()
-- 3. Auth-backed snapshot RPC + pg_net sync triggers
-- Run in PinoyTech -> SQL Editor. Replace token placeholder before running!
-- ============================================================================
begin;

create extension if not exists pg_net;

-- 1. Replace existing profiles role CHECK constraint so owner/admin/manager/staff/customer are valid
do $$
declare
  r record;
begin
  for r in
    select conname
    from pg_constraint
    where conrelid = 'public.profiles'::regclass
      and contype = 'c'
      and pg_get_constraintdef(oid) ilike '%role%'
  loop
    execute format('alter table public.profiles drop constraint if exists %I', r.conname);
  end loop;
end $$;

alter table public.profiles
  add constraint profiles_role_check
  check (role in ('owner', 'admin', 'manager', 'staff', 'customer'));

-- Keep PinoyTech owner/admin/manager/staff able to pass RLS is_admin()
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles
    where id = auth.uid()
      and role in ('owner', 'admin', 'manager', 'staff')
  );
$$;

-- 2. Private config schema (inaccessible from anon / authenticated clients)
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create table if not exists private.sync_settings (
  id integer primary key default 1 check (id = 1),
  push_function_url text not null,
  internal_trigger_token text not null
);
revoke all on table private.sync_settings from public, anon, authenticated;

insert into private.sync_settings (id, push_function_url, internal_trigger_token)
values (
  1,
  'https://rbigpkxiuehkqfemkjmi.supabase.co/functions/v1/push-admin-sync',
  'REPLACE_WITH_PINOYTECH_INTERNAL_TRIGGER_TOKEN'
)
on conflict (id) do update
  set push_function_url = excluded.push_function_url,
      internal_trigger_token = case
        when excluded.internal_trigger_token not like 'REPLACE_%' then excluded.internal_trigger_token
        else private.sync_settings.internal_trigger_token
      end;

-- 3. Service-role-only snapshot RPC reading PinoyTech profiles (non-customers) + auth.users
create or replace function public.private_get_org_team_snapshot()
returns table (
  organization_id uuid,
  organization_name text,
  user_id uuid,
  full_name text,
  email text,
  role text,
  status text,
  last_sign_in_at timestamptz,
  created_at timestamptz
)
language sql
security definer
set search_path = public, auth
as $$
  select
    '7e000000-0000-4000-8000-000000000003'::uuid as organization_id,
    'PinoyTech Solutions'::text as organization_name,
    p.id as user_id,
    coalesce(nullif(trim(p.name), ''), nullif(trim(u.raw_user_meta_data ->> 'name'), ''), split_part(coalesce(u.email, p.email, ''), '@', 1), 'Member') as full_name,
    coalesce(u.email::text, p.email) as email,
    case
      when coalesce(u.raw_app_meta_data ->> 'agila_role', '') = 'owner' then 'owner'
      when p.role = 'owner' then 'owner'
      else p.role
    end as role,
    case
      when u.banned_until is not null and u.banned_until > now() then 'Disabled'
      when u.email_confirmed_at is null or u.last_sign_in_at is null then 'Invited'
      else 'Active'
    end as status,
    u.last_sign_in_at,
    p.created_at
  from public.profiles p
  join auth.users u on u.id = p.id
  where p.role in ('owner', 'admin', 'manager', 'staff')
  order by
    case
      when coalesce(u.raw_app_meta_data ->> 'agila_role', '') = 'owner' or p.role = 'owner' then 0
      when p.role = 'admin' then 1
      when p.role = 'manager' then 2
      else 3
    end,
    p.created_at asc;
$$;

revoke all on function public.private_get_org_team_snapshot() from public, anon, authenticated;
grant execute on function public.private_get_org_team_snapshot() to service_role;

-- 4. Trigger helper notifying push-admin-sync via pg_net
create or replace function private.trigger_push_admin_sync()
returns trigger
language plpgsql
security definer
set search_path = private, public, net
as $$
declare
  cfg private.sync_settings%rowtype;
  v_uid uuid;
begin
  select * into cfg from private.sync_settings where id = 1;
  if cfg.push_function_url is null or cfg.internal_trigger_token like 'REPLACE_%' then
    return null;
  end if;

  if tg_table_schema = 'public' and tg_table_name = 'profiles' then
    if coalesce(new.role, 'customer') = 'customer' and coalesce(old.role, 'customer') = 'customer' then
      return null;
    end if;
  elsif tg_table_schema = 'auth' and tg_table_name = 'users' then
    v_uid := coalesce(new.id, old.id);
    if not exists (
      select 1 from public.profiles
      where id = v_uid and role in ('owner', 'admin', 'manager', 'staff')
    ) then
      return null;
    end if;
  end if;

  perform net.http_post(
    url := cfg.push_function_url,
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-agila-trigger-token', cfg.internal_trigger_token
    ),
    body := jsonb_build_object(
      'trigger_source', tg_table_schema || '.' || tg_table_name,
      'event_type', tg_op
    )
  );
  return null;
end;
$$;

drop trigger if exists trg_pinoy_profiles_sync on public.profiles;
create trigger trg_pinoy_profiles_sync
  after insert or update of role, name, email or delete on public.profiles
  for each row execute function private.trigger_push_admin_sync();

drop trigger if exists trg_pinoy_auth_signin_sync on auth.users;
create trigger trg_pinoy_auth_signin_sync
  after update of last_sign_in_at, email_confirmed_at, banned_until, email, raw_app_meta_data on auth.users
  for each row execute function private.trigger_push_admin_sync();

-- Preserve deployed PinoyTech Vercel admin login check (profiles.role = 'admin')
-- while storing Agila owner designation in auth.users.raw_app_meta_data
update auth.users u
set raw_app_meta_data = coalesce(u.raw_app_meta_data, '{}'::jsonb) || '{"agila_role":"owner"}'::jsonb
from public.profiles p
where p.id = u.id and p.role = 'owner';

update public.profiles
set role = 'admin', updated_at = now()
where role = 'owner';

-- 5. Optional automatic 10-minute heartbeat sync (runs if pg_cron extension is enabled)
do $$
declare
  cfg private.sync_settings%rowtype;
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    select * into cfg from private.sync_settings where id = 1;
    if cfg.push_function_url is not null and cfg.internal_trigger_token not like 'REPLACE_%' then
      perform cron.unschedule(jobid) from cron.job where jobname = 'pinoytech_agila_admin_heartbeat';
      perform cron.schedule(
        'pinoytech_agila_admin_heartbeat',
        '*/10 * * * *',
        format(
          $job$select net.http_post(url := %L, headers := %L::jsonb, body := '{"trigger_source":"pg_cron_heartbeat"}'::jsonb);$job$,
          cfg.push_function_url,
          jsonb_build_object('Content-Type', 'application/json', 'x-agila-trigger-token', cfg.internal_trigger_token)::text
        )
      );
    end if;
  end if;
end $$;

commit;
