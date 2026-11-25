import { useEffect, useState } from 'react'
import type { NoteHeading } from '../types'

/** Sticky table of contents that highlights the section being read. */
export function NoteToc({ headings }: { headings: NoteHeading[] }) {
  const [activeSlug, setActiveSlug] = useState<string | null>(headings[0]?.slug ?? null)

  useEffect(() => {
    let frame = 0
    const update = () => {
      frame = 0
      let current: string | null = headings[0]?.slug ?? null
      for (const h of headings) {
        const el = document.getElementById(h.slug)
        if (!el) continue
        if (el.getBoundingClientRect().top <= 140) current = h.slug
        else break
      }
      setActiveSlug(current)
    }
    const onScroll = () => {
      if (!frame) frame = window.requestAnimationFrame(update)
    }
    update()
    // Capture phase: the page scrolls inside <main>, not the window.
    window.addEventListener('scroll', onScroll, true)
    return () => {
      window.removeEventListener('scroll', onScroll, true)
      if (frame) window.cancelAnimationFrame(frame)
    }
  }, [headings])

  return (
    <aside aria-label="Mục lục" className="hidden xl:block w-60 shrink-0 sticky top-6 space-y-3">
      <div className="text-xs font-extrabold uppercase tracking-wider text-[var(--text-muted)]">Mục lục</div>
      <nav className="space-y-0.5 border-l-2 border-[var(--border-subtle)] max-h-[calc(100vh-7rem)] overflow-y-auto">
        {headings.map((h) => {
          const active = h.slug === activeSlug
          return (
            <a
              key={h.slug}
              href={`#${h.slug}`}
              aria-current={active ? 'location' : undefined}
              onClick={(e) => {
                const el = document.getElementById(h.slug)
                if (!el) return
                e.preventDefault()
                el.scrollIntoView({ behavior: 'smooth', block: 'start' })
                window.history.replaceState(null, '', `#${h.slug}`)
              }}
              className={`block -ml-0.5 border-l-2 py-1 leading-snug transition-colors ${
                h.level === 3 ? 'pl-6 text-xs' : 'pl-3.5 text-[13px] font-semibold'
              } ${
                active
                  ? 'border-[var(--vk-cobalt)] text-[var(--vk-cobalt)] font-bold'
                  : 'border-transparent text-[var(--text-muted)] hover:text-[var(--text-primary)]'
              }`}
            >
              {h.text}
            </a>
          )
        })}
      </nav>
    </aside>
  )
}
