import { useEffect, useRef, useState } from 'react'
import Select from 'react-select'
import { sendLoginEmail, supabase } from './supabase'
import RecipientPicker from './RecipientPicker'

const titles = {
  students: 'Add student', coaches: 'Add coach', courses: 'Add course', skills: 'Add skill',
  centers: 'Add center', pending: 'Add account link', link: 'Link account', email: 'Send login email',
}

function directoryRecipients(data) {
  const byEmail = new Map()
  for (const row of [...data.contacts, ...data.coaches, ...data.students]) {
    if (row.email) byEmail.set(row.email.toLowerCase(), { name: row.name, email: row.email.toLowerCase() })
  }
  return [...byEmail.values()].sort((a, b) => (a.name || a.email).localeCompare(b.name || b.email))
}

function RelationshipPicker({ label, field, rows, display, placeholder, disabled }) {
  const inputId = 'admin-' + field
  return <div className="directory-select">
    <label htmlFor={inputId}>{label}</label>
    <Select inputId={inputId} name={field} classNamePrefix="directory-select" isMulti isSearchable
      options={rows} getOptionLabel={row => row[display]} getOptionValue={row => row.id}
      isDisabled={disabled || !rows.length}
      menuPosition="fixed" menuPlacement="auto" maxMenuHeight={170}
      placeholder={rows.length ? placeholder : 'None available yet'}
      noOptionsMessage={() => 'No matching options'} />
  </div>
}

// An empty react-select multi-select emits one empty hidden input.
function selectedIds(fields, field) {
  return fields.getAll(field).filter(Boolean)
}

async function saveRecord(type, fields, center, role, student) {
  const name = fields.get('name')?.trim()
  const email = fields.get('email')?.trim().toLowerCase()
  if (fields.has('name') && !name) throw new Error('Enter a name.')
  let result
  let message
  if (type === 'centers') {
    result = await supabase.from('centers').insert({ name })
    message = 'Added center ' + name + '.'
  } else if (type === 'skills') {
    const slug = name.toLowerCase().replace(/\s+/g, '-')
    if (!/^[a-z0-9]+(-[a-z0-9]+)*$/.test(slug)) throw new Error('Use letters, numbers, spaces, or hyphens for the skill name.')
    result = await supabase.rpc('admin_add_skill', { p_slug: slug, p_courses: selectedIds(fields, 'course') })
    message = 'Added skill ' + slug + '.'
  } else if (type === 'courses') {
    const title = fields.get('title').trim()
    if (!title) throw new Error('Enter a course title.')
    result = await supabase.rpc('admin_add_course', { p_title: title, p_total_lessons: Number(fields.get('lessons')),
      p_skills: selectedIds(fields, 'skill'), p_prerequisites: selectedIds(fields, 'prerequisite') })
    message = 'Added course ' + title + '.'
  } else if (type === 'students' && !email) {
    result = await supabase.from('students').insert({ name, center_id: center })
    message = 'Added student ' + name + '.'
  } else {
    if (student) result = await supabase.rpc('link_upskill_account', { p_email: email, p_role: 'learner', p_target: student.id })
    else result = await supabase.rpc(role === 'coach' ? 'admin_add_coach' : 'create_and_link_learner',
      { p_email: email, p_name: name, p_center_id: center })
    message = result.data === 'pending' ? 'Access reserved for ' + email + ' until confirmed sign-in.' : 'Linked ' + email + '.'
  }
  if (result.error?.code === '23505' && type === 'skills') throw new Error('This skill already exists.')
  if (result.error) throw result.error
  return message
}

export default function AdminActionDialog({ action, data, close, complete, reload }) {
  const dialog = useRef(null)
  const { type, student } = action
  const [role, setRole] = useState(type === 'coaches' ? 'coach' : 'learner')
  const [recipient, setRecipient] = useState(null)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const needsCenter = ['students', 'coaches', 'pending'].includes(type)
  const needsEmail = needsCenter || type === 'link'
  const needsName = needsCenter || type === 'skills' || type === 'centers'
  const sending = type === 'email'
  const title = titles[type]
  const resend = recipient && data.contacts.some(c => c.email === recipient.email && c.login_requested)
  useEffect(() => {
    const node = dialog.current
    node.showModal()
    return () => node.close()
  }, [])
  async function submit(event) {
    event.preventDefault()
    if (busy || (sending && !recipient)) return
    const fields = new FormData(event.currentTarget)
    const center = data.centers.length === 1 ? data.centers[0].id : fields.get('center')
    setBusy(true)
    setError('')
    try {
      if (sending) {
        await sendLoginEmail(recipient.name, recipient.email)
        complete('Login email requested for ' + recipient.email + '.')
      } else complete(await saveRecord(type, fields, center, role, student))
    } catch (err) {
      setError(err.message || 'Could not complete the request. Try again.')
      reload()
    } finally {
      setBusy(false)
    }
  }
  return <dialog className="admin-dialog" ref={dialog} aria-labelledby="dialog-title"
    onCancel={e => { e.preventDefault(); if (!busy) close() }}>
    <h2 id="dialog-title">{title}</h2>
    {student && <p className="detail">{student.name} · {student.center}</p>}
    {type === 'pending' && <p className="detail">Reserve access by email for a new student or coach. Confirmed accounts receive access immediately.</p>}
    <form onSubmit={submit}><fieldset className="admin-fields" disabled={busy}>
      {sending && <RecipientPicker options={directoryRecipients(data)} selected={recipient} disabled={busy} onSelect={setRecipient} />}
      {type === 'pending' && <label>Access<select value={role} onChange={e => setRole(e.target.value)}>
        <option value="learner">Student</option><option value="coach">Coach</option></select></label>}
      {needsName && <label>{type === 'skills' ? 'Skill name' : 'Name'}<input name="name" required maxLength={160} /></label>}
      {type === 'skills' && <RelationshipPicker label="Courses that teach this skill" rows={data.courses}
        display="title" field="course" placeholder="Search courses…" disabled={busy} />}
      {needsEmail && <label>{type === 'students' ? 'Email address (optional)' : 'Email address'}
        <input type="email" name="email" required={type !== 'students'} maxLength={320} /></label>}
      {needsCenter && data.centers.length > 1 && <label>Center<select name="center" required defaultValue="">
        <option value="">Select a center</option>{data.centers.map(c => <option key={c.id} value={c.id}>{c.name}</option>)}</select></label>}
      {needsCenter && !data.centers.length && <p className="detail">No centers available.</p>}
      {type === 'courses' && <>
        <label>Course title<input name="title" required /></label>
        <label>Total lessons<input name="lessons" type="number" min="1" max="2147483647" step="1" required /></label>
        <RelationshipPicker label="Skills taught" rows={data.skills} display="slug" field="skill" placeholder="Search skills…" disabled={busy} />
        <RelationshipPicker label="Prerequisites" rows={data.courses} display="title" field="prerequisite" placeholder="Search courses…" disabled={busy} />
      </>}
      </fieldset>
      {error && <p role="alert" className="error">{error}</p>}
      <div className="dialog-actions"><button type="button" className="quiet" disabled={busy} onClick={close}>Cancel</button>
        <button className="primary" disabled={busy || (sending && !recipient) || (needsCenter && !data.centers.length)}>
          {busy ? 'Working…' : resend ? 'Resend login email' : title}
        </button></div>
    </form>
  </dialog>
}
