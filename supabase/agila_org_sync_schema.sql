-- ============================================================================
-- Agila Corp Super Admin (aqngfahibsbeojustoqx)
-- Tables & RLS for Admins Sync, Staff Sync, Integration Health, & Audit Log
-- Re-runnable safely in Agila Corp -> SQL Editor.
-- ============================================================================
begin;

create extension if not exists pgcrypto;

-- 1. Ensure all 3 subsidiary organizations exist in public.organizations
insert into public.organizations (id, name)
values
  ('e9239d64-68c8-4487-80a8-67322eb9370c', 'Kape Alpas'),
  ('56e2dbe7-fc31-42a7-9861-8421924e29db', 'Sinag Apparel'),
  ('7e000000-0000-4000-8000-000000000003', 'PinoyTech Solutions')
on conflict (id) do update
  set name = excluded.name;

-- 2. Synced Organization Admin Summary (one row per org, idempotent upsert)
create table if not exists public.org_admin_sync (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null unique references public.organizations (id) on delete cascade,
  org_slug text not null unique check (org_slug in ('kape', 'sinag', 'pinoytech')),
  organization_name text not null,
  assigned_admin_id text,
  assigned_admin_name text,
  assigned_admin_role text,
  admin_email text,
  staff_count integer not null default 0,
  status text not null default 'Pending',
  last_activity_at timestamptz,
  last_synced_at timestamptz,
  sync_health text not null default 'Stale',
  owner_change_status text not null default 'idle' check (owner_change_status in ('idle', 'pending', 'applied', 'failed')),
  owner_change_target_email text,
  owner_change_target_name text,
  owner_change_error text,
  owner_change_requested_at timestamptz,
  owner_change_updated_at timestamptz,
  updated_at timestamptz not null default now()
);

-- 3. Synced Staff Accounts per Org (excluding appointed owner)
create table if not exists public.org_staff_sync (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete cascade,
  org_slug text not null check (org_slug in ('kape', 'sinag', 'pinoytech')),
  staff_id text not null,
  name text not null,
  email text,
  role text not null,
  status text not null default 'Active',
  last_sign_in_at timestamptz,
  synced_at timestamptz not null default now(),
  unique (organization_id, staff_id)
);

-- 4. Live Integration / Webhook Sync Health (one row per real org)
create table if not exists public.org_sync_status (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null unique references public.organizations (id) on delete cascade,
  org_slug text not null unique check (org_slug in ('kape', 'sinag', 'pinoytech')),
  source_name text not null,
  status text not null default 'Stale' check (status in ('Healthy', 'Delayed', 'Stale', 'Failed')),
  last_sync_at timestamptz,
  record_count integer not null default 0,
  last_error text,
  updated_at timestamptz not null default now()
);

-- 5. Recent Webhook Sync History
create table if not exists public.org_sync_history (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid references public.organizations (id) on delete cascade,
  org_slug text not null,
  source_name text not null,
  source_function text not null,
  event_type text not null,
  status text not null check (status in ('success', 'failed')),
  record_count integer not null default 0,
  error_message text,
  created_at timestamptz not null default now()
);

create index if not exists idx_org_sync_history_created on public.org_sync_history (created_at desc);

-- 6. Persistent Super Admin Audit Log
create table if not exists public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid references public.organizations (id) on delete set null,
  org_slug text not null default 'all',
  actor_email text,
  actor_role text not null default 'Super Admin',
  action text not null,
  detail text not null,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists idx_audit_logs_created on public.audit_logs (created_at desc);

-- 7. Seed baseline rows so UI renders all 3 orgs immediately until first webhook runs
insert into public.org_admin_sync (organization_id, org_slug, organization_name, status, sync_health)
values
  ('e9239d64-68c8-4487-80a8-67322eb9370c', 'kape', 'Kape Alpas', 'Unassigned', 'Stale'),
  ('56e2dbe7-fc31-42a7-9861-8421924e29db', 'sinag', 'Sinag Apparel', 'Unassigned', 'Stale'),
  ('7e000000-0000-4000-8000-000000000003', 'pinoytech', 'PinoyTech Solutions', 'Unassigned', 'Stale')
on conflict (organization_id) do nothing;

insert into public.org_sync_status (organization_id, org_slug, source_name, status)
values
  ('e9239d64-68c8-4487-80a8-67322eb9370c', 'kape', 'Kape Alpas', 'Stale'),
  ('56e2dbe7-fc31-42a7-9861-8421924e29db', 'sinag', 'Sinag Apparel', 'Stale'),
  ('7e000000-0000-4000-8000-000000000003', 'pinoytech', 'PinoyTech Solutions', 'Stale')
on conflict (organization_id) do nothing;

-- 8. Strict RLS: Super Admin read-only access (Edge Functions use service_role to write)
alter table public.org_admin_sync enable row level security;
alter table public.org_staff_sync enable row level security;
alter table public.org_sync_status enable row level security;
alter table public.org_sync_history enable row level security;
alter table public.audit_logs enable row level security;

drop policy if exists "super_admin_select_org_admin_sync" on public.org_admin_sync;
create policy "super_admin_select_org_admin_sync"
  on public.org_admin_sync for select
  using (public.is_super_admin());

drop policy if exists "super_admin_select_org_staff_sync" on public.org_staff_sync;
create policy "super_admin_select_org_staff_sync"
  on public.org_staff_sync for select
  using (public.is_super_admin());

drop policy if exists "super_admin_select_org_sync_status" on public.org_sync_status;
create policy "super_admin_select_org_sync_status"
  on public.org_sync_status for select
  using (public.is_super_admin());

drop policy if exists "super_admin_select_org_sync_history" on public.org_sync_history;
create policy "super_admin_select_org_sync_history"
  on public.org_sync_history for select
  using (public.is_super_admin());

drop policy if exists "super_admin_select_audit_logs" on public.audit_logs;
create policy "super_admin_select_audit_logs"
  on public.audit_logs for select
  using (public.is_super_admin());

grant select on public.org_admin_sync, public.org_staff_sync, public.org_sync_status, public.org_sync_history, public.audit_logs to authenticated;

commit;
