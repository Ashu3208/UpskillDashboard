import { useEffect, useState } from 'react'

export default function ScrollControls({ target, label, controlsId }) {
  const [edges, setEdges] = useState({ left: false, right: false })

  useEffect(() => {
    const element = target.current
    function measure() {
      const left = element.scrollLeft > 1
      const right = element.scrollLeft + element.clientWidth < element.scrollWidth - 1
      setEdges(prev => prev.left === left && prev.right === right ? prev : { left, right })
    }

    const observer = new ResizeObserver(measure)
    observer.observe(element)
    for (const child of element.children) observer.observe(child)
    element.addEventListener('scroll', measure, { passive: true })
    measure()
    return () => {
      observer.disconnect()
      element.removeEventListener('scroll', measure)
    }
  }, [target])

  if (!edges.left && !edges.right) return null
  function scroll(direction) {
    const element = target.current
    element.scrollBy({ left: direction * element.clientWidth * 0.8 })
  }
  return <div className="directory-scroll-controls">
    <button type="button" aria-label={'Scroll ' + label + ' left'} aria-controls={controlsId}
      disabled={!edges.left} onClick={() => scroll(-1)}>‹</button>
    <button type="button" aria-label={'Scroll ' + label + ' right'} aria-controls={controlsId}
      disabled={!edges.right} onClick={() => scroll(1)}>›</button>
  </div>
}
