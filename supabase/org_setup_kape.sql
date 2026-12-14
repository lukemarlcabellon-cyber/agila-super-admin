-- ============================================================================
-- Kape Alpas (cofaztlpfknffqxvjqte.supabase.co)
-- Admin & Staff Webhook Sync + Auth Status RPC + Change Triggers
-- Run in Kape Alpas -> SQL Editor. Replace YOUR_INTERNAL_TRIGGER_TOKEN before running!
-- ============================================================================
begin;

create extension if not exists pg_net;

-- 1. Private config schema (inaccessible from anon / authenticated clients)
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create table if not exists private.sync_settings (
  id integer primary key default 1 check (id = 1),
  push_function_url text not null,
  internal_trigger_token text not null
);
revoke all on table private.sync_settings from public, anon, authenticated;

-- Set Kape Alpas push-admin-sync URL & your internal random trigger token:
insert into private.sync_settings (id, push_function_url, internal_trigger_token)
values (
  1,
  'https://cofaztlpfknffqxvjqte.supabase.co/functions/v1/push-admin-sync',
  'REPLACE_WITH_KAPE_INTERNAL_TRIGGER_TOKEN'
)
on conflict (id) do update
  set push_function_url = excluded.push_function_url,
      internal_trigger_token = excluded.internal_trigger_token;

-- 2. Service-role-only snapshot RPC joining organization_members + profiles + auth.users
--    (Kape Alpas profiles has full_name only; email/status/last_sign_in_at come from auth.users)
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
    om.organization_id,
    o.name as organization_name,
    om.user_id,
    coalesce(nullif(trim(p.full_name), ''), nullif(trim(u.raw_user_meta_data ->> 'full_name'), ''), split_part(coalesce(u.email, ''), '@', 1), 'Member') as full_name,
    u.email::text as email,
    om.role,
    case
      when u.banned_until is not null and u.banned_until > now() then 'Disabled'
      when u.email_confirmed_at is null or u.last_sign_in_at is null then 'Invited'
      else 'Active'
    end as status,
    u.last_sign_in_at,
    om.created_at
  from public.organization_members om
  join public.organizations o on o.id = om.organization_id
  join auth.users u on u.id = om.user_id
  left join public.profiles p on p.id = om.user_id
  order by
    case om.role when 'owner' then 0 when 'admin' then 1 when 'manager' then 2 else 3 end,
    om.created_at asc;
$$;

revoke all on function public.private_get_org_team_snapshot() from public, anon, authenticated;
grant execute on function public.private_get_org_team_snapshot() to service_role;

-- 3. Trigger helper that notifies push-admin-sync via pg_net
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

  if tg_table_schema = 'auth' and tg_table_name = 'users' then
    v_uid := coalesce(new.id, old.id);
    if not exists (select 1 from public.organization_members where user_id = v_uid) then
      return null;
    end if;
  elsif tg_table_schema = 'public' and tg_table_name = 'profiles' then
    v_uid := coalesce(new.id, old.id);
    if not exists (select 1 from public.organization_members where user_id = v_uid) then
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

drop trigger if exists trg_kape_members_sync on public.organization_members;
create trigger trg_kape_members_sync
  after insert or update or delete on public.organization_members
  for each row execute function private.trigger_push_admin_sync();

drop trigger if exists trg_kape_profiles_sync on public.profiles;
create trigger trg_kape_profiles_sync
  after update of full_name on public.profiles
  for each row execute function private.trigger_push_admin_sync();

drop trigger if exists trg_kape_auth_signin_sync on auth.users;
create trigger trg_kape_auth_signin_sync
  after update of last_sign_in_at, email_confirmed_at, banned_until, email on auth.users
  for each row execute function private.trigger_push_admin_sync();

-- 4. Optional automatic 10-minute heartbeat sync (runs if pg_cron extension is enabled)
do $$
declare
  cfg private.sync_settings%rowtype;
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    select * into cfg from private.sync_settings where id = 1;
    if cfg.push_function_url is not null and cfg.internal_trigger_token not like 'REPLACE_%' then
      perform cron.unschedule(jobid) from cron.job where jobname = 'kape_agila_admin_heartbeat';
      perform cron.schedule(
        'kape_agila_admin_heartbeat',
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
