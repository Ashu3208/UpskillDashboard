import { useEffect, useState } from 'react'
import Select from 'react-select'
import { supabase } from './supabase'
import './LearningDashboard.css'

const skillNames = { css: 'CSS', html: 'HTML', sql: 'SQL', javascript: 'JavaScript', react: 'React' }
const skillName = slug => skillNames[slug] || (slug[0].toUpperCase() + slug.slice(1)).replaceAll('-', ' ')
const states = { at_risk: 'At risk', on_track: 'On track', completed: 'Completed' }
const dates = new Intl.DateTimeFormat('en', { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'Asia/Kolkata' })

function reason(course) {
  if (course.teaches.length) return 'Works toward the ' + course.teaches.map(skillName).join(' and ') + (course.teaches.length === 1 ? ' goal.' : ' goals.')
  if (course.supports.length) return 'A prerequisite on the path to ' + course.supports.map(skillName).join(', ') + '.'
  return 'The shortest available course you can start now. All prerequisites are satisfied.'
}

function SkillList({ skills, empty }) {
  return skills.length ? <ul className="skill-tags">{skills.map(skill =>
    <li key={skill.id}>{skillName(skill.slug)}</li>)}</ul> : <p className="ld-muted">{empty}</p>
}

function StudentDetail({ student, coach, refreshRoster }) {
  const [detail, setDetail] = useState(null)
  const [loadError, setLoadError] = useState('')
  const [version, setVersion] = useState(0)
  const [editing, setEditing] = useState(false)
  const [busy, setBusy] = useState(false)
  const [feedback, setFeedback] = useState(null)
  const [actionError, setActionError] = useState('')
  useEffect(() => {
    let active = true
    supabase.rpc('learning_dashboard', { p_student_id: student.id }).then(({ data, error }) => {
      if (!active) return
      setDetail(data)
      setLoadError(error?.message || (!data ? 'This student is no longer available.' : ''))
      setBusy(false)
    })
    return () => { active = false }
  }, [student.id, version])

  useEffect(() => {
    if (!feedback) return
    const timer = window.setTimeout(() => setFeedback(null), 5000)
    return () => window.clearTimeout(timer)
  }, [feedback])

  async function update(request, message) {
    if (busy) return
    setBusy(true)
    setActionError('')
    setFeedback(null)
    try {
      const { error } = await request
      if (error) throw error
      setFeedback({ message })
    } catch (error) {
      setActionError(error.message || 'Could not save your change. Try again.')
    } finally {
      setVersion(n => n + 1)
      refreshRoster()
    }
  }

  function toggleGoal(skill) {
    if (busy) return
    setDetail(current => ({ ...current, skills: current.skills.map(s => s.id === skill.id ? { ...s, goal: !s.goal } : s) }))
    const goals = supabase.from('student_goals')
    update(skill.goal
      ? goals.delete().eq('student_id', student.id).eq('skill_id', skill.id)
      : goals.insert({ student_id: student.id, skill_id: skill.id }),
    skillName(skill.slug) + (skill.goal ? ' removed from goals.' : ' added to goals.'))
  }

  if (loadError) return <div role="alert" className="ld-card"><p>{loadError}</p>
    <button className="ld-button" onClick={() => { setLoadError(''); setVersion(n => n + 1) }}>Retry</button></div>
  if (!detail) return <p role="status">Loading student progress…</p>
  const { skills, courses, next, active_days: days } = detail
  const goals = skills.filter(s => s.goal)
  const earned = skills.filter(s => s.earned)
  return <>
    <div className="ld-identity"><h2>{student.name}</h2><span>{courses.length} {courses.length === 1 ? 'course' : 'courses'} enrolled</span></div>
    <div className="ld-summary">
      <section className="ld-card">
        <div className="ld-row"><h3>Learning goals</h3>{!coach && <button className="ld-link" aria-expanded={editing}
          onClick={() => setEditing(!editing)}>{editing ? 'Done' : 'Edit goals'}</button>}</div>
        {editing ? <Select aria-label="Learning goals" className="goal-picker" classNamePrefix="goal-picker"
          isMulti isSearchable isClearable={false} isDisabled={busy || !skills.length} value={goals} options={skills}
          getOptionLabel={skill => skillName(skill.slug)} getOptionValue={skill => skill.id}
          placeholder={skills.length ? 'Search skills…' : 'No skills available yet'}
          noOptionsMessage={() => 'No matching skills'}
          onChange={(_values, change) => {
            const skill = change.option || change.removedValue
            if (skill) toggleGoal(skill)
          }} /> : <SkillList skills={goals} empty="No goals set yet." />}
      </section>
      <section className="ld-card"><h3>Earned skills</h3><SkillList skills={earned} empty="Reach 80% in a course to earn its skills." /></section>
      <section className="ld-card ld-activity"><h3>Active days</h3><p><strong>{days}</strong> of the last 7 days</p></section>
    </div>
    <div role="status" aria-atomic="true">
      {feedback && <div className="ld-toast">{feedback.message}
        <button type="button" aria-label="Dismiss notification" onClick={() => setFeedback(null)}>×</button>
      </div>}
    </div>
    {actionError && <p className="error" role="alert">{actionError}</p>}
    <div className="ld-work">
      <section className="ld-card ld-courses"><h3>{coach ? 'Student courses' : 'My courses'}</h3>
        {!courses.length && <p className="ld-muted">No courses yet. Enroll in the recommended course to get started.</p>}
        {courses.map(course => <article className="ld-course" key={course.course_id}>
          <div className="ld-row"><h4>{course.title}</h4><span className={'ld-status ' + course.status}>{states[course.status]}</span></div>
          <div className="ld-row ld-count"><span>{course.completed_lessons} of {course.total_lessons} lessons</span><strong>{course.percent_complete}%</strong></div>
          <progress aria-label={course.title + ' progress'} max={course.total_lessons} value={course.completed_lessons} />
          <div className="ld-row ld-course-foot"><small>{course.last_active_at ? 'Last active ' : 'Enrolled '}
            {dates.format(new Date(course.last_active_at || course.enrolled_at))}</small>
            {!coach && course.status !== 'completed' && <button className="ld-link" disabled={busy}
              onClick={() => update(supabase.rpc('record_lesson', { p_course_id: course.course_id, p_expected_lessons: course.completed_lessons }),
                'Recorded one lesson in ' + course.title + '.')}>Mark a lesson complete</button>}</div>
        </article>)}
      </section>
      <section className="ld-card ld-next"><h3>Recommended next</h3>
        {next ? <><h4>{next.title}</h4><p>{reason(next)}</p><small>{next.total_lessons} lessons</small>
          <button className="primary" disabled={busy} onClick={() => update(supabase.from('enrollments')
            .insert({ student_id: student.id, course_id: next.id }), 'Enrolled in ' + next.title + '.')}>
            {coach ? 'Enroll student' : 'Enroll'}</button></> : <p>No eligible courses to add right now.</p>}
      </section>
    </div>
  </>
}

export default function LearningDashboard({ access, logout, loggingOut, logoutError }) {
  const coach = access.role === 'coach'
  const [roster, setRoster] = useState(null)
  const [loadError, setLoadError] = useState('')
  const [revision, setRevision] = useState(0)
  const [chosen, setChosen] = useState('')
  const [riskOnly, setRiskOnly] = useState(false)
  useEffect(() => {
    let active = true
    supabase.from('learning_roster').select('id,name,at_risk_courses').order('name').order('id').then(({ data, error }) => {
      if (!active) return
      setRoster(data)
      setLoadError(error?.message || '')
    })
    return () => { active = false }
  }, [revision])
  const atRisk = roster?.filter(s => s.at_risk_courses > 0) || []
  const visible = riskOnly ? atRisk : roster || []
  const student = visible.find(s => s.id === chosen) || visible[0]
  const refresh = () => setRevision(n => n + 1)
  return <section className="learning-dashboard">
    <div className="ld-top"><div><p>{access.center}</p><h1>{coach ? 'Student overview' : 'My learning'}</h1></div>
      <button className="ld-button" disabled={loggingOut} onClick={logout}>Log out</button></div>
    {logoutError && <p className="error" role="alert">{logoutError}</p>}
    {loadError ? <div role="alert"><p>{loadError}</p><button className="ld-button" onClick={refresh}>Retry</button></div>
      : !roster ? <p role="status">Loading students…</p> : <>
        {coach && !!roster.length && <div className="ld-picker">
          <label>Student<select aria-label="Student" value={student?.id || ''} onChange={e => setChosen(e.target.value)} disabled={!visible.length}>
            {!visible.length && <option value="">No students at risk</option>}
            {visible.map(s => <option key={s.id} value={s.id}>{s.name}{s.at_risk_courses > 0 ? ' · At risk' : ''}</option>)}
          </select></label>
          <label className="ld-filter"><input type="checkbox" checked={riskOnly} onChange={e => setRiskOnly(e.target.checked)} />
            At risk only ({atRisk.length})</label>
        </div>}
        {student ? <StudentDetail key={student.id} student={student} coach={coach} refreshRoster={refresh} />
          : <p className="ld-card">{riskOnly ? 'No students have an at-risk course.' : 'No students assigned here yet.'}</p>}
      </>}
  </section>
}
