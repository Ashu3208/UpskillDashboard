import { useEffect, useRef, useState } from 'react'
import { sendLoginEmail, supabase } from './supabase'
import RecipientPicker from './RecipientPicker'
import './AdminPanel.css'

const sections = {
  students: { label: 'Students', columns: [['name', 'Student'], ['email', 'Email'], ['center', 'Center'], ['accountStatus', 'Account']] },
  coaches: { label: 'Coaches', columns: [['name', 'Coach'], ['email', 'Email'], ['center', 'Center']] },
  courses: { label: 'Courses', columns: [['title', 'Course'], ['lessons', 'Lessons'], ['skills', 'Skills taught'], ['prerequisites', 'Prerequisites']] },
  skills: { label: 'Skills', columns: [['slug', 'Skill'], ['courses', 'Taught by']] },
  pending: { label: 'Pending links', columns: [['email', 'Email'], ['role', 'Access'], ['target', 'Assignment']] },
  contacts: { label: 'Login emails', columns: [['name', 'Name'], ['email', 'Email address']] },
}

function cellText(value) {
  if (Array.isArray(value)) return value.length ? value.join(', ') : 'None'
  return value ?? '—'
}

function directoryRecipients(data) {
  const byEmail = new Map()
  function add(email, name) {
    const address = email?.trim().toLowerCase()
    if (!address) return
    const existing = byEmail.get(address)
    if (!existing || (!existing.name && name)) byEmail.set(address, { email: address, name })
  }

  for (const row of [...data.students, ...data.coaches, ...data.contacts]) add(row.email, row.name)
  for (const row of data.pending) add(row.email, row.student_id ? row.target : '')
  return [...byEmail.values()].sort((a, b) =>
    (a.name || a.email).localeCompare(b.name || b.email) || a.email.localeCompare(b.email))
}

function ActionDialog({ action, data, close, complete, reload }) {
  const dialog = useRef(null)
  const sending = action.type === 'email'
  const recipients = sending ? directoryRecipients(data) : []
  const [recipientEmail, setRecipientEmail] = useState(action.email?.toLowerCase() || '')
  const recipient = recipients.find(row => row.email === recipientEmail) || null
  const [email, setEmail] = useState(action.email || '')
  const [role, setRole] = useState(action.role || 'learner')
  const [name, setName] = useState('')
  const [chosenCenter, setChosenCenter] = useState('')
  const centerId = data.centers.length === 1 ? data.centers[0].id : chosenCenter
  const student = action.student
  const creatingLearner = !sending && !student && role === 'learner'
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const canLink = email.trim() && (student || data.centers.some(center => center.id === centerId))
    && (!creatingLearner || name.trim())

  useEffect(() => {
    const node = dialog.current
    node.showModal()
    return () => node.close()
  }, [])

  async function submit(event) {
    event.preventDefault()
    if (busy || !(sending ? recipient : canLink)) return
    const address = sending ? recipient.email : email.trim().toLowerCase()
    setBusy(true)
    setError('')
    try {
      if (sending) {
        await sendLoginEmail(recipient.name, address)
        complete('Login email requested for ' + address + '.')
      } else {
        const result = creatingLearner
          ? await supabase.rpc('create_and_link_learner', { p_email: address, p_name: name.trim(), p_center_id: centerId })
          : await supabase.rpc('link_upskill_account', { p_email: address, p_role: role, p_target: student?.id ?? centerId })
        if (result.error) throw result.error
        complete(result.data === 'pending'
          ? 'Link saved for ' + address + '. Access starts when they sign in with their confirmed email.'
          : address + ' now has ' + role + ' access.')
      }
    } catch (err) {
      setError(err.message || 'Could not complete the request. Try again.')
      reload()
    } finally {
      setBusy(false)
    }
  }

  const knownRecipient = sending && data.contacts.some(row => row.email === recipient?.email)
  const submitLabel = sending ? (knownRecipient ? 'Resend login email' : 'Send login email') : 'Link account'

  let detail = 'Assign coach access to a center by email.'
  if (sending) detail = 'The recipient can open the link to sign in to Upskill.'
  else if (student) detail = 'Link an email to ' + student.name + ' at ' + student.center + '.'
  else if (creatingLearner) detail = 'Create a learner and link their email. For an existing learner, use Link account in their Students row.'

  return <dialog className="admin-dialog" ref={dialog} aria-labelledby="dialog-title"
    onCancel={e => { e.preventDefault(); if (!busy) close() }}>
    <h2 id="dialog-title">{sending ? 'Send login email' : 'Link account'}</h2>
    <p className="detail">{detail}</p>
    <form onSubmit={submit}>
      {sending ? <RecipientPicker options={recipients} selected={recipient} disabled={busy}
        onSelect={row => { setRecipientEmail(row?.email || ''); setError('') }} /> : <>
        {!student && <label>Access<select value={role} disabled={busy} onChange={e => { setRole(e.target.value); setError('') }}>
          <option value="learner">Learner</option><option value="coach">Coach</option>
        </select></label>}
        {creatingLearner && <label>Name<input required autoComplete="off" value={name} disabled={busy} onChange={e => setName(e.target.value)} /></label>}
        <label>Email address<input type="email" required maxLength={320} value={email} disabled={busy} onChange={e => setEmail(e.target.value)} /></label>
        {!student && data.centers.length > 1 && <label>Center
          <select required value={centerId} disabled={busy} onChange={e => setChosenCenter(e.target.value)}>
            <option value="">Select a center</option>
            {data.centers.map(row => <option key={row.id} value={row.id}>{row.name}</option>)}
          </select>
        </label>}
        {!student && !data.centers.length && <p className="detail">No centers available.</p>}
      </>}
      {error && <p role="alert" className="error">{error}</p>}
      <div className="dialog-actions"><button type="button" className="quiet" disabled={busy} onClick={close}>Cancel</button>
        <button className="primary" disabled={busy || (sending ? !recipient : !canLink)}>
          {busy ? 'Working…' : submitLabel}
        </button></div>
    </form>
  </dialog>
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
    Promise.all([
      supabase.rpc('admin_directory'),
      supabase.from('pending_assignments').select('id,email,student_id,center_id').order('email'),
    ]).then(([directory, assignments]) => {
      if (!active) return
      const error = directory.error || assignments.error
      setLoadError(error?.message || '')
      if (error) return
      const data = directory.data
      const pending = assignments.data.map(item => ({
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
      setData({ ...data, students, pending })
    })
    return () => { active = false }
  }, [revision])

  const reload = () => setRevision(value => value + 1)
  function openAction(next) {
    setNotice('')
    setError('')
    setAction(next)
  }
  async function resend(row) {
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
    if (saved) return <button className="row-action" disabled={!!sendingTo} onClick={() => resend(saved)}>
      {sendingTo === saved.email ? 'Sending…' : 'Resend login email'}
    </button>
    if (row.email) return <button className="row-action" disabled={!!sendingTo}
      onClick={() => openAction({type:'email', name:row.name, email:row.email})}>Email login link</button>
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
      <div className="admin-heading"><h2>{label}</h2><div className="directory-actions">
        <button className="quiet" disabled={!data || !!sendingTo} onClick={() => openAction({type:'link', role:section === 'coaches' ? 'coach' : 'learner'})}>Link account</button>
        <button className="primary" disabled={!data || !!sendingTo} onClick={() => openAction({type:'email'})}>Send login email</button>
      </div></div>
      {notice && <p className="feedback" role="status">{notice}</p>}
      {(error || logoutError) && <p className="error" role="alert">{error || logoutError}</p>}
      {loadError && <p className="error" role="alert">{loadError} <button className="quiet" onClick={reload}>Retry</button></p>}
      {!data && !loadError && <p role="status">Loading directory…</p>}
      {data && <div className="directory-table">
        <div className="directory-tools"><input type="search" aria-label={'Search ' + label.toLowerCase()} placeholder={'Search ' + label.toLowerCase() + '…'} value={query} onChange={e => setQuery(e.target.value)} />
          <button className="quiet" onClick={reload}>Refresh</button></div>
        {filtered.length ? <div className="table-scroll" tabIndex={0} role="region" aria-label={label + ' table'}>
          <table><thead><tr>{columns.map(([key,title]) => <th key={key} scope="col">{title}</th>)}{actions && <th scope="col">Action</th>}</tr></thead>
          <tbody>{filtered.map(row => <tr key={row.id}>{columns.map(([key]) => <td key={key}>{cellText(row[key])}</td>)}
            {actions && <td>{rowAction(row)}</td>}
          </tr>)}</tbody></table>
        </div> : <p className="directory-empty">{query ? 'No matching records.' : section === 'contacts' ? 'Recipients appear here when you request a login email.' : 'No ' + label.toLowerCase() + ' yet.'}</p>}
      </div>}
    </div>
    {action && data && <ActionDialog action={action} data={data} close={() => setAction(null)} reload={reload} complete={message => {
      if (action.type === 'email') { setSection('contacts'); setQuery('') }
      setNotice(message); setAction(null); reload()
    }} />}
  </section>
}
