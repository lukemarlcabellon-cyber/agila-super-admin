// Agila Corp Super Admin Edge Function: org-sync-webhook
// Receives signed HMAC-SHA256 admin/staff sync payloads from Kape Alpas, Sinag Apparel, and PinoyTech.
// Required Secrets in agila-corp:
//   ORG_WEBHOOK_SECRET_KAPE
//   ORG_WEBHOOK_SECRET_SINAG
//   ORG_WEBHOOK_SECRET_PINOYTECH
//   (Built-in: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY)

import { createClient } from 'jsr:@supabase/supabase-js@2'

type OrgSlug = 'kape' | 'sinag' | 'pinoytech'

const ORG_CONFIG: Record<OrgSlug, { id: string; defaultName: string; secretEnv: string }> = {
  kape: { id: 'e9239d64-68c8-4487-80a8-67322eb9370c', defaultName: 'Kape Alpas', secretEnv: 'ORG_WEBHOOK_SECRET_KAPE' },
  sinag: { id: '56e2dbe7-fc31-42a7-9861-8421924e29db', defaultName: 'Sinag Apparel', secretEnv: 'ORG_WEBHOOK_SECRET_SINAG' },
  pinoytech: { id: '7e000000-0000-4000-8000-000000000003', defaultName: 'PinoyTech Solutions', secretEnv: 'ORG_WEBHOOK_SECRET_PINOYTECH' },
}

type SyncMemberPayload = {
  id: string
  name?: string | null
  email?: string | null
  role?: string | null
  status?: string | null
  last_sign_in?: string | null
  last_activity?: string | null
}

type OrgSyncWebhookPayload = {
  org?: string
  organization_name?: string
  assigned_admin?: SyncMemberPayload | null
  staff?: SyncMemberPayload[]
  trigger_source?: string
  actor_email?: string | null
}

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  })
}

async function hmacHex(secret: string, message: string): Promise<string> {
  const enc = new TextEncoder()
  const key = await crypto.subtle.importKey('raw', enc.encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign'])
  const sig = await crypto.subtle.sign('HMAC', key, enc.encode(message))
  return Array.from(new Uint8Array(sig)).map((b) => b.toString(16).padStart(2, '0')).join('')
}

function timingSafeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false
  let diff = 0
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i)
  return diff === 0
}

async function countOrgRecords(admin: ReturnType<typeof createClient>, slug: OrgSlug, orgId: string): Promise<number> {
  const qCount = async (fn: PromiseLike<{ count: number | null }>) => {
    const r = await fn
    return Number(r.count ?? 0)
  }
  if (slug === 'pinoytech') {
    const [p, o, oi, s, a] = await Promise.all([
      qCount(admin.schema('pinoytech').from('products').select('*', { count: 'exact', head: true })),
      qCount(admin.schema('pinoytech').from('orders').select('*', { count: 'exact', head: true })),
      qCount(admin.schema('pinoytech').from('order_items').select('*', { count: 'exact', head: true })),
      qCount(admin.from('org_staff_sync').select('*', { count: 'exact', head: true }).eq('organization_id', orgId)),
      qCount(admin.from('org_admin_sync').select('*', { count: 'exact', head: true }).eq('organization_id', orgId)),
    ])
    return p + o + oi + s + a
  }
  const [p, o, c, s, a] = await Promise.all([
    qCount(admin.from('products').select('*', { count: 'exact', head: true }).eq('organization_id', orgId)),
    qCount(admin.from('orders').select('*', { count: 'exact', head: true }).eq('organization_id', orgId)),
    qCount(admin.from('customers').select('*', { count: 'exact', head: true }).eq('organization_id', orgId)),
    qCount(admin.from('org_staff_sync').select('*', { count: 'exact', head: true }).eq('organization_id', orgId)),
    qCount(admin.from('org_admin_sync').select('*', { count: 'exact', head: true }).eq('organization_id', orgId)),
  ])
  return p + o + c + s + a
}

async function recordFailure(
  admin: ReturnType<typeof createClient>,
  slug: OrgSlug,
  orgId: string,
  sourceName: string,
  eventType: string,
  errMsg: string,
) {
  const nowIso = new Date().toISOString()
  await admin.from('org_sync_status').upsert(
    {
      organization_id: orgId,
      org_slug: slug,
      source_name: sourceName,
      status: 'Failed',
      last_error: errMsg,
      updated_at: nowIso,
    },
    { onConflict: 'organization_id' },
  )
  await admin.from('org_sync_history').insert({
    organization_id: orgId,
    org_slug: slug,
    source_name: sourceName,
    source_function: 'org-sync-webhook',
    event_type: eventType,
    status: 'failed',
    error_message: errMsg,
  })
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'Method not allowed' }, 405)

  const supabaseUrl = Deno.env.get('SUPABASE_URL')
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
  if (!supabaseUrl || !serviceRoleKey) return json({ error: 'Missing Supabase env' }, 500)
  const admin = createClient(supabaseUrl, serviceRoleKey, { auth: { persistSession: false, autoRefreshToken: false } })

  const rawBody = await req.text()
  const rawOrg = String(req.headers.get('x-agila-org') || new URL(req.url).searchParams.get('org') || '').toLowerCase()
  if (rawOrg !== 'kape' && rawOrg !== 'sinag' && rawOrg !== 'pinoytech') {
    return json({ error: 'Invalid x-agila-org header' }, 400)
  }
  const slug = rawOrg as OrgSlug
  const cfg = ORG_CONFIG[slug]

  const secret = Deno.env.get(cfg.secretEnv)
  const tsHeader = req.headers.get('x-agila-timestamp') || ''
  const sigHeader = (req.headers.get('x-agila-signature') || '').toLowerCase()

  const tsNum = Number(tsHeader)
  const nowSec = Math.floor(Date.now() / 1000)
  if (!secret || !Number.isFinite(tsNum) || Math.abs(nowSec - tsNum) > 300) {
    await recordFailure(admin, slug, cfg.id, cfg.defaultName, 'webhook_auth', 'Expired or missing timestamp/secret')
    return json({ error: 'Unauthorized: invalid timestamp or secret not configured' }, 401)
  }

  const expectedSig = await hmacHex(secret, `${tsHeader}.${rawBody}`)
  if (!timingSafeEqual(expectedSig, sigHeader)) {
    await recordFailure(admin, slug, cfg.id, cfg.defaultName, 'webhook_auth', 'Invalid webhook signature')
    return json({ error: 'Unauthorized: invalid signature' }, 401)
  }

  let payload: OrgSyncWebhookPayload
  try {
    payload = JSON.parse(rawBody) as OrgSyncWebhookPayload
  } catch {
    await recordFailure(admin, slug, cfg.id, cfg.defaultName, 'parse_json', 'Malformed JSON payload')
    return json({ error: 'Invalid JSON payload' }, 400)
  }

  const orgName = String(payload.organization_name || cfg.defaultName).trim() || cfg.defaultName
  const assigned = payload.assigned_admin || null
  const staff = Array.isArray(payload.staff) ? payload.staff : []
  const nowIso = new Date().toISOString()

  try {
    // Check existing pending owner change so we can mark it applied once the new owner syncs back
    const { data: existingAdminRow } = await admin
      .from('org_admin_sync')
      .select('owner_change_status, owner_change_target_email')
      .eq('organization_id', cfg.id)
      .maybeSingle()

    const incomingEmail = assigned?.email ? String(assigned.email).trim().toLowerCase() : null
    const targetEmail = existingAdminRow?.owner_change_target_email ? String(existingAdminRow.owner_change_target_email).trim().toLowerCase() : null
    const shouldMarkApplied = existingAdminRow?.owner_change_status === 'pending' && Boolean(targetEmail && incomingEmail === targetEmail)

    const adminUpsert: Record<string, unknown> = {
      organization_id: cfg.id,
      org_slug: slug,
      organization_name: orgName,
      assigned_admin_id: assigned?.id ? String(assigned.id) : null,
      assigned_admin_name: assigned?.name ? String(assigned.name) : null,
      assigned_admin_role: assigned?.role ? String(assigned.role) : null,
      admin_email: incomingEmail,
      staff_count: staff.length,
      status: assigned ? String(assigned.status || 'Active') : 'Unassigned',
      last_activity_at: assigned?.last_activity ?? assigned?.last_sign_in ?? null,
      last_synced_at: nowIso,
      sync_health: 'Healthy',
      updated_at: nowIso,
    }
    if (shouldMarkApplied) {
      adminUpsert.owner_change_status = 'applied'
      adminUpsert.owner_change_error = null
      adminUpsert.owner_change_updated_at = nowIso
    }

    const { error: adminErr } = await admin.from('org_admin_sync').upsert(adminUpsert, { onConflict: 'organization_id' })
    if (adminErr) throw new Error(adminErr.message)

    // Sync org_staff_sync idempotently (upsert current staff + remove staff no longer in payload)
    const staffRows = staff.filter((m) => m && m.id).map((m) => ({
      organization_id: cfg.id,
      org_slug: slug,
      staff_id: String(m.id),
      name: String(m.name || m.email || 'Staff Member'),
      email: m.email ? String(m.email).toLowerCase() : null,
      role: String(m.role || 'staff'),
      status: String(m.status || 'Active'),
      last_sign_in_at: m.last_sign_in ?? null,
      synced_at: nowIso,
    }))

    if (staffRows.length > 0) {
      const { error: staffErr } = await admin.from('org_staff_sync').upsert(staffRows, { onConflict: 'organization_id,staff_id' })
      if (staffErr) throw new Error(staffErr.message)

      const keepIds = new Set(staffRows.map((s) => s.staff_id))
      const { data: currentStaff } = await admin.from('org_staff_sync').select('id, staff_id').eq('organization_id', cfg.id)
      const removeIds = (currentStaff || []).filter((r) => !keepIds.has(String(r.staff_id))).map((r) => r.id)
      if (removeIds.length > 0) {
        await admin.from('org_staff_sync').delete().in('id', removeIds)
      }
    } else {
      await admin.from('org_staff_sync').delete().eq('organization_id', cfg.id)
    }

    const totalRecords = await countOrgRecords(admin, slug, cfg.id)

    await admin.from('org_sync_status').upsert(
      {
        organization_id: cfg.id,
        org_slug: slug,
        source_name: orgName,
        status: 'Healthy',
        last_sync_at: nowIso,
        record_count: totalRecords,
        last_error: null,
        updated_at: nowIso,
      },
      { onConflict: 'organization_id' },
    )

    const triggerSrc = String(payload.trigger_source || 'webhook')
    await admin.from('org_sync_history').insert({
      organization_id: cfg.id,
      org_slug: slug,
      source_name: orgName,
      source_function: 'org-sync-webhook',
      event_type: triggerSrc,
      status: 'success',
      record_count: totalRecords,
    })

    await admin.from('audit_logs').insert({
      organization_id: cfg.id,
      org_slug: slug,
      actor_email: payload.actor_email || incomingEmail || 'system@webhook',
      actor_role: 'Org Webhook Sync',
      action: shouldMarkApplied ? 'Owner change synced' : 'Admin & staff synced',
      detail: `${orgName}: ${assigned?.name || incomingEmail || 'Unassigned'} (${assigned?.role || '—'}), ${staffRows.length} staff`,
      metadata: { trigger_source: triggerSrc, staff_count: staffRows.length },
    })

    return json({ ok: true, org: slug, staff_count: staffRows.length, record_count: totalRecords })
  } catch (err) {
    const msg = err instanceof Error ? err.message : String(err)
    console.error('[org-sync-webhook]', slug, msg)
    await recordFailure(admin, slug, cfg.id, orgName, String(payload.trigger_source || 'webhook'), msg)
    return json({ error: msg }, 500)
  }
})
