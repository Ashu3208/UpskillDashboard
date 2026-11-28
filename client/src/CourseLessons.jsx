import { useEffect, useRef, useState } from 'react'
import Markdown from 'react-markdown'
import { supabase } from './supabase'
import './CourseLessons.css'

function LessonEditor({ courseId, position, lesson, onSaved }) {
  const [title, setTitle] = useState(lesson?.title || '')
  const [minutes, setMinutes] = useState(lesson?.duration_minutes ?? '')
  const [body, setBody] = useState(lesson?.body || '')
  const [preview, setPreview] = useState(false)
  const [busy, setBusy] = useState(false)
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  async function save(event) {
    event.preventDefault()
    if (busy) return
    setBusy(true)
    setError('')
    setMessage('')
    try {
      const { data, error } = await supabase.rpc('admin_save_lesson', { p_course: courseId, p_position: position,
        p_title: title.trim(), p_minutes: minutes === '' ? null : Number(minutes), p_body: body.trim(), p_revision: lesson?.revision ?? 0 })
      if (error) throw error
      onSaved(data)
      setMessage('Lesson saved.')
    } catch (err) {
      setError(err.message || 'Could not save this lesson.')
    } finally { setBusy(false) }
  }
  return <form className="lesson-form" onSubmit={save} onChange={() => setMessage('')}>
    <fieldset disabled={busy}>
      <label>Lesson name<input value={title} placeholder={'Lesson ' + position} onChange={e => setTitle(e.target.value)} /></label>
      <label>Duration (minutes)<input type="number" min="1" max="2147483647" value={minutes} onChange={e => setMinutes(e.target.value)} /></label>
      <label>Lesson content<textarea rows="10" value={body} placeholder="Write the lesson in Markdown…" onChange={e => setBody(e.target.value)} /></label>
    </fieldset>
    {preview && <div className="lesson-prose"><Markdown>{body.trim() || 'This lesson is yet to be added.'}</Markdown></div>}
    {error && <p role="alert" className="error">{error}</p>}
    {message && <p role="status">{message}</p>}
    <div className="lesson-actions"><button type="button" className="lesson-secondary" aria-expanded={preview} onClick={() => setPreview(!preview)}>{preview ? 'Hide preview' : 'Preview'}</button>
      <button className="primary" disabled={busy}>{busy ? 'Saving…' : 'Save lesson'}</button></div>
  </form>
}

function LessonOutline({ positions, lessons, completed, position, editing, busy, select, courseTitle, coachStudent, backHref }) {
  const [expanded, setExpanded] = useState(false)
  const list = useRef(null)
  useEffect(() => {
    const box = list.current
    const selected = box.querySelector('[aria-current="step"]')
    if (!selected) return
    const row = selected.getBoundingClientRect()
    const bounds = box.getBoundingClientRect()
    if (row.bottom > bounds.bottom) box.scrollTop += row.bottom - bounds.bottom
    else if (row.top < bounds.top) box.scrollTop += row.top - bounds.top
  }, [position, expanded])
  return <nav className="lesson-outline" aria-label="Course lessons">
    {backHref && <a className="reader-back" href={backHref}>← {coachStudent ? coachStudent.name : 'My courses'}</a>}
    {courseTitle && <h2>{courseTitle}</h2>}
    {editing && <h3>Course content</h3>}
    <p>{editing ? [...lessons.values()].filter(l => l.body.trim()).length + ' of ' + positions.length + ' written'
      : completed.size + ' of ' + positions.length + ' completed'}</p>
    {!editing && <>
      <progress aria-label="Course completion" value={completed.size} max={positions.length} />
      <button className="outline-toggle" type="button" aria-expanded={expanded} aria-controls="reader-lessons"
        onClick={() => setExpanded(value => !value)}>Course content <span aria-hidden="true">{expanded ? '−' : '+'}</span></button>
      <h3 className="outline-label">Course content</h3>
    </>}
    <ol ref={list} id={editing ? undefined : 'reader-lessons'} data-expanded={expanded}>{positions.map(n => <li key={n}>
      <button type="button" aria-current={n === position ? 'step' : undefined} disabled={busy} onClick={() => { select(n); setExpanded(false) }}>
        <span>{lessons.get(n)?.title || 'Lesson ' + n}</span>
        {!editing && completed.has(n) && <span aria-label="Completed">✓</span>}
      </button>
    </li>)}</ol>
  </nav>
}

export default function CourseLessons({ courseId, courseTitle, coachStudent, backHref, editing = false, onProgress }) {
  const studentId = coachStudent?.id
  const heading = useRef(null)
  const [outline, setOutline] = useState(null)
  const [selected, setSelected] = useState(null)
  const [revision, setRevision] = useState(0)
  const [loadError, setLoadError] = useState('')
  const [actionError, setActionError] = useState('')
  const [busy, setBusy] = useState(false)
  useEffect(() => {
    let active = true
    const args = { p_course: courseId }
    if (studentId) args.p_student = studentId
    supabase.rpc('course_reader', args).then(({ data, error }) => {
      if (!active) return
      setLoadError(error?.message || (!data ? 'Course unavailable.' : ''))
      setOutline(data)
    })
    return () => { active = false }
  }, [courseId, studentId, revision])
  useEffect(() => {
    if (selected !== null && !editing) {
      heading.current?.focus({ preventScroll: true })
      heading.current?.scrollIntoView({ block: 'nearest' })
    }
  }, [selected, editing])
  if (loadError) return <div role="alert">{backHref && <a href={backHref}>← Back to courses</a>}<p>{loadError}</p><button className="lesson-secondary" onClick={() => { setLoadError(''); setRevision(n => n + 1) }}>Retry</button></div>
  if (!outline) return <p role="status">Loading lessons…</p>
  const completed = new Set(outline.completed)
  const lessons = new Map(outline.lessons.map(l => [l.position, l]))
  const positions = Array.from({ length: outline.total }, (_, i) => i + 1)
  const position = selected ?? (editing ? 1 : positions.find(n => !completed.has(n)) ?? 1)
  const lesson = lessons.get(position)
  const title = lesson?.title || 'Lesson ' + position
  const isComplete = completed.has(position)
  const canChange = !coachStudent && (isComplete || Boolean(lesson?.body.trim()))
  async function saveCompletion() {
    if (busy || !canChange) return
    setBusy(true)
    setActionError('')
    try {
      const { error } = await supabase.rpc(isComplete ? 'reopen_course_lesson' : 'complete_course_lesson', { p_course: courseId, p_position: position })
      if (error) throw error
      setSelected(position)
      setOutline(current => {
        const updated = new Set(current.completed)
        if (isComplete) updated.delete(position)
        else updated.add(position)
        return { ...current, completed: [...updated] }
      })
      setRevision(n => n + 1)
      onProgress()
    } catch (err) {
      setActionError(err.message || 'Could not record completion. Try again.')
    } finally { setBusy(false) }
  }
  function nextLesson() {
    if (position === outline.total) {
      window.location.hash = backHref
      return
    }
    setSelected(position + 1)
    setActionError('')
  }
  const Heading = editing ? 'h3' : 'h1'
  return <div className={editing ? 'lesson-layout' : 'course-workspace'}>
    <LessonOutline positions={positions} lessons={lessons} completed={completed} position={position}
      editing={editing} busy={busy} courseTitle={courseTitle} backHref={backHref} coachStudent={coachStudent} select={n => { setSelected(n); setActionError('') }} />
    <section className="lesson-page" aria-label={editing ? 'Lesson editor' : 'Lesson reader'}>
      <small>Lesson {position} of {outline.total}{lesson?.duration_minutes ? ' · ' + lesson.duration_minutes + ' min' : ''}</small>
      <Heading ref={heading} tabIndex={-1}>{title}</Heading>
      {editing ? <LessonEditor key={position} courseId={courseId} position={position} lesson={lesson}
        onSaved={saved => setOutline(current => ({ ...current, lessons: [...current.lessons.filter(l => l.position !== saved.position), saved] }))} />
        : <>
          <div className="lesson-prose"><Markdown>{lesson?.body.trim() || 'This lesson is yet to be added.'}</Markdown></div>
          {actionError && <p role="alert" className="error">{actionError}</p>}
          <div className="lesson-actions reader-actions">
            {canChange && <button type="button" className={isComplete ? 'lesson-secondary' : 'primary'}
              disabled={busy} onClick={saveCompletion}>
              {busy ? 'Saving…' : isComplete ? 'Mark incomplete' : 'Mark complete'}
            </button>}
            <button type="button" className={isComplete || !canChange ? 'primary' : 'lesson-secondary'}
              disabled={busy} onClick={nextLesson}>
              {position < outline.total ? 'Next lesson →' : coachStudent ? 'Back to student' : 'Back to my courses'}
            </button>
          </div>
        </>}
    </section>
  </div>
}
