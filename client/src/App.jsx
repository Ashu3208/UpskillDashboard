import { useEffect, useState } from 'react'
import { supabase } from './supabase'
import Account from './Account'
import './App.css'

function getConfirmationError() {
  const url = new URL(window.location.href)
  const fragment = new URLSearchParams(url.hash.slice(1))
  const error = url.searchParams.get('error') || fragment.get('error')
  return error ? 'This confirmation link could not be used. Try signing in or request a new confirmation email.' : ''
}

const confirmationError = getConfirmationError()

function AuthForm() {
  const [mode, setMode] = useState('signin')
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState(confirmationError)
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
  const [loading, setLoading] = useState(Boolean(supabase))

  useEffect(() => {
    if (!supabase) return
    const { data } = supabase.auth.onAuthStateChange((_event, currentSession) => {
      setSession(currentSession)
      setLoading(false)
    })
    return () => data.subscription.unsubscribe()
  }, [])

  return (
    <>
      <header><div className="brand"><span className="brand-mark" aria-hidden="true"><i /><i /><i /></span>Upskill</div></header>
      <main>
        {loading ? <p role="status" className="detail">Checking your session…</p>
          : session ? <Account key={session.user.id} email={session.user.email} /> : <AuthForm />}
      </main>
    </>
  )
}
