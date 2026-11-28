import { useEffect, useState } from 'react'
import { supabase } from './supabase'
import CoachRoster from './CoachRoster'
import StudentDetail from './StudentDetail'
import './LearningDashboard.css'

export default function LearningDashboard({ access, logoutError }) {
  const coach = access.role === 'coach'
  const [path, setPath] = useState(() => window.location.hash.slice(1))
  useEffect(() => {
    function navigate() {
      setPath(window.location.hash.slice(1))
      window.scrollTo(0, 0)
    }
    window.addEventListener('hashchange', navigate)
    return () => window.removeEventListener('hashchange', navigate)
  }, [])
  const studentPath = coach && path.match(/^\/students\/([^/]+)(?:\/courses\/([^/]+))?$/)
  const courseId = coach ? studentPath?.[2] : path.match(/^\/courses\/([^/]+)$/)?.[1]
  const [roster, setRoster] = useState(null)
  const [loadError, setLoadError] = useState('')
  const [revision, setRevision] = useState(0)
  useEffect(() => {
    let active = true
    const columns = coach ? 'id,name,at_risk_courses,enrolled_courses,unfinished_courses,last_active_at,active_days,review_course' : 'id,name'
    supabase.from('learning_roster').select(columns).order('name').order('id').then(({ data, error }) => {
      if (!active) return
      setRoster(data)
      setLoadError(error?.message || '')
    })
    return () => { active = false }
  }, [coach, revision])
  const refresh = () => setRevision(n => n + 1)
  return <section className={coach ? 'learning-dashboard coach-dashboard' : 'learning-dashboard'}>
    {logoutError && <p className="error" role="alert">{logoutError}</p>}
    {loadError ? <div role="alert"><p>{loadError}</p><button className="ld-button" onClick={refresh}>Retry</button></div>
      : !roster ? <p role="status">Loading students…</p>
      : coach ? <CoachRoster students={roster} refresh={refresh} studentId={studentPath?.[1]} courseId={courseId} />
      : roster.length ? <StudentDetail key={roster[0].id} student={roster[0]} courseId={courseId} refreshRoster={refresh} />
      : <p className="ld-card">No student assigned here yet.</p>}
  </section>
}
