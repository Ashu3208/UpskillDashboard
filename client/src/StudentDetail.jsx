import { useEffect, useState } from 'react'
import Select from 'react-select'
import CourseLessons from './CourseLessons'
import { supabase } from './supabase'
import { skillName } from './skillName'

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

export default function StudentDetail({ student, coach, courseId, refreshRoster }) {
  const studentPath = coach ? '/students/' + student.id : ''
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
  const reading = courses.find(c => c.course_id === courseId)
  if (courseId && !reading) return <div className="ld-card"><p>Course unavailable for this learner.</p>
    <a href={'#' + (studentPath || '/')}>Back to courses</a></div>
  if (reading) return <CourseLessons key={reading.course_id} courseId={reading.course_id}
    courseTitle={reading.title} coachStudent={coach ? student : null}
    backHref={'#' + (studentPath || '/')} onProgress={() => {
      setVersion(n => n + 1)
      refreshRoster()
    }} />
  const goals = skills.filter(s => s.goal)
  const earned = skills.filter(s => s.earned)
  return <>
    <div className="ld-identity"><h1>{student.name}</h1></div>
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
      <section className="ld-card ld-courses">
        <div className="course-list-heading"><h3>{coach ? 'Student courses' : 'My courses'}</h3>
          <span>{courses.length} enrolled</span></div>
        {!courses.length && <p className="ld-muted">No courses yet. Enroll in the recommended course to get started.</p>}
        {courses.map(course => <article className="ld-course" key={course.course_id}>
          <div className="ld-row"><h4><a className="ld-open-course"
            href={'#' + studentPath + '/courses/' + course.course_id}>{course.title}</a></h4><span className={'ld-status ' + course.status}>{states[course.status]}</span></div>
          <div className="ld-row ld-count"><span>{course.completed_lessons} of {course.total_lessons} lessons</span><strong>{course.percent_complete}%</strong></div>
          <progress aria-label={course.title + ' progress'} max={course.total_lessons} value={course.completed_lessons} />
          {coach && <div className="ld-row ld-course-foot"><small>{course.last_active_at ? 'Last active ' : 'Enrolled '}
            {dates.format(new Date(course.last_active_at || course.enrolled_at))}</small></div>}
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
