import { createClient } from '@supabase/supabase-js'

const url = import.meta.env.VITE_SUPABASE_URL?.trim()
const key = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY?.trim()

export const supabase = url && key && URL.canParse(url) && /^https?:\/\//i.test(url)
  ? createClient(url, key)
  : null

// Capture the callback before Supabase finishes consuming the URL fragment.
const setupKey = id => 'upskill:password-setup:' + url + ':' + id
export const needsPassword = id => localStorage.getItem(setupKey(id)) === 'pending'
export const finishPasswordSetup = id => localStorage.removeItem(setupKey(id))

async function consumeEmailLink() {
  const location = new URL(window.location.href)
  const fragment = new URLSearchParams(location.hash.slice(1))
  const setup = location.searchParams.get('setup') === 'password'
  const token = fragment.get('access_token')
  const type = fragment.get('type')
  const failed = ['error', 'error_code', 'error_description'].some(k => fragment.has(k) || location.searchParams.has(k))
  if (!token && !setup && !failed) return null
  try {
    if (!supabase || failed || !token) throw new Error()
    const init = await supabase.auth.initialize()
    if (init.error) throw init.error
    const { data: { session } } = await supabase.auth.getSession()
    // A failed callback can leave a previously signed-in account in storage.
    if (!session || session.access_token !== token) throw new Error()
    if (setup || ['magiclink', 'recovery', 'invite'].includes(type)
      || (type === 'signup' && session.user.user_metadata?.upskill_password_setup === true)) {
      localStorage.setItem(setupKey(session.user.id), 'pending')
    }
    return null
  } catch {
    return 'This email link has expired or could not be verified. Choose Forgot password? on the sign-in screen for a new reset link, or ask your administrator to resend your login email.'
  } finally {
    location.hash = ''
    for (const key of ['setup', 'error', 'error_code', 'error_description']) location.searchParams.delete(key)
    window.history.replaceState(window.history.state, '', location.pathname + location.search)
  }
}

export const emailLinkResult = consumeEmailLink()

// The recipient may open the link in a different browser. An isolated Auth client
// requests the implicit email flow without touching the administrator's session.
let mailClient
export async function sendLoginEmail(name, address) {
  const email = address.trim().toLowerCase()
  const { error } = await supabase.from('login_contacts').upsert({ name: name || email, email }, { onConflict: 'email', ignoreDuplicates: true })
  if (error) throw error

  mailClient ??= createClient(url, key, {
    auth: { storageKey: 'upskill-email-sender', persistSession: false, autoRefreshToken: false, detectSessionInUrl: false, flowType: 'implicit' },
  })
  const result = await mailClient.auth.signInWithOtp({
    email,
    options: {
      shouldCreateUser: true,
      emailRedirectTo: window.location.origin + '/?setup=password',
      data: { upskill_password_setup: true, ...(name && { name }) },
    },
  })
  if (result.error?.status === 429) throw new Error('Supabase’s email limit was reached. Please wait before sending again.')
  if (result.error) throw result.error
  const history = await supabase.from('login_contacts').update({ login_requested: true }).eq('email', email)
  if (history.error) throw new Error('Login email requested, but the send history could not be saved. Refresh before sending again.')
}
