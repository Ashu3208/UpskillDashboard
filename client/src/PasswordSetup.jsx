import { useState } from 'react'
import { supabase } from './supabase'

export default function PasswordSetup({ email, onSaved }) {
  const [password, setPassword] = useState('')
  const [confirmation, setConfirmation] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  async function save(event) {
    event.preventDefault()
    if (busy) return
    if (confirmation !== password) {
      setError('The passwords do not match.')
      return
    }
    setError('')
    setBusy(true)
    try {
      const result = await supabase.auth.updateUser({ password })
      if (result.error) throw result.error
      onSaved()
    } catch (err) {
      setError(err.message || 'Could not save the password. Try again.')
    } finally {
      setBusy(false)
    }
  }

  return <section className="panel" aria-labelledby="password-title">
    <h1 id="password-title">Set your password</h1>
    <p className="detail">Use this password with <strong>{email}</strong> the next time you sign in.</p>
    <form onSubmit={save}>
      <label>New password<input type="password" autoComplete="new-password" required
        disabled={busy} value={password} onChange={e => setPassword(e.target.value)} /></label>
      <label>Confirm new password<input type="password" autoComplete="new-password" required
        disabled={busy} value={confirmation} onChange={e => setConfirmation(e.target.value)} /></label>
      {error && <p role="alert" className="error">{error}</p>}
      <button className="primary" disabled={busy}>{busy ? 'Saving…' : 'Save password and continue'}</button>
    </form>
  </section>
}
