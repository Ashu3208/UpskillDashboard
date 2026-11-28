import { useEffect, useRef, useState } from 'react'

const roleLabels = { admin: 'Administrator', learner: 'Learner', coach: 'Coach' }

export default function Navbar({ access, user, logout, loggingOut }) {
  const [open, setOpen] = useState(false)
  const menu = useRef(null)
  const trigger = useRef(null)
  const profile = useRef(null)
  const learning = access?.role === 'learner' || access?.role === 'coach'
  const rawName = access?.name || user?.user_metadata?.name
  const name = typeof rawName === 'string' ? rawName.trim() : ''
  const words = name.split(/\s+/)
  const initials = name
    ? [words[0], ...(words.length > 1 ? [words.at(-1)] : [])].map(word => Array.from(word)[0]).join('')
    : Array.from(user?.email || '')[0]
  useEffect(() => {
    if (!open) return
    function dismiss(event) {
      if (!menu.current?.contains(event.target)) setOpen(false)
    }
    function escape(event) {
      if (event.key === 'Escape') {
        setOpen(false)
        trigger.current?.focus()
      }
    }
    document.addEventListener('pointerdown', dismiss)
    document.addEventListener('focusin', dismiss)
    document.addEventListener('keydown', escape)
    return () => {
      document.removeEventListener('pointerdown', dismiss)
      document.removeEventListener('focusin', dismiss)
      document.removeEventListener('keydown', escape)
    }
  }, [open])

  return <header className="app-navbar">
    <a className="brand" href={learning ? '#/' : '/'} aria-label="Upskill home">
      <img src="/upskill-mark.svg" alt="" width="30" height="30" />Upskill
    </a>
    {roleLabels[access?.role] && <>
      <nav aria-label="Account" className="account-nav" ref={menu}>
        <button ref={trigger} type="button" className="nav-trigger" aria-label="Account menu"
          aria-expanded={open} aria-controls="account-actions" onClick={() => setOpen(value => !value)}>
          <span aria-hidden="true" className="hamburger"><i /><i /><i /></span>
        </button>
        <div id="account-actions" className="account-actions" hidden={!open}>
          <button type="button" onClick={() => { setOpen(false); profile.current.showModal() }}>Profile</button>
          <button type="button" disabled={loggingOut} onClick={logout}>{loggingOut ? 'Logging out…' : 'Log out'}</button>
        </div>
      </nav>
      <dialog className="profile-dialog" ref={profile} aria-labelledby="profile-title"
        onClose={() => trigger.current?.focus()}>
        <div className="profile-heading"><h2 id="profile-title">Profile</h2>
          <button type="button" aria-label="Close profile" onClick={() => profile.current.close()}>×</button>
        </div>
        <div className="profile-identity">
          <span className="profile-avatar" aria-hidden="true">{initials?.toUpperCase()}</span>
          <div><h3>{name || user.email}</h3>
            <span className="profile-role">{roleLabels[access.role]}</span>
          </div>
        </div>
        <dl className="profile-details">
          {name && <div><dt>Email address</dt><dd>{user.email}</dd></div>}
          <div><dt>{access.role === 'admin' ? 'Access' : 'Center'}</dt><dd>{access.role === 'admin' ? 'All centers' : access.center}</dd></div>
        </dl>
      </dialog>
    </>}
  </header>
}
