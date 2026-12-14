// Deploy in EACH Org DB (Kape Alpas, Sinag Apparel, PinoyTech Solutions) as Edge Function: apply-owner-change
// Receives signed requests from agila-corp's admin-org-dispatch, invites or promotes the new owner,
// demotes the previous owner to 'admin', and immediately pushes the updated team snapshot back to agila-corp.
// Required Secrets in that Org DB:
//   ORG_SLUG             = 'kape' | 'sinag' | 'pinoytech'
//   AGILA_WEBHOOK_URL    = 'https://aqngfahibsbeojustoqx.supabase.co/functions/v1/org-sync-webhook'
//   AGILA_WEBHOOK_SECRET = <same per-org secret set in agila-corp ORG_WEBHOOK_SECRET_<ORG>>
//   (Built-in: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY)

import { createClient } from 'jsr:@supabase/supabase-js@2'

const ORG_IDS: Record<string, string> = {
  kape: 'e9239d64-68c8-4487-80a8-67322eb9370c',
  sinag: '56e2dbe7-fc31-42a7-9861-8421924e29db',
  pinoytech: '7e000000-0000-4000-8000-000000000003',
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

async function findAuthUserByEmail(admin: ReturnType<typeof createClient>, email: string) {
  let page = 1
  while (page <= 20) {
    const { data, error } = await admin.auth.admin.listUsers({ page, perPage: 200 })
    if (error) throw new Error(`listUsers failed: ${error.message}`)
    const users = data?.users || []
    const match = users.find((u) => String(u.email || '').toLowerCase() === email)
    if (match) return match
    if (users.length < 200) break
    page += 1
  }
  return null
}

async function pushBackToAgila(
  admin: ReturnType<typeof createClient>,
  orgSlug: string,
  webhookUrl: string,
  webhookSecret: string,
  requestedBy: string | null,
) {
  const { data: rows, error: rpcErr } = await admin.rpc('private_get_org_team_snapshot')
  if (rpcErr) throw new Error(`private_get_org_team_snapshot failed: ${rpcErr.message}`)
  const members = (rows || []) as Array<{
    organization_name: string
    user_id: string
    full_name: string
    email: string | null
    role: string
    status: string
    last_sign_in_at: string | null
  }>
  const ownerRow = members.find((m) => m.role === 'owner') || members[0] || null
  const staffRows = ownerRow ? members.filter((m) => m.user_id !== ownerRow.user_id) : []
  const payload = {
    org: orgSlug,
    organization_name: members[0]?.organization_name || orgSlug,
    trigger_source: 'apply_owner_change',
    actor_email: requestedBy,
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
  if (!res.ok) throw new Error(`Sync back to Agila failed (${res.status}): ${await res.text()}`)
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'Method not allowed' }, 405)

  const orgSlug = String(Deno.env.get('ORG_SLUG') || '').toLowerCase()
  const webhookUrl = Deno.env.get('AGILA_WEBHOOK_URL')
  const webhookSecret = Deno.env.get('AGILA_WEBHOOK_SECRET')
  const supabaseUrl = Deno.env.get('SUPABASE_URL')
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
  if (!orgSlug || !webhookUrl || !webhookSecret || !supabaseUrl || !serviceRoleKey) {
    return json({ error: 'Missing required Edge Function secrets' }, 500)
  }

  const rawBody = await req.text()
  const tsHeader = req.headers.get('x-agila-timestamp') || ''
  const sigHeader = (req.headers.get('x-agila-signature') || '').toLowerCase()
  const tsNum = Number(tsHeader)
  if (!Number.isFinite(tsNum) || Math.abs(Math.floor(Date.now() / 1000) - tsNum) > 300) {
    return json({ error: 'Unauthorized: expired timestamp' }, 401)
  }
  const expected = await hmacHex(webhookSecret, `${tsHeader}.${rawBody}`)
  if (!timingSafeEqual(expected, sigHeader)) {
    return json({ error: 'Unauthorized: invalid signature' }, 401)
  }

  let body: { action?: string; staff_id?: string; new_owner_email?: string; new_owner_name?: string | null; demote_previous_to?: string; requested_by?: string | null }
  try { body = JSON.parse(rawBody) } catch { return json({ error: 'Invalid JSON' }, 400) }

  const admin = createClient(supabaseUrl, serviceRoleKey, { auth: { persistSession: false, autoRefreshToken: false } })

  if (body.action === 'remove_staff') {
    const staffId = String(body.staff_id || '').trim()
    if (!staffId) return json({ error: 'Missing staff_id' }, 400)

    try {
      if (orgSlug === 'pinoytech') {
        const { data: prof } = await admin.from('profiles').select('id, role, email').eq('id', staffId).maybeSingle()
        if (!prof) return json({ error: 'Staff profile not found' }, 404)
        const { data: authRes } = await admin.auth.admin.getUserById(staffId)
        const isAgilaOwner = prof.role === 'owner' || authRes?.user?.app_metadata?.agila_role === 'owner'
        if (isAgilaOwner) return json({ error: 'Cannot remove the current appointed owner. Appoint a new owner first.' }, 400)

        const { error: revErr } = await admin
          .from('profiles')
          .update({ role: 'customer', updated_at: new Date().toISOString() })
          .eq('id', staffId)
          .in('role', ['admin', 'manager', 'staff'])
        if (revErr) throw new Error(revErr.message)
      } else {
        const orgId = ORG_IDS[orgSlug]
        const { data: mem } = await admin
          .from('organization_members')
          .select('id, role')
          .eq('organization_id', orgId)
          .eq('user_id', staffId)
          .maybeSingle()
        if (!mem) return json({ error: 'Staff membership not found' }, 404)
        if (mem.role === 'owner') return json({ error: 'Cannot remove the current appointed owner. Appoint a new owner first.' }, 400)

        const { error: delErr } = await admin
          .from('organization_members')
          .delete()
          .eq('organization_id', orgId)
          .eq('user_id', staffId)
          .neq('role', 'owner')
        if (delErr) throw new Error(delErr.message)
      }

      await pushBackToAgila(admin, orgSlug, webhookUrl, webhookSecret, body.requested_by || null)
      return json({ ok: true, org: orgSlug, removed_staff_id: staffId })
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err)
      console.error('[apply-owner-change remove_staff]', orgSlug, msg)
      return json({ error: msg }, 500)
    }
  }

  const email = String(body.new_owner_email || '').trim().toLowerCase()
  const displayName = String(body.new_owner_name || '').trim() || email.split('@')[0]
  const demoteTo = String(body.demote_previous_to || 'admin').toLowerCase()
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return json({ error: 'Invalid email' }, 400)

  try {
    // 1. Find existing Auth user or invite them
    let user = await findAuthUserByEmail(admin, email)
    let invited = false
    if (!user) {
      const { data: invData, error: invErr } = await admin.auth.admin.inviteUserByEmail(email, {
        data: { full_name: displayName, name: displayName },
      })
      if (invErr || !invData?.user) {
        // Fallback if SMTP invite rate-limits: create unconfirmed user cleanly
        const { data: crData, error: crErr } = await admin.auth.admin.createUser({
          email,
          email_confirm: false,
          user_metadata: { full_name: displayName, name: displayName },
        })
        if (crErr || !crData?.user) throw new Error(invErr?.message || crErr?.message || 'Could not create user')
        user = crData.user
      } else {
        user = invData.user
        invited = true
      }
    }

    const userId = user.id

    if (orgSlug === 'pinoytech') {
      // PinoyTech's deployed Vercel app checks `profiles.role === 'admin'`, so keep
      // the active owner's `profiles.role` as 'admin' and track Agila's 'owner' badge
      // inside service-only `auth.users.app_metadata.agila_role`.
      const { data: teamRows } = await admin
        .from('profiles')
        .select('id, role')
        .in('role', ['owner', 'admin', 'manager', 'staff'])
        .neq('id', userId)

      for (const row of teamRows || []) {
        const { data: prevAuth } = await admin.auth.admin.getUserById(row.id)
        if (prevAuth?.user?.app_metadata?.agila_role === 'owner') {
          await admin.auth.admin.updateUserById(row.id, {
            app_metadata: { ...(prevAuth.user.app_metadata || {}), agila_role: null },
          })
        }
      }

      const { error: demoteErr } = await admin
        .from('profiles')
        .update({ role: demoteTo, updated_at: new Date().toISOString() })
        .eq('role', 'owner')
        .neq('id', userId)
      if (demoteErr) throw new Error(demoteErr.message)

      const { error: metaErr } = await admin.auth.admin.updateUserById(userId, {
        app_metadata: { ...(user.app_metadata || {}), agila_role: 'owner' },
      })
      if (metaErr) throw new Error(metaErr.message)

      const { data: existingProf } = await admin.from('profiles').select('id, name').eq('id', userId).maybeSingle()
      if (existingProf) {
        const updatePayload: Record<string, unknown> = { role: 'admin', email, updated_at: new Date().toISOString() }
        if (body.new_owner_name && String(body.new_owner_name).trim()) updatePayload.name = displayName
        const { error: upErr } = await admin.from('profiles').update(updatePayload).eq('id', userId)
        if (upErr) throw new Error(upErr.message)
      } else {
        const { error: insErr } = await admin.from('profiles').insert({
          id: userId,
          role: 'admin',
          name: displayName,
          email,
        })
        if (insErr) throw new Error(insErr.message)
      }
    } else {
      const orgId = ORG_IDS[orgSlug]
      // Ensure profiles row exists (Kape Alpas profiles has full_name; Sinag has full_name + email)
      const { data: prof } = await admin.from('profiles').select('id').eq('id', userId).maybeSingle()
      if (!prof) {
        const profRow: Record<string, unknown> = { id: userId, full_name: displayName }
        if (orgSlug === 'sinag') profRow.email = email
        await admin.from('profiles').insert(profRow)
      } else if (body.new_owner_name && String(body.new_owner_name).trim()) {
        await admin.from('profiles').update({ full_name: displayName }).eq('id', userId)
      }

      // Demote previous owner(s) to 'admin'
      const { error: demoteErr } = await admin
        .from('organization_members')
        .update({ role: demoteTo })
        .eq('organization_id', orgId)
        .eq('role', 'owner')
        .neq('user_id', userId)
      if (demoteErr) throw new Error(demoteErr.message)

      // Set new owner
      const { error: memErr } = await admin
        .from('organization_members')
        .upsert({ organization_id: orgId, user_id: userId, role: 'owner' }, { onConflict: 'organization_id,user_id' })
      if (memErr) throw new Error(memErr.message)
    }

    // Push updated team snapshot back to Agila Corp immediately
    await pushBackToAgila(admin, orgSlug, webhookUrl, webhookSecret, body.requested_by || null)

    return json({ ok: true, org: orgSlug, user_id: userId, email, invited })
  } catch (err) {
    const msg = err instanceof Error ? err.message : String(err)
    console.error('[apply-owner-change]', orgSlug, msg)
    return json({ error: msg }, 500)
  }
})
