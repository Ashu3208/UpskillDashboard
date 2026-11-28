import { createClient } from '@supabase/supabase-js'

const url = import.meta.env.VITE_SUPABASE_URL?.trim()
const key = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY?.trim()

export const supabase = url && key && URL.canParse(url) && /^https?:\/\//i.test(url)
  ? createClient(url, key)
  : null

// The recipient may open the link in a different browser. An isolated Auth client
// requests the implicit email flow without touching the administrator's session.
let mailClient
export async function sendLoginEmail(name, email) {
  const { error } = await supabase.from('login_contacts').upsert({ name: name || email, email }, { onConflict: 'email' })
  if (error) throw error

  mailClient ??= createClient(url, key, {
    auth: { storageKey: 'upskill-email-sender', persistSession: false, autoRefreshToken: false, detectSessionInUrl: false, flowType: 'implicit' },
  })
  const result = await mailClient.auth.signInWithOtp({
    email,
    options: { shouldCreateUser: true, emailRedirectTo: window.location.origin + '/', data: name ? { name } : undefined },
  })
  if (result.error?.status === 429) throw new Error('Supabase’s email limit was reached. Please wait before sending again.')
  if (result.error) throw result.error
}
