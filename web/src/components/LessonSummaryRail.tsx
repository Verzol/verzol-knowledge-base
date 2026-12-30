import React, { useMemo } from 'react'
import ReactMarkdown from 'react-markdown'
import remarkGfm from 'remark-gfm'
import { Link } from 'react-router-dom'
import { BookmarkCheck, ListChecks, ListTree } from 'lucide-react'
import type { KBNote, LessonQuiz } from '../types'
import { VerzolQuizBoltIcon } from './VerzolIcons'

interface Props {
  note: KBNote
  quiz?: LessonQuiz | null
  hubNote?: KBNote | null
  onOpenQuiz?: () => void
}

function extractSection(body: string, headingTitle: string): string {
  const lines = body.split(/\r?\n/)
  const out: string[] = []
  let inside = false
  for (const line of lines) {
    if (line.startsWith('## ')) {
      const title = line.slice(3).trim().toLowerCase()
      if (inside) break
      if (title === headingTitle.toLowerCase()) {
        inside = true
        continue
      }
    } else if (inside) {
      out.push(line)
    }
  }
  return out.join('\n').trim()
}

export function LessonSummaryRail({ note, quiz, hubNote, onOpenQuiz }: Props) {
  const summaryMd = useMemo(() => extractSection(note.body, 'Tóm tắt'), [note.body])
  const goalsMd = useMemo(() => extractSection(note.body, 'Mục tiêu bài học'), [note.body])
  const keyTakeaways = summaryMd || goalsMd
  const takeawaysLabel = summaryMd ? 'Tóm tắt ý chính' : 'Mục tiêu bài học'

  return (
    <aside
      aria-label="Tóm tắt và mục lục"
      className="hidden lg:flex lg:w-[340px] xl:w-[390px] shrink-0 h-full flex-col border-l border-[var(--border-subtle)] bg-[var(--bg-subtle)]/35 overflow-y-auto px-5 py-6 space-y-6"
    >
      {/* Key Takeaways Card */}
      {keyTakeaways && (
        <section className="p-4 rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] space-y-3">
          <div className="flex items-center gap-2 text-xs font-extrabold uppercase tracking-wider text-[#1e4db7] dark:text-blue-400">
            <BookmarkCheck className="w-4 h-4 shrink-0" />
            <span>{takeawaysLabel}</span>
          </div>
          <div className="kb-prose text-[13.5px] leading-relaxed">
            <ReactMarkdown remarkPlugins={[remarkGfm]}>{keyTakeaways}</ReactMarkdown>
          </div>
        </section>
      )}

      {/* Table of Contents */}
      {note.headings.length > 0 && (
        <section className="space-y-2.5">
          <div className="flex items-center gap-2 text-xs font-extrabold uppercase tracking-wider text-[var(--text-muted)]">
            <ListTree className="w-4 h-4 shrink-0" />
            <span>Mục lục bài học</span>
          </div>
          <nav className="space-y-0.5 border-l-2 border-[var(--border-subtle)]">
            {note.headings.map((h) => (
              <a
                key={h.slug}
                href={`#${h.slug}`}
                onClick={(e) => {
                  const el = document.getElementById(h.slug)
                  if (!el) return
                  e.preventDefault()
                  el.scrollIntoView({ behavior: 'smooth', block: 'start' })
                  window.history.replaceState(null, '', `#${h.slug}`)
                }}
                className={`block -ml-0.5 border-l-2 border-transparent hover:border-[var(--vk-cobalt)] py-1 leading-snug text-[var(--text-muted)] hover:text-[var(--text-primary)] transition-colors ${
                  h.level === 3 ? 'pl-5 text-xs' : 'pl-3 text-[13px] font-semibold'
                }`}
              >
                {h.text}
              </a>
            ))}
          </nav>
        </section>
      )}

      {/* Quick Actions: Quiz & Hub Note */}
      {(quiz || hubNote) && (
        <section className="p-4 rounded-2xl border border-[#cde3fa] dark:border-blue-900/60 bg-[#eaf5ff]/55 dark:bg-blue-950/25 space-y-3">
          <div className="text-xs font-extrabold uppercase tracking-wider text-[var(--text-muted)]">
            Kiểm tra & Đúc kết
          </div>
          <div className="flex flex-col gap-2">
            {quiz && onOpenQuiz && (
              <button
                type="button"
                onClick={onOpenQuiz}
                className="w-full px-3.5 py-2 rounded-xl text-xs font-extrabold vk-btn-primary flex items-center justify-center gap-1.5 cursor-pointer"
              >
                <VerzolQuizBoltIcon className="w-4 h-4" />
                <span>Làm Quiz kiểm tra ({quiz.questions.length} câu)</span>
              </button>
            )}
            {hubNote && (
              <Link
                to={hubNote.routePath}
                className="w-full px-3.5 py-2 rounded-xl text-xs font-bold border border-[var(--border-subtle)] bg-[var(--bg-surface)] hover:border-[#1e4db7] text-[var(--text-primary)] flex items-center justify-center gap-1.5 transition-colors"
              >
                <ListChecks className="w-4 h-4 text-[#1e4db7] dark:text-blue-400" />
                <span>Mở Hub Note để tự đúc kết</span>
              </Link>
            )}
          </div>
        </section>
      )}
    </aside>
  )
}
