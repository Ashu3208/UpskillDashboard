import { useEffect, useState } from 'react'
import { sendLoginEmail, supabase } from './supabase'
import AdminActionDialog from './AdminActionDialog'
import './AdminPanel.css'

const sections = {
  students: { label: 'Students', columns: [['name', 'Student'], ['email', 'Email'], ['center', 'Center'], ['accountStatus', 'Account']] },
  coaches: { label: 'Coaches', columns: [['name', 'Coach'], ['email', 'Email'], ['center', 'Center'], ['accountStatus', 'Account']] },
  courses: { label: 'Courses', columns: [['title', 'Course'], ['lessons', 'Lessons'], ['skills', 'Skills taught'], ['prerequisites', 'Prerequisites']] },
  skills: { label: 'Skills', columns: [['slug', 'Skill'], ['courses', 'Taught by']] },
  pending: { label: 'Pending links', columns: [['email', 'Email'], ['role', 'Access'], ['target', 'Assignment']] },
  contacts: { label: 'Login emails', columns: [['name', 'Name'], ['email', 'Email address']] },
}

function cellText(value) {
  if (Array.isArray(value)) return value.length ? value.join(', ') : 'None'
  return value ?? '—'
}

export default function AdminPanel({ email, logout, loggingOut, logoutError }) {
  const [section, setSection] = useState('students')
  const [query, setQuery] = useState('')
  const [data, setData] = useState(null)
  const [revision, setRevision] = useState(0)
  const [loadError, setLoadError] = useState('')
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')
  const [action, setAction] = useState(null)
  const [sendingTo, setSendingTo] = useState('')

  useEffect(() => {
    let active = true
    supabase.rpc('admin_directory').then(({ data, error }) => {
      if (!active) return
      setLoadError(error?.message || '')
      if (error) return
      const pending = data.pending.map(item => ({
        ...item,
        role: item.student_id ? 'Learner' : 'Coach',
        target: item.student_id
          ? data.students.find(s => s.id === item.student_id)?.name
          : data.centers.find(c => c.id === item.center_id)?.name,
      }))
      const reserved = new Map(pending.filter(item => item.student_id).map(item => [item.student_id, item.email]))
      const students = data.students.map(row => ({
        ...row,
        email: row.email || reserved.get(row.id),
        accountStatus: row.linked ? 'Linked' : reserved.has(row.id) ? 'Pending' : 'Unlinked',
      }))
      const contactNames = new Map(data.contacts.map(c => [c.email, c.name]))
      const coaches = [
        ...data.coaches.map(row => ({ ...row, accountStatus: 'Linked' })),
        ...pending.filter(row => row.center_id).map(row => ({
          id: row.id, name: contactNames.get(row.email) || row.email, email: row.email,
          center: row.target, accountStatus: 'Pending',
        })),
      ].sort((a, b) => a.name.localeCompare(b.name))
      setData({ ...data, students, coaches, pending })
    })
    return () => { active = false }
  }, [revision])

  const reload = () => setRevision(value => value + 1)
  function openAction(next) {
    setNotice('')
    setError('')
    setAction(next)
  }
  async function emailRow(row) {
    setSendingTo(row.email)
    setError('')
    setNotice('')
    try {
      await sendLoginEmail(row.name, row.email)
      setNotice('Login email requested for ' + row.email + '.')
    } catch (err) {
      setError(err.message || 'Could not send the login email.')
    } finally {
      setSendingTo('')
      reload()
    }
  }

  async function cancelLink(row) {
    if (!window.confirm('Cancel the pending ' + row.role.toLowerCase() + ' link for ' + row.email + '?')) return
    setError('')
    setNotice('')
    const result = await supabase.from('pending_assignments').delete().eq('id', row.id).select('id')
    if (result.error) setError(result.error.message)
    else setNotice(result.data.length ? 'Pending link canceled.' : 'This link is no longer pending.')
    reload()
  }

  const contactsByEmail = new Map(data?.contacts.map(contact => [contact.email, contact]))
  function rowAction(row) {
    if (section === 'pending') return <button className="row-action" onClick={() => cancelLink(row)}>Cancel link</button>
    const saved = row.email && contactsByEmail.get(row.email.toLowerCase())
    if (row.email) return <button className="row-action" disabled={!!sendingTo} onClick={() => emailRow(row)}>
      {sendingTo === row.email ? 'Sending…' : saved?.login_requested ? 'Resend login email' : 'Email login link'}
    </button>
    if (section === 'students' && row.accountStatus === 'Unlinked') {
      return <button className="row-action" onClick={() => openAction({type:'link', student:row})}>Link account</button>
    }
    return '—'
  }

  const { label, columns } = sections[section]
  const rows = data?.[section] || []
  const filtered = rows.filter(row => columns.some(([key]) => cellText(row[key]).toString().toLowerCase().includes(query.trim().toLowerCase())))
  const actions = ['students', 'coaches', 'contacts', 'pending'].includes(section)
  return <section className="admin-workspace" aria-label="Account administration">
    <aside className="admin-sidebar">
      <h1>Administration</h1>
      <nav aria-label="Admin directory">{Object.entries(sections).map(([key, item]) =>
        <button key={key} aria-current={section === key ? 'page' : undefined} onClick={() => {
          setSection(key); setQuery(''); setError(''); setNotice('')
        }}>{item.label}{data && <span>{data[key].length}</span>}</button>
      )}</nav>
      <div className="admin-session"><small>{email}</small><button className="secondary" disabled={loggingOut} onClick={logout}>Log out</button></div>
    </aside>
    <div className="admin-content">
      <div className="admin-heading"><h2>{label}</h2></div>
      {notice && <p className="feedback" role="status">{notice}</p>}
      {(error || logoutError) && <p className="error" role="alert">{error || logoutError}</p>}
      {loadError && <p className="error" role="alert">{loadError} <button className="quiet" onClick={reload}>Retry</button></p>}
      {!data && !loadError && <p role="status">Loading directory…</p>}
      {data && <div className="directory-table">
        <div className="directory-tools"><input type="search" aria-label={'Search ' + label.toLowerCase()} placeholder={'Search ' + label.toLowerCase() + '…'} value={query} onChange={e => setQuery(e.target.value)} />
          <div className="directory-actions"><button className="quiet" onClick={reload}>Refresh</button>
            <button className="primary" disabled={!!sendingTo} onClick={() => openAction({ type: section === 'contacts' ? 'email' : section })}>
              {section === 'contacts' ? 'Send login email' : 'Add'}
            </button>
          </div></div>
        {filtered.length ? <div className="table-scroll" tabIndex={0} role="region" aria-label={label + ' table'}>
          <table><thead><tr>{columns.map(([key,title]) => <th key={key} scope="col">{title}</th>)}{actions && <th scope="col">Action</th>}</tr></thead>
          <tbody>{filtered.map(row => <tr key={row.id}>{columns.map(([key]) => <td key={key}>{cellText(row[key])}</td>)}
            {actions && <td>{rowAction(row)}</td>}
          </tr>)}</tbody></table>
        </div> : <p className="directory-empty">{query ? 'No matching records.' : section === 'contacts' ? 'Choose Send login email to find a recipient by name or email.' : 'No ' + label.toLowerCase() + ' yet.'}</p>}
      </div>}
    </div>
    {action && data && <AdminActionDialog action={action} data={data} close={() => setAction(null)} reload={reload} complete={message => {
      setQuery('')
      setNotice(message); setAction(null); reload()
    }} />}
  </section>
}
