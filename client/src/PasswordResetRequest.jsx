import { useState } from 'react'
import { supabase } from './supabase'

export default function PasswordResetRequest({ email, setEmail, back }) {
  const [busy, setBusy] = useState(false)
  const [sent, setSent] = useState(false)
  const [error, setError] = useState('')

  async function requestLink(event) {
    event.preventDefault()
    if (busy) return
    setError('')
    setBusy(true)
    try {
      if (!supabase) throw new Error('Password recovery needs a Supabase connection.')
      const { error } = await supabase.auth.resetPasswordForEmail(email.trim(), {
        redirectTo: window.location.origin + '/?setup=password',
      })
      if (error && error.code !== 'user_not_found') throw error
      setSent(true)
    } catch (err) {
      setError(err.status === 429 ? 'Too many requests. Wait a moment before requesting another link.'
        : err.message || 'Could not request a reset link. Try again.')
    } finally {
      setBusy(false)
    }
  }

  return <section className="panel" aria-labelledby="reset-title">
    <h1 id="reset-title">{sent ? 'Check your inbox' : 'Reset your password'}</h1>
    {sent ? <p role="status" className="detail">If there’s an account for <strong>{email.trim()}</strong>,
      you’ll receive a reset link. Open it within one hour to choose a new password.</p>
      : <form onSubmit={requestLink}>
        <label>Email address<input type="email" name="email" autoComplete="email" autoCapitalize="none"
          spellCheck={false} required value={email} disabled={busy} onChange={e => setEmail(e.target.value)} /></label>
        {error && <p className="error" role="alert">{error}</p>}
        <button className="primary" disabled={busy}>{busy ? 'Requesting…' : 'Send reset link'}</button>
      </form>}
    <div className="switch"><button type="button" disabled={busy} onClick={back}>Back to sign in</button></div>
  </section>
}
