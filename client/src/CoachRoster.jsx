import { useEffect, useRef, useState } from 'react'
import StudentDetail from './StudentDetail'
import './CoachRoster.css'

const dates = new Intl.DateTimeFormat('en', { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'Asia/Kolkata' })
const filters = [
  { key: 'all', label: 'All students', description: 'Assigned to this center' },
  { key: 'risk', label: 'At risk', description: 'Inactive over 3 days in a course' },
  { key: 'track', label: 'On track', description: 'All ongoing courses on track' },
]
const statusNames = { risk: 'At risk', track: 'On track', complete: 'Completed', new: 'No courses' }

function studentStatus(s) {
  if (s.at_risk_courses > 0) return 'risk'
  if (s.unfinished_courses > 0) return 'track'
  return s.enrolled_courses > 0 ? 'complete' : 'new'
}

export default function CoachRoster({ students, refresh, studentId, courseId }) {
  const [filter, setFilter] = useState('all')
  const [query, setQuery] = useState('')
  const backButton = useRef(null)
  const [returnTo, setReturnTo] = useState('')
  const rowButton = useRef(null)
  const selected = students.find(s => s.id === studentId)
  useEffect(() => {
    if (studentId) backButton.current?.focus()
    else rowButton.current?.focus()
  }, [studentId])

  if (selected) return <>
    {!courseId && <a href="#/" className="coach-back" ref={backButton}>
      <span aria-hidden="true">←</span> Student roster
    </a>}
    <StudentDetail key={selected.id} student={selected} coach courseId={courseId} refreshRoster={refresh} />
  </>

  const counts = { all: students.length, risk: 0, track: 0 }
  for (const s of students) {
    const status = studentStatus(s)
    if (status in counts) counts[status]++
  }
  const rows = students.filter(s =>
    (filter === 'all' || studentStatus(s) === filter) && s.name.toLowerCase().includes(query.trim().toLowerCase())
  ).sort((a, b) => b.at_risk_courses - a.at_risk_courses || a.name.localeCompare(b.name))

  return <div className="coach-overview">
    <div className="roster-tools"><h1>Student roster</h1>
      <input type="search" placeholder="Search students…" aria-label="Search students" value={query} onChange={e => setQuery(e.target.value)} />
    </div>
    <div className="coach-filters" role="group" aria-label="Filter students by status">
      {filters.map(f => <button type="button" key={f.key} className={'coach-metric ' + f.key}
        aria-pressed={filter === f.key} onClick={() => setFilter(f.key)}>
        <span className="metric-label">{f.label}</span>
        <strong>{counts[f.key]}</strong>
        <small>{f.description}</small>
      </button>)}
    </div>
    <section className="coach-roster" aria-label="Student roster">
      {rows.length ? <>
        <div className="roster-columns roster-labels" aria-hidden="true">
          <span>Student</span><span>Status</span><span>Course to review</span><span>Past 7 days</span><span>Last active</span><span />
        </div>
        <ul className="roster-list">{rows.map(s => {
          const status = studentStatus(s)
          return <li key={s.id}>
            <button type="button" className="roster-columns roster-student"
              ref={s.id === returnTo ? rowButton : undefined}
              onClick={() => { setReturnTo(s.id); window.location.hash = '/students/' + s.id }}>
              <strong className="roster-name">{s.name}</strong>
              <span className={'roster-status ' + status}>{statusNames[status]}</span>
              <span className="roster-course"><small>Course to review</small>{s.review_course || '—'}</span>
              <span className="roster-days"><small>Past 7 days</small>{s.active_days} active {s.active_days === 1 ? 'day' : 'days'}</span>
              <span className="roster-last"><small>Last active</small>{s.last_active_at ? dates.format(new Date(s.last_active_at)) : 'No activity yet'}</span>
              <span className="roster-arrow" aria-hidden="true">→</span>
            </button>
          </li>
        })}</ul>
      </> : <div className="roster-empty"><p>{students.length ? 'No students match this view.' : 'No students assigned to this center yet.'}</p>
        {students.length > 0 && <button type="button" className="ld-link" onClick={() => { setFilter('all'); setQuery('') }}>Show all students</button>}
      </div>}
    </section>
  </div>
}
