import { useEffect, useState } from 'react'
import { emailLinkResult, finishPasswordSetup, needsPassword, supabase } from './supabase'
import Account from './Account'
import PasswordSetup from './PasswordSetup'
import PasswordResetRequest from './PasswordResetRequest'
import './App.css'

function AuthForm() {
  const [mode, setMode] = useState('signin')
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')
  const registering = mode === 'register'
  const confirming = mode === 'confirm'

  function changeMode(next) {
    setMode(next)
    setPassword('')
    setError('')
    setNotice('')
  }

  async function submit(event) {
    event.preventDefault()
    if (busy) return
    setError('')
    setNotice('')
    if (!supabase) {
      setError('Sign-in needs a Supabase connection. Add the project URL and publishable key to client/.env.local, then restart Vite.')
      return
    }
    setBusy(true)
    const address = email.trim()
    const options = { emailRedirectTo: window.location.origin + '/' }
    try {
      if (confirming) {
        const result = await supabase.auth.resend({ type: 'signup', email: address, options })
        if (result.error) throw result.error
        setNotice('Confirmation requested. Check your inbox again.')
      } else if (registering) {
        const result = await supabase.auth.signUp({ email: address, password, options })
        if (result.error) throw result.error
        if (!result.data.session) changeMode('confirm')
      } else {
        const result = await supabase.auth.signInWithPassword({ email: address, password })
        if (result.error?.code === 'email_not_confirmed') {
          changeMode('confirm')
        } else if (result.error) {
          throw result.error
        }
      }
    } catch (err) {
      setError(err.message || 'Unable to connect. Please try again.')
    } finally {
      setBusy(false)
    }
  }

  if (mode === 'reset') return <PasswordResetRequest email={email} setEmail={setEmail} back={() => changeMode('signin')} />

  const action = confirming ? 'Resend confirmation email' : registering ? 'Create account' : 'Sign in'
  return (
    <section className="panel" aria-labelledby="auth-title">
      <h1 id="auth-title">{confirming ? 'Check your inbox' : registering ? 'Create an account' : 'Sign in to Upskill'}</h1>
      {confirming && <p className="detail">Open the confirmation link sent to <strong>{email.trim()}</strong> to finish signing up.</p>}
      <form onSubmit={submit}>
        {!confirming && <>
          <label>Email address
            <input type="email" name="email" autoComplete="email" autoCapitalize="none" spellCheck={false}
              placeholder="you@example.com" required value={email} onChange={e => setEmail(e.target.value)} disabled={busy} />
          </label>
          <label>Password
            <input key={mode} type="password" name="password" autoComplete={registering ? 'new-password' : 'current-password'}
              required value={password} onChange={e => setPassword(e.target.value)} disabled={busy} />
          </label>
          {!registering && <button className="forgot-password" type="button" disabled={busy}
            onClick={() => changeMode('reset')}>Forgot password?</button>}
        </>}
        {error && <p role="alert" className="error">{error}</p>}
        {notice && <p role="status" className="detail">{notice}</p>}
        <button className="primary" disabled={busy}>{busy ? 'Please wait…' : action}</button>
      </form>
      <div className="switch">
        {!confirming && (registering ? 'Already have an account? ' : 'New to Upskill? ')}
        <button type="button" disabled={busy} onClick={() => changeMode(registering || confirming ? 'signin' : 'register')}>
          {confirming ? 'Back to sign in' : registering ? 'Sign in' : 'Create an account'}
        </button>
      </div>
    </section>
  )
}

export default function App() {
  const [session, setSession] = useState(null)
  const [loading, setLoading] = useState(true)
  const [linkError, setLinkError] = useState('')
  const [setup, setSetup] = useState(false)

  useEffect(() => {
    let active = true
    let subscription
    emailLinkResult.then(error => {
      if (!active) return
      setLinkError(error)
      if (!supabase) { setLoading(false); return }
      subscription = supabase.auth.onAuthStateChange((_event, currentSession) => {
        setSession(currentSession)
        setSetup(Boolean(currentSession && needsPassword(currentSession.user.id)))
        setLoading(false)
      }).data.subscription
    })
    return () => { active = false; subscription?.unsubscribe() }
  }, [])

  return (
    <>
      <header><div className="brand"><span className="brand-mark" aria-hidden="true"><i /><i /><i /></span>Upskill</div></header>
      <main>
        {loading ? <p role="status" className="detail">Checking your session…</p>
          : linkError ? <section className="panel"><h1>Email link unavailable</h1><p role="alert" className="detail">{linkError}</p>
            <button className="primary" onClick={() => setLinkError('')}>{session ? 'Continue with current account' : 'Back to sign in'}</button></section>
          : session && setup ? <PasswordSetup key={session.user.id} email={session.user.email} onSaved={() => {
            finishPasswordSetup(session.user.id)
            setSetup(false)
          }} />
          : session ? <Account key={session.user.id} email={session.user.email} /> : <AuthForm />}
      </main>
    </>
  )
}
