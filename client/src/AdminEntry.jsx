import { useEffect, useRef, useState } from 'react'
import { supabase } from './supabase'
import CourseLessons from './CourseLessons'
import { skillName } from './skillName'

function Tags({ values, empty }) {
  if (!values.length) return <span className="entry-muted">{empty}</span>
  return <ul className="entry-tags">{values.map(value => <li key={value}>{value}</li>)}</ul>
}

function Related({ title, entries, section, open, empty }) {
  return <section className="entry-group"><h3>{title}<span className="entry-count">{entries.length}</span></h3>
    {entries.length ? <ul className="entry-list">{entries.map(e =>
      <li key={e.id}><button type="button" onClick={() => open(section, e.id)}>
        <span>{e.name || e.title || e.slug || e.email}</span><span className="entry-chevron" aria-hidden="true">›</span>
      </button></li>)}</ul> : <p className="entry-empty">{empty}</p>}
  </section>
}

function StudentProgress({ id, open }) {
  const [progress, setProgress] = useState(null)
  const [error, setError] = useState('')
  const [attempt, setAttempt] = useState(0)
  useEffect(() => {
    let active = true
    supabase.rpc('admin_student_progress', { p_student: id }).then(({ data, error }) => {
      if (active) { setProgress(data); setError(error?.message || (!data ? 'Student unavailable.' : '')) }
    })
    return () => { active = false }
  }, [id, attempt])
  if (error) return <p role="alert">{error} <button className="quiet" onClick={() => setAttempt(n => n + 1)}>Retry</button></p>
  if (!progress) return <p role="status">Loading progress…</p>
  return <section className="entry-group"><h3>Learning progress</h3>
    <dl className="entry-facts">
      <div><dt>Learning goals</dt><dd><Tags values={progress.skills.filter(s => s.goal).map(s => skillName(s.slug))} empty="No goals set" /></dd></div>
      <div><dt>Earned skills</dt><dd><Tags values={progress.skills.filter(s => s.earned).map(s => skillName(s.slug))} empty="None earned yet" /></dd></div>
    </dl>
    {progress.courses.length ? <ul className="entry-list entry-progress">{progress.courses.map(c =>
      <li key={c.course_id}><button type="button" onClick={() => open('courses', c.course_id)}>
        <span>{c.title}</span><span className="entry-percent">{c.percent_complete}%</span>
        <progress value={c.completed_lessons} max={c.total_lessons} aria-label={c.title + ' progress'} />
      </button></li>)}</ul> : <p className="entry-empty">No enrollments yet.</p>}
  </section>
}

export default function AdminEntry({ section, row, columns, data, open, reload }) {
  const value = row.name ?? row.title ?? row.slug
  const [editing, setEditing] = useState(false)
  const [name, setName] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const heading = useRef(null)
  const pencil = useRef(null)
  const input = useRef(null)

  useEffect(() => { heading.current?.focus() }, [])
  useEffect(() => { if (editing) input.current?.select() }, [editing])

  function closeEditor() {
    setEditing(false)
    setError('')
    requestAnimationFrame(() => pencil.current?.focus())
  }
  async function rename(event) {
    event.preventDefault()
    if (!name.trim() || busy) return
    setBusy(true)
    setError('')
    try {
      const kind = section === 'coaches' && row.accountStatus === 'Pending' ? 'pending_coaches' : section
      const { error } = await supabase.rpc('admin_rename_entry', { p_kind: kind, p_id: row.id, p_name: name.trim() })
      if (error) throw error
      closeEditor()
      reload()
    } catch (err) { setError(err.message || 'Could not save the name.') }
    finally { setBusy(false) }
  }

  const centerId = section === 'centers' ? row.id : row.center_id
  // Center counts and the courses teaching a skill appear with their linked records below.
  const facts = columns.slice(1).filter(([key]) => !['courses', 'studentCount', 'coachCount'].includes(key))
  function factValue(key) {
    if (key === 'center' && centerId) return <button className="entry-text-link" onClick={() => open('centers', centerId)}>{row.center}</button>
    if (key === 'target' && row.target) return <button className="entry-text-link" onClick={() => open(row.student_id ? 'students' : 'centers', row.student_id || row.center_id)}>{row.target}</button>
    if (key === 'accountStatus') return <span className="entry-status">{row.accountStatus}</span>
    if (Array.isArray(row[key])) return <Tags values={key === 'skills' ? row[key].map(skillName) : row[key]} empty="None" />
    return row[key] ?? '—'
  }
  return <div className="admin-entry">
    <div className="entry-summary">
      {editing ? <form className="entry-rename" onSubmit={rename}
        onKeyDown={e => { if (e.key === 'Escape' && !busy) closeEditor() }}>
        <label>Name<input ref={input} required value={name} disabled={busy} onChange={e => setName(e.target.value)} /></label>
        <div><button className="primary" disabled={!name.trim() || busy}>{busy ? 'Saving…' : 'Save'}</button>
          <button type="button" className="quiet" disabled={busy} onClick={closeEditor}>Cancel</button></div>
      </form> : <div className="entry-heading">
        <h2 ref={heading} tabIndex={-1}>{value || row.email}</h2>
        {section !== 'pending' && <button className="entry-pencil" type="button" ref={pencil} aria-label="Edit name" title="Edit name"
          onClick={() => { setName(value ?? ''); setEditing(true) }}>
          <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
            <path d="m15 5 4 4M4 20l4-1 12-12a2.8 2.8 0 0 0-4-4L4 15z" />
          </svg>
        </button>}
      </div>}
      {error && <p className="error" role="alert">{error}</p>}
      {facts.length > 0 && <dl className="entry-facts">{facts.map(([key,label]) =>
        <div key={key}><dt>{label}</dt><dd>{factValue(key)}</dd></div>)}</dl>}
    </div>
    {section === 'courses' && <CourseLessons key={row.id} courseId={row.id} editing />}
    {section === 'students' && <StudentProgress id={row.id} open={open} />}
    <div className="entry-relations">
      {['centers','coaches'].includes(section) && <Related title="Students in this center" section="students" entries={data.students.filter(s => s.center_id === centerId)} open={open} empty="No students assigned." />}
      {section === 'centers' && <Related title="Coaches" section="coaches" entries={data.coaches.filter(c => c.center_id === row.id)} open={open} empty="No coaches assigned." />}
      {section === 'skills' && <Related title="Courses teaching this skill" section="courses" entries={data.courses.filter(c => c.skills.includes(row.slug))} open={open} empty="No courses teach this skill yet." />}
      {['pending','contacts'].includes(section) && <>
        <Related title="Student records" section="students" entries={data.students.filter(s => s.email?.toLowerCase() === row.email.toLowerCase())} open={open} empty="No student linked to this email." />
        <Related title="Coach records" section="coaches" entries={data.coaches.filter(c => c.email?.toLowerCase() === row.email.toLowerCase())} open={open} empty="No coach linked to this email." />
      </>}
    </div>
  </div>
}
