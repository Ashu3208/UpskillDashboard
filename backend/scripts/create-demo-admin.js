import 'dotenv/config'

const { SUPABASE_URL, SUPABASE_SECRET_KEY, UPSKILL_ADMIN_PASSWORD } = process.env
if (!SUPABASE_URL || !SUPABASE_SECRET_KEY || !UPSKILL_ADMIN_PASSWORD) {
  throw new Error('Set SUPABASE_URL, SUPABASE_SECRET_KEY and UPSKILL_ADMIN_PASSWORD in the backend environment.')
}

if (SUPABASE_SECRET_KEY.startsWith('sb_publishable_')) {
  throw new Error('Admin creation requires a server secret key. Update SUPABASE_SECRET_KEY in backend/.env.')
}

const headers = { apikey: SUPABASE_SECRET_KEY, 'Content-Type': 'application/json' }
// Legacy service_role keys double as JWTs. Modern secret keys use the apikey header.
if (!SUPABASE_SECRET_KEY.startsWith('sb_secret_')) headers.Authorization = 'Bearer ' + SUPABASE_SECRET_KEY

const response = await fetch(new URL('/auth/v1/admin/users', SUPABASE_URL), {
  method: 'POST',
  headers,
  body: JSON.stringify({
    email: 'admin@upskill.com',
    password: UPSKILL_ADMIN_PASSWORD,
    email_confirm: true,
    app_metadata: { upskill_admin: true },
  }),
})

if (!response.ok) {
  const error = await response.json().catch(() => ({}))
  throw new Error(error.msg || error.message || 'Supabase could not create the administrator.')
}
console.log('Created admin@upskill.com. Sign in through the regular Upskill form.')
