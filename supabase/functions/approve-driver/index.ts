import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const headers = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Content-Type': 'application/json',
  'Cache-Control': 'no-store'
}
const respond = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers })

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers })
  if (req.method !== 'POST') return respond(405, { success: false, error: 'Method not allowed' })
  const token = req.headers.get('authorization')?.match(/^Bearer (.+)$/i)?.[1]
  if (!token) return respond(401, { success: false, error: 'Authentication required' })
  const supabaseUrl = Deno.env.get('SUPABASE_URL')
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
  if (!supabaseUrl || !serviceKey) return respond(500, { success: false, error: 'Server configuration unavailable' })
  const admin = createClient(supabaseUrl, serviceKey, { auth: { autoRefreshToken: false, persistSession: false } })
  try {
    const { data: auth, error: authError } = await admin.auth.getUser(token)
    if (authError || !auth.user) return respond(401, { success: false, error: 'Invalid session' })
    if (auth.user.app_metadata?.role !== 'officer') return respond(403, { success: false, error: 'Officer access required' })
    let applicationId: string
    try {
      const body = await req.json()
      applicationId = body.applicationId
      if (typeof applicationId !== 'string' || !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(applicationId)) throw new Error()
    } catch { return respond(400, { success: false, error: 'Invalid application ID' }) }
    const { data: app, error: fetchError } = await admin.from('driver_applications').select('email,full_name,application_status').eq('id', applicationId).single()
    if (fetchError || !app) return respond(404, { success: false, error: 'Application unavailable' })
    if (app.application_status !== 'pending') return respond(409, { success: false, error: 'Application already processed' })
    const tempPassword = 'Aa1!' + Array.from(crypto.getRandomValues(new Uint8Array(18)), b => b.toString(16).padStart(2, '0')).join('')
    const driverCode = `MCD-${new Date().getFullYear()}-${applicationId.replaceAll('-', '').toUpperCase()}`
    const { data: created, error: createError } = await admin.auth.admin.createUser({
      email: app.email, password: tempPassword, email_confirm: true,
      app_metadata: { role: 'driver' }, user_metadata: { role: 'driver', full_name: app.full_name }
    })
    if (createError || !created.user) return respond(409, { success: false, error: 'Unable to create a new driver account; check whether the email already exists.' })
    const { data: result, error: rpcError } = await admin.rpc('approve_driver_application', {
      p_application_id: applicationId, p_auth_user_id: created.user.id,
      p_generated_code: driverCode, p_approved_by: auth.user.email ?? auth.user.id
    })
    if (rpcError || !result?.success) {
      // A failed/ambiguous response must not undo a committed approval.
      const { data: state, error: checkError } = await admin.from('driver_applications').select('application_status,driver_id').eq('id', applicationId).single()
      if (!checkError && state?.application_status !== 'approved') {
        // Do not delete any existing driver account. A new account may have been
        // linked by an auth trigger, so flag it for officer reconciliation instead.
        console.error('Approval requires reconciliation', applicationId)
      }
      return respond(409, { success: false, error: 'Approval could not be confirmed. Contact the administrator to reconcile the new account before retrying.' })
    }
    return respond(200, { success: true, driverCode, email: app.email, tempPassword, driverId: result.driver_id, fullName: app.full_name })
  } catch {
    return respond(500, { success: false, error: 'Approval failed. Check application status before retrying.' })
  }
})
