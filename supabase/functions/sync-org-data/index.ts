// Agila Super Admin Edge Function: sync-org-data
// Deploy in agila-corp -> Edge Functions -> Deploy a new function -> Via Editor.
// Add Edge Function Secret: AGILA_SYNC_SECRET = <your-long-random-secret>
// Webhook URL format:
//   https://aqngfahibsbeojustoqx.supabase.co/functions/v1/sync-org-data?org=kape
//   https://aqngfahibsbeojustoqx.supabase.co/functions/v1/sync-org-data?org=sinag
//   https://aqngfahibsbeojustoqx.supabase.co/functions/v1/sync-org-data?org=pinoytech

import { createClient } from 'jsr:@supabase/supabase-js@2'

const ORG_UUIDS: Record<'kape' | 'sinag', string> = {
  kape: 'e9239d64-68c8-4487-80a8-67322eb9370c',
  sinag: '56e2dbe7-fc31-42a7-9861-8421924e29db',
}

const PUBLIC_TABLES = new Set([
  'products',
  'product_variants',
  'customers',
  'orders',
  'order_items',
  'payments',
  'deliveries',
  'suppliers',
  'stock_adjustments',
])

const PINOYTECH_TABLES = new Set(['profiles', 'products', 'orders', 'order_items'])

type WebhookPayload = {
  type?: 'INSERT' | 'UPDATE' | 'DELETE'
  table?: string
  schema?: string
  record?: Record<string, unknown> | null
  old_record?: Record<string, unknown> | null
}

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  })
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') {
    return json({ error: 'Method not allowed' }, 405)
  }

  const expectedSecret = Deno.env.get('AGILA_SYNC_SECRET')
  const providedSecret = req.headers.get('x-agila-sync-secret')
  if (!expectedSecret || providedSecret !== expectedSecret) {
    return json({ error: 'Unauthorized' }, 401)
  }

  const org = new URL(req.url).searchParams.get('org')
  if (org !== 'kape' && org !== 'sinag' && org !== 'pinoytech') {
    return json({ error: 'Invalid ?org= parameter (expected kape, sinag, or pinoytech)' }, 400)
  }

  const payload = (await req.json()) as WebhookPayload
  const table = String(payload.table ?? '')
  const eventType = payload.type

  const supabaseUrl = Deno.env.get('SUPABASE_URL')
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
  if (!supabaseUrl || !serviceRoleKey) {
    return json({ error: 'Supabase environment not configured' }, 500)
  }

  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  })

  if (org === 'pinoytech') {
    if (!PINOYTECH_TABLES.has(table)) {
      return json({ ignored: true, reason: `Table ${table} not synced for pinoytech` })
    }

    const db = admin.schema('pinoytech')
    if (eventType === 'DELETE') {
      const id = payload.old_record?.id
      if (id == null) return json({ error: 'Missing old_record.id' }, 400)
      const { error } = await db.from(table).delete().eq('id', id)
      if (error) return json({ error: error.message }, 500)
      return json({ ok: true, org, table, eventType })
    }

    if (!payload.record) return json({ error: 'Missing record' }, 400)
    const { error } = await db.from(table).upsert(payload.record, { onConflict: 'id' })
    if (error) return json({ error: error.message }, 500)
    return json({ ok: true, org, table, eventType })
  }

  if (!PUBLIC_TABLES.has(table)) {
    return json({ ignored: true, reason: `Table ${table} not synced for ${org}` })
  }

  const orgId = ORG_UUIDS[org]
  if (eventType === 'DELETE') {
    const id = payload.old_record?.id
    if (id == null) return json({ error: 'Missing old_record.id' }, 400)
    const { error } = await admin.from(table).delete().eq('id', id).eq('organization_id', orgId)
    if (error) return json({ error: error.message }, 500)
    return json({ ok: true, org, table, eventType })
  }

  if (!payload.record) return json({ error: 'Missing record' }, 400)
  const record: Record<string, unknown> = { ...payload.record, organization_id: orgId }

  // Generated columns in agila-corp cannot be written explicitly
  if (table === 'orders') {
    delete record.total_amount
    record.subscription_id = null
  }
  if (table === 'order_items') {
    delete record.line_total
  }
  // Cross-DB auth.users UUIDs do not exist in agila-corp
  if (table === 'customers') {
    record.auth_user_id = null
  }
  if (table === 'stock_adjustments') {
    record.adjusted_by = null
  }

  const { error } = await admin.from(table).upsert(record, { onConflict: 'id' })
  if (error) return json({ error: error.message }, 500)
  return json({ ok: true, org, table, eventType })
})
