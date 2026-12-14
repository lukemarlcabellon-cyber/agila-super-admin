// Agila Corp Super Admin Edge Function: admin-org-dispatch
// Authenticated Super Admin caller only (`is_super_admin()` verified on caller JWT).
// Actions:
//   - sync_now: triggers push-admin-sync in target org Supabase project (signed HMAC)
//   - assign_owner / retry_owner: records pending owner change, calls apply-owner-change in target org DB
// Required Secrets in agila-corp:
//   ORG_WEBHOOK_SECRET_KAPE, ORG_WEBHOOK_SECRET_SINAG, ORG_WEBHOOK_SECRET_PINOYTECH
//   (Built-in: SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY)

import { createClient } from 'jsr:@supabase/supabase-js@2'

type OrgSlug = 'kape' | 'sinag' | 'pinoytech'

const ORG_TARGETS: Record<OrgSlug, { id: string; name: string; projectUrl: string; secretEnv: string }> = {
  kape: { id: 'e9239d64-68c8-4487-80a8-67322eb9370c', name: 'Kape Alpas', projectUrl: 'https://cofaztlpfknffqxvjqte.supabase.co', secretEnv: 'ORG_WEBHOOK_SECRET_KAPE' },
  sinag: { id: '56e2dbe7-fc31-42a7-9861-8421924e29db', name: 'Sinag Apparel', projectUrl: 'https://wjkzsvanblyeepaujugd.supabase.co', secretEnv: 'ORG_WEBHOOK_SECRET_SINAG' },
  pinoytech: { id: '7e000000-0000-4000-8000-000000000003', name: 'PinoyTech Solutions', projectUrl: 'https://rbigpkxiuehkqfemkjmi.supabase.co', secretEnv: 'ORG_WEBHOOK_SECRET_PINOYTECH' },
}

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS_HEADERS, 'Content-Type': 'application/json' },
  })
}

async function hmacHex(secret: string, message: string): Promise<string> {
  const enc = new TextEncoder()
  const key = await crypto.subtle.importKey('raw', enc.encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign'])
  const sig = await crypto.subtle.sign('HMAC', key, enc.encode(message))
  return Array.from(new Uint8Array(sig)).map((b) => b.toString(16).padStart(2, '0')).join('')
}

async function postSignedToOrg(url: string, org: OrgSlug, secret: string, payloadObj: Record<string, unknown>) {
  const rawBody = JSON.stringify(payloadObj)
  const timestamp = String(Math.floor(Date.now() / 1000))
  const signature = await hmacHex(secret, `${timestamp}.${rawBody}`)
  const controller = new AbortController()
  const timer = setTimeout(() => controller.abort(), 15000)
  try {
    const res = await fetch(url, {
      method: 'POST',
      signal: controller.signal,
      headers: {
        'Content-Type': 'application/json',
        'x-agila-org': org,
        'x-agila-timestamp': timestamp,
        'x-agila-signature': signature,
      },
      body: rawBody,
    })
    const text = await res.text()
    let data: Record<string, unknown> = {}
    try { data = JSON.parse(text) } catch { data = { message: text } }
    return { ok: res.ok, status: res.status, data, text }
  } finally {
    clearTimeout(timer)
  }
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS_HEADERS })
  if (req.method !== 'POST') return json({ error: 'Method not allowed' }, 405)

  const supabaseUrl = Deno.env.get('SUPABASE_URL')
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY')
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
  const authHeader = req.headers.get('Authorization') || ''
  if (!supabaseUrl || !anonKey || !serviceRoleKey) return json({ error: 'Supabase env missing' }, 500)
  if (!authHeader) return json({ error: 'Unauthorized' }, 401)

  const userClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  })
  const { data: userRes, error: userErr } = await userClient.auth.getUser()
  if (userErr || !userRes?.user) return json({ error: 'Unauthorized session' }, 401)

  const { data: isSuper, error: superErr } = await userClient.rpc('is_super_admin')
  if (superErr || isSuper !== true) return json({ error: 'Forbidden: Super Admin required' }, 403)

  const callerEmail = userRes.user.email || 'superadmin@agila'
  const admin = createClient(supabaseUrl, serviceRoleKey, { auth: { persistSession: false, autoRefreshToken: false } })

  let body: { action?: string; org?: string; email?: string; name?: string; staff_id?: string }
  try {
    body = await req.json()
  } catch {
    return json({ error: 'Invalid JSON request' }, 400)
  }

  const org = String(body.org || '').toLowerCase() as OrgSlug
  const target = ORG_TARGETS[org]
  if (!target) return json({ error: 'Invalid org slug' }, 400)

  const secret = Deno.env.get(target.secretEnv)
  if (!secret) {
    return json({ error: `Missing Edge Function secret ${target.secretEnv} in agila-corp` }, 500)
  }

  const nowIso = new Date().toISOString()

  if (body.action === 'sync_now') {
    try {
      const resp = await postSignedToOrg(`${target.projectUrl}/functions/v1/push-admin-sync`, org, secret, {
        action: 'sync_now',
        requested_by: callerEmail,
      })
      if (!resp.ok) {
        const errMsg = String(resp.data.error || resp.text || `HTTP ${resp.status}`)
        await admin.from('org_admin_sync').update({ sync_health: 'Failed', updated_at: nowIso }).eq('organization_id', target.id)
        await admin.from('org_sync_status').upsert(
          { organization_id: target.id, org_slug: org, source_name: target.name, status: 'Failed', last_error: errMsg, updated_at: nowIso },
          { onConflict: 'organization_id' },
        )
        await admin.from('org_sync_history').insert({
          organization_id: target.id, org_slug: org, source_name: target.name, source_function: 'admin-org-dispatch',
          event_type: 'manual_sync', status: 'failed', error_message: errMsg,
        })
        await admin.from('audit_logs').insert({
          organization_id: target.id, org_slug: org, actor_email: callerEmail, actor_role: 'Super Admin',
          action: 'Manual sync failed', detail: `${target.name}: ${errMsg}`,
        })
        return json({ ok: false, error: errMsg })
      }
      await admin.from('audit_logs').insert({
        organization_id: target.id, org_slug: org, actor_email: callerEmail, actor_role: 'Super Admin',
        action: 'Triggered manual sync', detail: `${target.name} synced successfully`,
      })
      return json({ ok: true, org, data: resp.data })
    } catch (err) {
      const errMsg = err instanceof Error ? err.message : String(err)
      await admin.from('org_admin_sync').update({ sync_health: 'Failed', updated_at: nowIso }).eq('organization_id', target.id)
      await admin.from('org_sync_status').upsert(
        { organization_id: target.id, org_slug: org, source_name: target.name, status: 'Failed', last_error: errMsg, updated_at: nowIso },
        { onConflict: 'organization_id' },
      )
      await admin.from('org_sync_history').insert({
        organization_id: target.id, org_slug: org, source_name: target.name, source_function: 'admin-org-dispatch',
        event_type: 'manual_sync', status: 'failed', error_message: errMsg,
      })
      await admin.from('audit_logs').insert({
        organization_id: target.id, org_slug: org, actor_email: callerEmail, actor_role: 'Super Admin',
        action: 'Manual sync failed', detail: `${target.name}: ${errMsg}`,
      })
      return json({ ok: false, error: errMsg })
    }
  }

  if (body.action === 'assign_owner' || body.action === 'retry_owner') {
    let targetEmail = String(body.email || '').trim().toLowerCase()
    let targetName = String(body.name || '').trim()

    if (body.action === 'retry_owner' && !targetEmail) {
      const { data: existing } = await admin
        .from('org_admin_sync')
        .select('owner_change_target_email, owner_change_target_name')
        .eq('organization_id', target.id)
        .maybeSingle()
      targetEmail = String(existing?.owner_change_target_email || '').trim().toLowerCase()
      targetName = targetName || String(existing?.owner_change_target_name || '').trim()
    }

    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(targetEmail)) {
      return json({ error: 'Valid new owner email is required' }, 400)
    }

    // 1. Persist pending change in org_admin_sync before calling org DB
    await admin.from('org_admin_sync').upsert(
      {
        organization_id: target.id,
        org_slug: org,
        organization_name: target.name,
        owner_change_status: 'pending',
        owner_change_target_email: targetEmail,
        owner_change_target_name: targetName || null,
        owner_change_error: null,
        owner_change_requested_at: nowIso,
        owner_change_updated_at: nowIso,
        updated_at: nowIso,
      },
      { onConflict: 'organization_id' },
    )

    await admin.from('audit_logs').insert({
      organization_id: target.id,
      org_slug: org,
      actor_email: callerEmail,
      actor_role: 'Super Admin',
      action: body.action === 'retry_owner' ? 'Retried owner change (pending)' : 'Assigned owner (pending)',
      detail: `${target.name}: appointing ${targetEmail} as owner (previous owner -> admin)`,
    })

    // 2. Call signed apply-owner-change Edge Function in that org's Supabase DB
    try {
      const resp = await postSignedToOrg(`${target.projectUrl}/functions/v1/apply-owner-change`, org, secret, {
        org,
        new_owner_email: targetEmail,
        new_owner_name: targetName || null,
        demote_previous_to: 'admin',
        requested_by: callerEmail,
      })

      if (!resp.ok || resp.data?.error) {
        const errMsg = String(resp.data?.error || resp.text || `HTTP ${resp.status}`)
        await admin.from('org_admin_sync').update({
          owner_change_status: 'failed',
          owner_change_error: errMsg,
          owner_change_updated_at: new Date().toISOString(),
        }).eq('organization_id', target.id)

        await admin.from('audit_logs').insert({
          organization_id: target.id, org_slug: org, actor_email: callerEmail, actor_role: 'Super Admin',
          action: 'Owner change failed', detail: `${target.name} (${targetEmail}): ${errMsg}`,
        })
        return json({ ok: false, owner_change_status: 'failed', error: errMsg })
      }

      const appliedAt = new Date().toISOString()
      await admin.from('org_admin_sync').update({
        owner_change_status: 'applied',
        owner_change_error: null,
        owner_change_updated_at: appliedAt,
      }).eq('organization_id', target.id)

      await admin.from('audit_logs').insert({
        organization_id: target.id, org_slug: org, actor_email: callerEmail, actor_role: 'Super Admin',
        action: 'Owner change applied', detail: `${target.name}: ${targetEmail} appointed as owner`,
      })

      return json({ ok: true, owner_change_status: 'applied', result: resp.data })
    } catch (err) {
      const errMsg = err instanceof Error ? err.message : String(err)
      await admin.from('org_admin_sync').update({
        owner_change_status: 'failed',
        owner_change_error: `Org unreachable: ${errMsg}`,
        owner_change_updated_at: new Date().toISOString(),
      }).eq('organization_id', target.id)

      await admin.from('org_sync_status').upsert(
        { organization_id: target.id, org_slug: org, source_name: target.name, status: 'Failed', last_error: `Owner webhook unreachable: ${errMsg}`, updated_at: new Date().toISOString() },
        { onConflict: 'organization_id' },
      )

      await admin.from('audit_logs').insert({
        organization_id: target.id, org_slug: org, actor_email: callerEmail, actor_role: 'Super Admin',
        action: 'Owner change failed', detail: `${target.name} (${targetEmail}): Org unreachable — ${errMsg}`,
      })
      return json({ ok: false, owner_change_status: 'failed', error: errMsg })
    }
  }

  if (body.action === 'remove_staff') {
    const staffId = String(body.staff_id || '').trim()
    const staffLabel = String(body.name || body.email || staffId).trim()
    if (!staffId) return json({ error: 'staff_id is required' }, 400)

    try {
      const resp = await postSignedToOrg(`${target.projectUrl}/functions/v1/apply-owner-change`, org, secret, {
        action: 'remove_staff',
        org,
        staff_id: staffId,
        requested_by: callerEmail,
      })

      if (!resp.ok || resp.data?.error) {
        const errMsg = String(resp.data?.error || resp.text || `HTTP ${resp.status}`)
        await admin.from('audit_logs').insert({
          organization_id: target.id, org_slug: org, actor_email: callerEmail, actor_role: 'Super Admin',
          action: 'Remove staff failed', detail: `${target.name} (${staffLabel}): ${errMsg}`,
        })
        return json({ ok: false, error: errMsg })
      }

      await admin.from('audit_logs').insert({
        organization_id: target.id, org_slug: org, actor_email: callerEmail, actor_role: 'Super Admin',
        action: 'Removed staff member', detail: `${target.name}: revoked access for ${staffLabel}`,
      })
      return json({ ok: true, org, removed_staff_id: staffId })
    } catch (err) {
      const errMsg = err instanceof Error ? err.message : String(err)
      await admin.from('audit_logs').insert({
        organization_id: target.id, org_slug: org, actor_email: callerEmail, actor_role: 'Super Admin',
        action: 'Remove staff failed', detail: `${target.name} (${staffLabel}): ${errMsg}`,
      })
      return json({ ok: false, error: errMsg })
    }
  }

  return json({ error: 'Unsupported action' }, 400)
})
