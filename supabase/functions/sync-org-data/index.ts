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

// Exact columns present in agila-corp so extra columns in older org DBs are safely ignored.
const PUBLIC_TABLE_COLUMNS: Record<string, string[]> = {
  products: [
    'id',
    'organization_id',
    'supplier_id',
    'name',
    'slug',
    'origin',
    'roast_level',
    'stock_quantity',
    'low_stock_threshold',
    'best_before_note',
    'storage_instructions',
    'image_position',
    'rating',
    'review_count',
    'is_active',
    'created_at',
  ],
  product_variants: [
    'id',
    'organization_id',
    'product_id',
    'size_grams',
    'price',
    'is_active',
    'created_at',
    'size_label',
  ],
  customers: [
    'id',
    'organization_id',
    'auth_user_id',
    'full_name',
    'email',
    'phone',
    'delivery_address',
    'created_at',
  ],
  orders: [
    'id',
    'organization_id',
    'customer_id',
    'subscription_id',
    'order_number',
    'status',
    'channel',
    'subtotal',
    'discount_amount',
    'shipping_fee',
    'shipping_address',
    'placed_at',
    'updated_at',
  ],
  order_items: [
    'id',
    'organization_id',
    'order_id',
    'product_variant_id',
    'product_name',
    'variant_label',
    'quantity',
    'unit_price',
  ],
  payments: [
    'id',
    'organization_id',
    'order_id',
    'payment_method',
    'status',
    'amount',
    'created_at',
  ],
  deliveries: [
    'id',
    'organization_id',
    'order_id',
    'status',
    'courier',
    'tracking_number',
    'created_at',
  ],
  suppliers: [
    'id',
    'organization_id',
    'name',
    'contact_name',
    'email',
    'phone',
    'address',
    'notes',
    'is_active',
    'created_at',
  ],
  stock_adjustments: [
    'id',
    'organization_id',
    'product_id',
    'product_name',
    'change_quantity',
    'stock_before',
    'stock_after',
    'reason',
    'adjusted_by',
    'adjusted_by_name',
    'created_at',
  ],
}

const PINOYTECH_TABLE_COLUMNS: Record<string, string[]> = {
  profiles: ['id', 'role', 'name', 'email', 'mobile', 'property', 'address', 'created_at', 'updated_at'],
  products: [
    'id',
    'sku',
    'name',
    'category',
    'price',
    'stock',
    'description',
    'specs',
    'eligible',
    'bundle',
    'components',
    'warranty',
    'accent',
    'image',
    'low_stock',
    'created_at',
    'updated_at',
  ],
  orders: [
    'id',
    'user_id',
    'request_id',
    'email',
    'delivery_method',
    'delivery_fee',
    'payment_method',
    'paid',
    'status',
    'contact_name',
    'contact_email',
    'contact_mobile',
    'customer_type',
    'street',
    'barangay',
    'city',
    'province',
    'zip',
    'install_date',
    'install_slot',
    'install_property',
    'install_notes',
    'created_at',
  ],
  order_items: [
    'id',
    'order_id',
    'product_id',
    'product_name',
    'unit_price',
    'qty',
    'selected_option',
    'installation',
  ],
}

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

function pickColumns(source: Record<string, unknown>, allowed: string[]) {
  const out: Record<string, unknown> = {}
  for (const col of allowed) {
    if (col in source && source[col] !== undefined) {
      out[col] = source[col]
    }
  }
  return out
}

const wait = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms))

// Retry transient FK errors briefly in case a child webhook (order_items/payments) arrives before its parent row.
async function upsertWithRetry(
  exec: () => PromiseLike<{ error: { message: string; code?: string } | null }>
) {
  const delays = [350, 750, 1500]
  let res = await exec()
  for (const ms of delays) {
    if (!res.error) return res
    const msg = String(res.error.message || '')
    const isFk = res.error.code === '23503' || /violates foreign key constraint/i.test(msg)
    if (!isFk) return res
    await wait(ms)
    res = await exec()
  }
  return res
}

const ORG_META: Record<'kape' | 'sinag' | 'pinoytech', { id: string; name: string }> = {
  kape: { id: 'e9239d64-68c8-4487-80a8-67322eb9370c', name: 'Kape Alpas' },
  sinag: { id: '56e2dbe7-fc31-42a7-9861-8421924e29db', name: 'Sinag Apparel' },
  pinoytech: { id: '7e000000-0000-4000-8000-000000000003', name: 'PinoyTech Solutions' },
}

async function countOrgRecords(admin: ReturnType<typeof createClient>, org: 'kape' | 'sinag' | 'pinoytech', orgId: string): Promise<number> {
  const qCount = async (fn: PromiseLike<{ count: number | null }>) => Number((await fn).count ?? 0)
  if (org === 'pinoytech') {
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

async function recordSyncStatus(
  admin: ReturnType<typeof createClient>,
  org: 'kape' | 'sinag' | 'pinoytech',
  table: string,
  eventType: string,
  errMsg: string | null = null,
) {
  try {
    const meta = ORG_META[org]
    const nowIso = new Date().toISOString()
    if (errMsg) {
      await admin.from('org_sync_status').upsert(
        { organization_id: meta.id, org_slug: org, source_name: meta.name, status: 'Failed', last_error: errMsg, updated_at: nowIso },
        { onConflict: 'organization_id' },
      )
      await admin.from('org_sync_history').insert({
        organization_id: meta.id, org_slug: org, source_name: meta.name, source_function: 'sync-org-data',
        event_type: `${table}:${eventType}`, status: 'failed', error_message: errMsg,
      })
      return
    }
    const recordCount = await countOrgRecords(admin, org, meta.id)
    await admin.from('org_sync_status').upsert(
      { organization_id: meta.id, org_slug: org, source_name: meta.name, status: 'Healthy', last_sync_at: nowIso, record_count: recordCount, last_error: null, updated_at: nowIso },
      { onConflict: 'organization_id' },
    )
    await admin.from('org_sync_history').insert({
      organization_id: meta.id, org_slug: org, source_name: meta.name, source_function: 'sync-org-data',
      event_type: `${table}:${eventType}`, status: 'success', record_count: recordCount,
    })
  } catch (trackErr) {
    console.warn('[sync-org-data] status tracking skipped:', trackErr)
  }
}

async function processWebhook(
  admin: ReturnType<typeof createClient>,
  org: 'kape' | 'sinag' | 'pinoytech',
  payload: WebhookPayload,
) {
  const table = String(payload.table ?? '')
  const eventType = String(payload.type ?? 'UPSERT')

  if (org === 'pinoytech') {
    if (table === 'suppliers') {
      const pinoyOrgId = ORG_META.pinoytech.id
      if (eventType === 'DELETE') {
        const id = payload.old_record?.id
        if (id == null) return { status: 400, body: { error: 'Missing old_record.id' }, errMsg: 'Missing old_record.id' }
        const { error } = await admin.from('suppliers').delete().eq('id', id).eq('organization_id', pinoyOrgId)
        if (error) return { status: 500, body: { error: error.message }, errMsg: error.message }
        return { status: 200, body: { ok: true, org, table, eventType }, errMsg: null }
      }
      if (!payload.record) return { status: 400, body: { error: 'Missing record' }, errMsg: 'Missing record' }
      const supRow = {
        id: payload.record.id,
        organization_id: pinoyOrgId,
        name: payload.record.name,
        contact_name: payload.record.contact_person ?? payload.record.contact_name ?? null,
        email: payload.record.email ?? null,
        phone: payload.record.phone ?? null,
        address: payload.record.address ?? null,
        notes: payload.record.notes ?? payload.record.category ?? null,
        is_active: payload.record.is_active ?? true,
      }
      const { error } = await admin.from('suppliers').upsert(supRow, { onConflict: 'id' })
      if (error) return { status: 500, body: { error: error.message }, errMsg: error.message }
      return { status: 200, body: { ok: true, org, table, eventType }, errMsg: null }
    }

    const allowed = PINOYTECH_TABLE_COLUMNS[table]
    if (!allowed) return { status: 200, body: { ignored: true, reason: `Table ${table} not synced for pinoytech` }, errMsg: null, ignored: true }

    const db = admin.schema('pinoytech')
    if (eventType === 'DELETE') {
      const id = payload.old_record?.id
      if (id == null) return { status: 400, body: { error: 'Missing old_record.id' }, errMsg: 'Missing old_record.id' }
      const { error } = await db.from(table).delete().eq('id', id)
      if (error) return { status: 500, body: { error: error.message }, errMsg: error.message }
      return { status: 200, body: { ok: true, org, table, eventType }, errMsg: null }
    }

    if (!payload.record) return { status: 400, body: { error: 'Missing record' }, errMsg: 'Missing record' }
    const row = pickColumns(payload.record, allowed)
    const { error } = await upsertWithRetry(() => db.from(table).upsert(row, { onConflict: 'id' }))
    if (error) return { status: 500, body: { error: error.message }, errMsg: error.message }
    return { status: 200, body: { ok: true, org, table, eventType }, errMsg: null }
  }

  const allowed = PUBLIC_TABLE_COLUMNS[table]
  if (!allowed) return { status: 200, body: { ignored: true, reason: `Table ${table} not synced for ${org}` }, errMsg: null, ignored: true }

  const orgId = ORG_UUIDS[org]
  if (eventType === 'DELETE') {
    const id = payload.old_record?.id
    if (id == null) return { status: 400, body: { error: 'Missing old_record.id' }, errMsg: 'Missing old_record.id' }
    const { error } = await admin.from(table).delete().eq('id', id).eq('organization_id', orgId)
    if (error) return { status: 500, body: { error: error.message }, errMsg: error.message }
    return { status: 200, body: { ok: true, org, table, eventType }, errMsg: null }
  }

  if (!payload.record) return { status: 400, body: { error: 'Missing record' }, errMsg: 'Missing record' }
  const record = pickColumns(payload.record, allowed)
  record.organization_id = orgId

  if (table === 'products') {
    if (record.supplier_id) {
      const { data: sup } = await admin.from('suppliers').select('id').eq('id', record.supplier_id).maybeSingle()
      if (!sup) record.supplier_id = null
    }
    const { data: existing } = await admin.from('products').select('id').eq('organization_id', orgId).eq('slug', record.slug).maybeSingle()
    if (existing) {
      delete record.id
      const { error } = await admin.from('products').update(record).eq('id', existing.id)
      if (error) return { status: 500, body: { error: error.message }, errMsg: error.message }
      return { status: 200, body: { ok: true, org, table, eventType }, errMsg: null }
    }
  }
  if (table === 'suppliers') {
    const { data: existing } = await admin.from('suppliers').select('id').eq('organization_id', orgId).eq('name', record.name).maybeSingle()
    if (existing) {
      delete record.id
      const { error } = await admin.from('suppliers').update(record).eq('id', existing.id)
      if (error) return { status: 500, body: { error: error.message }, errMsg: error.message }
      return { status: 200, body: { ok: true, org, table, eventType }, errMsg: null }
    }
  }
  if (table === 'orders') {
    record.subscription_id = null
    record.discount_amount ??= 0
  }
  if (table === 'order_items') {
    record.variant_label ??= 'Standard'
  }
  if (table === 'customers') {
    record.auth_user_id = null
  }
  if (table === 'stock_adjustments') {
    record.adjusted_by = null
  }

  const { error } = await upsertWithRetry(() => admin.from(table).upsert(record, { onConflict: 'id' }))
  if (error) return { status: 500, body: { error: error.message }, errMsg: error.message }
  return { status: 200, body: { ok: true, org, table, eventType }, errMsg: null }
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
  const eventType = String(payload.type ?? 'UPSERT')

  const supabaseUrl = Deno.env.get('SUPABASE_URL')
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
  if (!supabaseUrl || !serviceRoleKey) {
    return json({ error: 'Supabase environment not configured' }, 500)
  }

  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  })

  const result = await processWebhook(admin, org, payload)
  if (result.errMsg) console.error('[sync-org-data]', org, table, result.errMsg)
  if (!result.ignored) {
    await recordSyncStatus(admin, org, table, eventType, result.errMsg)
  }
  return json(result.body, result.status)
})
