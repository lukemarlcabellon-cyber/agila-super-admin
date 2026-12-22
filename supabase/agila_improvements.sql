-- ============================================================================
-- agila_improvements.sql
-- Run in Agila Corp (aqngfahibsbeojustoqx) SQL Editor.
-- Safe & idempotent:
--   1. Revokes unauthenticated `anon` access from all 8 admin_* views.
--   2. Checks current org_sync_status across all 3 organizations.
-- ============================================================================

begin;

revoke all on public.admin_all_customers   from anon;
revoke all on public.admin_all_order_items from anon;
revoke all on public.admin_all_orders      from anon;
revoke all on public.admin_all_products    from anon;
revoke all on public.admin_monthly_revenue from anon;
revoke all on public.admin_org_admins      from anon;
revoke all on public.admin_revenue_by_org  from anon;
revoke all on public.admin_suppliers       from anon;

commit;

-- Verify current sync status for all 3 orgs
select
  org_slug,
  source_name,
  status,
  last_sync_at,
  record_count,
  last_error
from public.org_sync_status
order by source_name;
