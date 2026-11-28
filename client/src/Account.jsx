import { lazy, Suspense, useEffect, useState } from 'react'
import Navbar from './Navbar'
import { supabase } from './supabase'

const AdminPanel = lazy(() => import('./AdminPanel'))

const LearningDashboard = lazy(() => import('./LearningDashboard'))

export default function Account({ user }) {
  const { email } = user
  const [access, setAccess] = useState(null)
  const [error, setError] = useState('')
  const [revision, setRevision] = useState(0)
  const [loggingOut, setLoggingOut] = useState(false)

  useEffect(() => {
    let active = true
    supabase.rpc('activate_my_upskill_access').then(({ data, error }) => {
      if (!active) return
      setAccess(data)
      setError(error?.message || '')
    })
    return () => { active = false }
  }, [revision])

  async function logout() {
    setLoggingOut(true)
    try {
      const { error } = await supabase.auth.signOut({ scope: 'local' })
      if (error) throw error
      if (window.location.hash.startsWith('#/')) {
        window.history.replaceState(null, '', window.location.pathname + window.location.search)
      }
    } catch (err) {
      setError(err.message || 'Unable to log out.')
    } finally {
      setLoggingOut(false)
    }
  }

  let content
  if (access?.role === 'admin') content = (
    <Suspense fallback={<p role="status">Loading administration…</p>}>
      <AdminPanel logoutError={error} />
    </Suspense>
  )

  else if (access?.role === 'learner' || access?.role === 'coach') content = (
    <Suspense fallback={<p role="status">Loading learning dashboard…</p>}>
      <LearningDashboard access={access} logoutError={error} />
    </Suspense>
  )

  else content = <section className="panel account">
    {access?.role === 'pending' && <>
      <h1>Waiting for access</h1>
      <p className="detail">Ask your administrator to link <strong>{email}</strong> to a learner record or assign you to a center as a coach.</p>
    </>}
    {!access && !error && <p role="status">Checking account access…</p>}
    {error && <p role="alert" className="error">{error}</p>}
    {(error || access?.role === 'pending') && <button type="button" className="primary"
      onClick={() => { setAccess(null); setError(''); setRevision(n => n + 1) }}>Check access</button>}
    <footer><button className="secondary" type="button" onClick={logout} disabled={loggingOut}>{loggingOut ? 'Logging out…' : 'Log out'}</button></footer>
  </section>
  return <>
    <Navbar access={access} user={user} logout={logout} loggingOut={loggingOut} />
    <main>{content}</main>
  </>
}
