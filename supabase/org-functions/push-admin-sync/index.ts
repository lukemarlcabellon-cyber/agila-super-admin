// Deploy in EACH Org DB (Kape Alpas, Sinag Apparel, PinoyTech Solutions) as Edge Function: push-admin-sync
// Required Secrets in that Org DB:
//   ORG_SLUG                    = 'kape' | 'sinag' | 'pinoytech'
//   AGILA_WEBHOOK_URL           = 'https://aqngfahibsbeojustoqx.supabase.co/functions/v1/org-sync-webhook'
//   AGILA_WEBHOOK_SECRET        = <same per-org secret set in agila-corp ORG_WEBHOOK_SECRET_<ORG>>
//   AGILA_INTERNAL_TRIGGER_TOKEN = <same token inserted into private.sync_settings in this org DB>
//   (Built-in: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY)

import { createClient } from 'jsr:@supabase/supabase-js@2'

type SnapshotRow = {
  organization_id: string
  organization_name: string
  user_id: string
  full_name: string
  email: string | null
  role: string
  status: string
  last_sign_in_at: string | null
  created_at: string
}

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } })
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

export async function pushSnapshotToAgila(
  admin: ReturnType<typeof createClient>,
  orgSlug: string,
  webhookUrl: string,
  webhookSecret: string,
  triggerSource = 'manual',
  actorEmail: string | null = null,
) {
  const { data: rows, error: rpcErr } = await admin.rpc('private_get_org_team_snapshot')
  if (rpcErr) throw new Error(`private_get_org_team_snapshot failed: ${rpcErr.message}`)

  const members = (rows || []) as SnapshotRow[]
  const defaultNames: Record<string, string> = {
    kape: 'Kape Alpas',
    sinag: 'Sinag Apparel',
    pinoytech: 'PinoyTech Solutions',
  }
  const orgName = members[0]?.organization_name || defaultNames[orgSlug] || orgSlug
  const ownerRow = members.find((m) => String(m.role).toLowerCase() === 'owner') || members[0] || null
  const staffRows = ownerRow ? members.filter((m) => m.user_id !== ownerRow.user_id) : []

  const payload = {
    org: orgSlug,
    organization_name: orgName,
    trigger_source: triggerSource,
    actor_email: actorEmail,
    assigned_admin: ownerRow
      ? {
          id: ownerRow.user_id,
          name: ownerRow.full_name,
          email: ownerRow.email,
          role: ownerRow.role,
          status: ownerRow.status,
          last_activity: ownerRow.last_sign_in_at,
        }
      : null,
    staff: staffRows.map((s) => ({
      id: s.user_id,
      name: s.full_name,
      email: s.email,
      role: s.role,
      status: s.status,
      last_sign_in: s.last_sign_in_at,
    })),
  }

  const rawBody = JSON.stringify(payload)
  const timestamp = String(Math.floor(Date.now() / 1000))
  const signature = await hmacHex(webhookSecret, `${timestamp}.${rawBody}`)

  const res = await fetch(webhookUrl, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'x-agila-org': orgSlug,
      'x-agila-timestamp': timestamp,
      'x-agila-signature': signature,
    },
    body: rawBody,
  })
  const text = await res.text()
  if (!res.ok) throw new Error(`Agila org-sync-webhook HTTP ${res.status}: ${text}`)
  return { payload, responseText: text }
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'Method not allowed' }, 405)

  const orgSlug = String(Deno.env.get('ORG_SLUG') || '').toLowerCase()
  const webhookUrl = Deno.env.get('AGILA_WEBHOOK_URL')
  const webhookSecret = Deno.env.get('AGILA_WEBHOOK_SECRET')
  const internalToken = Deno.env.get('AGILA_INTERNAL_TRIGGER_TOKEN')
  const supabaseUrl = Deno.env.get('SUPABASE_URL')
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')

  if (!orgSlug || !webhookUrl || !webhookSecret || !supabaseUrl || !serviceRoleKey) {
    return json({ error: 'Missing required Edge Function environment secrets' }, 500)
  }

  const rawBody = await req.text()
  const providedTriggerToken = req.headers.get('x-agila-trigger-token') || ''
  const sigHeader = (req.headers.get('x-agila-signature') || '').toLowerCase()
  const tsHeader = req.headers.get('x-agila-timestamp') || ''

  let authorized = false
  if (internalToken && providedTriggerToken && timingSafeEqual(internalToken, providedTriggerToken)) {
    authorized = true
  } else if (sigHeader && tsHeader) {
    const tsNum = Number(tsHeader)
    const nowSec = Math.floor(Date.now() / 1000)
    if (Number.isFinite(tsNum) && Math.abs(nowSec - tsNum) <= 300) {
      const expected = await hmacHex(webhookSecret, `${tsHeader}.${rawBody}`)
      if (timingSafeEqual(expected, sigHeader)) authorized = true
    }
  }

  if (!authorized) return json({ error: 'Unauthorized' }, 401)

  let meta: { trigger_source?: string; requested_by?: string } = {}
  try { meta = JSON.parse(rawBody || '{}') } catch { meta = {} }

  const admin = createClient(supabaseUrl, serviceRoleKey, { auth: { persistSession: false, autoRefreshToken: false } })
  try {
    const out = await pushSnapshotToAgila(
      admin,
      orgSlug,
      webhookUrl,
      webhookSecret,
      meta.trigger_source || (meta.requested_by ? 'super_admin_sync_now' : 'db_trigger'),
      meta.requested_by || null,
    )
    return json({ ok: true, org: orgSlug, staff_count: out.payload.staff.length })
  } catch (err) {
    const msg = err instanceof Error ? err.message : String(err)
    console.error('[push-admin-sync]', orgSlug, msg)
    return json({ error: msg }, 500)
  }
})
