import React, { useMemo, useRef, useState } from 'react'
import ReactMarkdown from 'react-markdown'
import remarkGfm from 'remark-gfm'
import rehypeRaw from 'rehype-raw'
import rehypeSlug from 'rehype-slug'
import { Link } from 'react-router-dom'
import { Check, Copy, ExternalLink, FileCode2, Maximize2, X } from 'lucide-react'
import { useApp } from '../context/AppContext'
import type { KBNote } from '../types'
import { DomainBadge, StatusBadge, TypeBadge } from './Badges'

function resolvePosixRelative(fromFilePath: string, relativeHref: string): string {
  const cleanHref = relativeHref.split('#')[0].split('?')[0].trim()
  const baseParts = fromFilePath.split('/').slice(0, -1)
  for (const seg of cleanHref.split('/')) {
    if (!seg || seg === '.') continue
    if (seg === '..') baseParts.pop()
    else baseParts.push(seg)
  }
  return baseParts.join('/')
}

function InternalNoteLink({
  targetNote,
  hash,
  children,
}: {
  targetNote: KBNote
  hash: string
  children: React.ReactNode
}) {
  const [hovered, setHovered] = useState(false)
  const [pos, setPos] = useState<{ top: number; left: number }>({ top: 0, left: 0 })
  const timerRef = useRef<number | null>(null)
  const linkRef = useRef<HTMLAnchorElement | null>(null)

  const showPreview = () => {
    if (timerRef.current) window.clearTimeout(timerRef.current)
    timerRef.current = window.setTimeout(() => {
      if (linkRef.current) {
        const rect = linkRef.current.getBoundingClientRect()
        const left = Math.min(Math.max(16, rect.left), window.innerWidth - 356)
        const showAbove = rect.bottom + 210 > window.innerHeight
        const top = showAbove ? Math.max(12, rect.top - 185) : rect.bottom + 8
        setPos({ top, left })
        setHovered(true)
      }
    }, 180)
  }

  const hidePreview = () => {
    if (timerRef.current) window.clearTimeout(timerRef.current)
    timerRef.current = window.setTimeout(() => setHovered(false), 120)
  }

  const to = hash ? `${targetNote.routePath}#${hash}` : targetNote.routePath

  return (
    <span className="relative inline">
      <Link
        ref={linkRef}
        to={to}
        onMouseEnter={showPreview}
        onMouseLeave={hidePreview}
        className="text-blue-600 dark:text-blue-400 font-medium underline decoration-blue-400/40 underline-offset-3 hover:decoration-blue-500 transition-colors"
      >
        {children}
      </Link>
      {hovered && (
        <div
          style={{ position: 'fixed', top: pos.top, left: pos.left, zIndex: 80 }}
          onMouseEnter={() => {
            if (timerRef.current) window.clearTimeout(timerRef.current)
          }}
          onMouseLeave={hidePreview}
          className="w-[340px] rounded-xl border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-900 shadow-xl p-3.5 text-left pointer-events-auto"
        >
          <div className="flex items-center justify-between gap-2 mb-1.5">
            <TypeBadge type={targetNote.type} />
            <StatusBadge status={targetNote.status} />
          </div>
          <div className="font-semibold text-sm text-slate-900 dark:text-slate-100 mb-1 line-clamp-2">
            {targetNote.title}
          </div>
          {targetNote.summary && (
            <p className="text-xs text-slate-600 dark:text-slate-400 line-clamp-3 m-0 leading-relaxed">
              {targetNote.summary}
            </p>
          )}
          <div className="mt-2.5 pt-2 border-t border-slate-100 dark:border-slate-800 flex items-center justify-between text-[11px] text-slate-400">
            <DomainBadge domain={targetNote.domain} />
            <span>Updated {targetNote.updated}</span>
          </div>
        </div>
      )}
    </span>
  )
}

function CodeBlockPre({ children }: { children: React.ReactNode }) {
  const [copied, setCopied] = useState(false)
  const preRef = useRef<HTMLPreElement | null>(null)

  const onCopy = () => {
    const text = preRef.current?.innerText || ''
    navigator.clipboard.writeText(text)
    setCopied(true)
    setTimeout(() => setCopied(false), 1500)
  }

  return (
    <div className="relative group my-4">
      <button
        type="button"
        onClick={onCopy}
        title="Copy code"
        className="absolute right-2.5 top-2.5 opacity-0 group-hover:opacity-100 transition-opacity px-2 py-1 rounded-md text-xs font-medium bg-slate-800/90 hover:bg-slate-700 text-slate-200 border border-slate-700 flex items-center gap-1 cursor-pointer"
      >
        {copied ? <Check className="w-3.5 h-3.5 text-emerald-400" /> : <Copy className="w-3.5 h-3.5" />}
        <span>{copied ? 'Copied' : 'Copy'}</span>
      </button>
      <pre ref={preRef}>{children}</pre>
    </div>
  )
}

function escapeHtml(text: string): string {
  return text.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
}

/**
 * Owner-written sections that are still empty (only a template comment) render as
 * nothing, which looks like a rendering bug. Show a muted placeholder instead, using
 * the template's own prompt when there is one. UI only: the note file is unchanged.
 */
function markEmptySections(body: string): string {
  const lines = body.split('\n')
  const out: string[] = []
  let inFence = false
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i]
    if (/^\s*(```|~~~)/.test(line)) inFence = !inFence
    out.push(line)
    if (inFence || !/^#{2,4}\s+\S/.test(line)) continue

    let j = i + 1
    const comments: string[] = []
    let onlyComments = true
    while (j < lines.length && !/^#{1,6}\s+\S/.test(lines[j])) {
      const t = lines[j].trim()
      if (t) {
        const m = t.match(/^<!--\s*([\s\S]*?)\s*-->$/)
        if (m) comments.push(m[1])
        else {
          onlyComments = false
          break
        }
      }
      j++
    }
    // A heading directly followed by a deeper heading is a parent section, not empty.
    const next = lines[j] || ''
    const level = (line.match(/^#+/) || [''])[0].length
    const nextLevel = (next.match(/^#+/) || [''])[0].length
    if (onlyComments && !(nextLevel > level)) {
      const hint = comments.find((c) => !/^alt:/i.test(c))
      out.push('')
      out.push(
        `<div class="kb-empty-section">Chưa viết.${hint ? ` Gợi ý: ${escapeHtml(hint)}` : ' Tự đúc kết vào đây.'}</div>`
      )
      out.push('')
    }
  }
  return out.join('\n')
}

interface MarkdownViewProps {
  note: KBNote
  onOpenLabFile?: (kind: 'exercise' | 'solution') => void
}

export function MarkdownView({ note, onOpenLabFile }: MarkdownViewProps) {
  const { notesByPath, isChecklistChecked, toggleNoteChecklist } = useApp()
  const [zoomedImg, setZoomedImg] = useState<{ src: string; alt: string } | null>(null)
  const bodyWithPlaceholders = useMemo(() => markEmptySections(note.body), [note.body])

  // Reset running counter on every render so task-list checkboxes map 1:1 to checklists indices
  let checkboxCounter = 0

  return (
    <>
      <div className="kb-prose">
        <ReactMarkdown
          remarkPlugins={[remarkGfm]}
          rehypePlugins={[rehypeRaw, rehypeSlug]}
          components={{
            pre: ({ children }) => <CodeBlockPre>{children}</CodeBlockPre>,
            // Wide tables scroll inside their own box instead of widening the whole pane.
            table: ({ children }) => (
              <div className="kb-table-wrap" tabIndex={0} role="region" aria-label="Bảng">
                <table>{children}</table>
              </div>
            ),
            img: ({ src, alt }) => {
              let resolvedSrc = src || ''
              if (resolvedSrc && !resolvedSrc.startsWith('http') && !resolvedSrc.startsWith('data:')) {
                const posix = resolvePosixRelative(note.path, resolvedSrc)
                if (posix.startsWith('assets/')) {
                  resolvedSrc = `${import.meta.env.BASE_URL}${posix}`
                }
              }
              return (
                <span className="block my-5">
                  <span className="relative group block w-fit max-w-full mx-auto">
                    <img
                      src={resolvedSrc}
                      alt={alt || ''}
                      onClick={() => setZoomedImg({ src: resolvedSrc, alt: alt || '' })}
                      className="cursor-zoom-in transition-shadow hover:shadow-md"
                    />
                    <button
                      type="button"
                      onClick={() => setZoomedImg({ src: resolvedSrc, alt: alt || '' })}
                      aria-label="Phóng to hình"
                      className="opacity-0 group-hover:opacity-100 focus-visible:opacity-100 transition-opacity absolute top-3 right-3 p-1.5 rounded-lg bg-slate-900/75 text-white text-xs flex items-center gap-1 cursor-pointer"
                    >
                      <Maximize2 className="w-3.5 h-3.5" />
                    </button>
                  </span>
                  {alt && (
                    <span className="block text-center text-xs text-slate-500 dark:text-slate-400 mt-1.5">
                      {alt}
                    </span>
                  )}
                </span>
              )
            },
            input: (props) => {
              if (props.type === 'checkbox') {
                const idx = checkboxCounter++
                const defaultChecked = Boolean(props.checked)
                const checked = isChecklistChecked(note.path, idx, defaultChecked)
                return (
                  <input
                    type="checkbox"
                    checked={checked}
                    onChange={() => toggleNoteChecklist(note.path, idx, defaultChecked)}
                    className="mr-2.5 h-4 w-4 rounded border-slate-300 text-blue-600 focus:ring-blue-500 align-middle cursor-pointer"
                  />
                )
              }
              return <input {...props} />
            },
            a: ({ href, children }) => {
              const raw = href || ''
              if (raw.startsWith('http://') || raw.startsWith('https://')) {
                return (
                  <a
                    href={raw}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="inline-flex items-center gap-1 text-blue-600 dark:text-blue-400 underline decoration-blue-400/40 underline-offset-3 hover:decoration-blue-500"
                  >
                    <span>{children}</span>
                    <ExternalLink className="w-3 h-3 inline shrink-0" />
                  </a>
                )
              }
              if (raw.startsWith('#')) {
                return (
                  <a href={raw} className="text-blue-600 dark:text-blue-400 hover:underline">
                    {children}
                  </a>
                )
              }

              // Check lab file links inside lessons (e.g. lab/exercise.sql)
              if (onOpenLabFile && /lab\/exercise\./i.test(raw)) {
                return (
                  <button
                    type="button"
                    onClick={() => onOpenLabFile('exercise')}
                    className="inline-flex items-center gap-1 px-2 py-0.5 rounded-md text-xs font-medium bg-blue-50 text-blue-700 dark:bg-blue-950/60 dark:text-blue-300 border border-blue-200 dark:border-blue-800 hover:bg-blue-100 cursor-pointer"
                  >
                    <FileCode2 className="w-3.5 h-3.5" />
                    <span>{children}</span>
                  </button>
                )
              }
              if (onOpenLabFile && /lab\/solution\./i.test(raw)) {
                return (
                  <button
                    type="button"
                    onClick={() => onOpenLabFile('solution')}
                    className="inline-flex items-center gap-1 px-2 py-0.5 rounded-md text-xs font-medium bg-slate-100 text-slate-700 dark:bg-slate-800 dark:text-slate-300 border border-slate-200 dark:border-slate-700 hover:bg-slate-200 cursor-pointer"
                  >
                    <FileCode2 className="w-3.5 h-3.5" />
                    <span>{children}</span>
                  </button>
                )
              }

              const hashPart = raw.includes('#') ? raw.split('#')[1] : ''
              const targetRel = resolvePosixRelative(note.path, raw)
              const targetNote = notesByPath[targetRel]
              if (targetNote) {
                return (
                  <InternalNoteLink targetNote={targetNote} hash={hashPart}>
                    {children}
                  </InternalNoteLink>
                )
              }

              return <span className="text-slate-600 dark:text-slate-400">{children}</span>
            },
          }}
        >
          {bodyWithPlaceholders}
        </ReactMarkdown>
      </div>

      {zoomedImg && (
        <div
          onClick={() => setZoomedImg(null)}
          className="fixed inset-0 z-90 bg-slate-950/80 backdrop-blur-xs flex items-center justify-center p-6 cursor-zoom-out"
        >
          <div className="relative max-w-5xl max-h-[90vh] bg-white rounded-xl p-3 shadow-2xl overflow-auto">
            <button
              type="button"
              onClick={() => setZoomedImg(null)}
              className="absolute top-3 right-3 p-1.5 rounded-full bg-slate-900/80 text-white hover:bg-slate-900 cursor-pointer"
            >
              <X className="w-4 h-4" />
            </button>
            <img src={zoomedImg.src} alt={zoomedImg.alt} className="max-h-[82vh] w-auto mx-auto" />
            {zoomedImg.alt && <p className="text-center text-xs text-slate-600 mt-2 mb-0">{zoomedImg.alt}</p>}
          </div>
        </div>
      )}
    </>
  )
}
