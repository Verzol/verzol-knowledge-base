import React from 'react'
import { Link, useLocation } from 'react-router-dom'
import {
  ArrowDownLeft,
  ArrowUpRight,
  ExternalLink,
  Languages,
} from 'lucide-react'
import { useApp } from '../context/AppContext'
import { ConfidenceBadge, DomainBadge, StatusBadge, TypeBadge, typeLabel } from '../components/Badges'
import { MarkdownView } from '../components/MarkdownView'
import {
  VerzolBookmarkIcon,
  VerzolCheckBadgeIcon,
  VerzolGradCapIcon,
} from '../components/VerzolIcons'

export function NoteReaderPage() {
  const location = useLocation()
  const { notesByPath, progress, toggleBookmark, isChecklistChecked } = useApp()

  const rawRel = location.pathname.replace(/^\/note\//, '').replace(/\/$/, '')
  const notePath = `${rawRel}.md`
  const note = notesByPath[notePath]

  if (!note) {
    return (
      <div className="max-w-3xl mx-auto px-6 py-16 text-center space-y-3">
        <h1 className="text-2xl font-extrabold">Không tìm thấy ghi chú</h1>
        <p className="text-sm text-[var(--text-muted)]">Không tìm thấy <code>{notePath}</code>.</p>
        <Link to="/" className="inline-block text-sm font-bold text-[#1e4db7] hover:underline">
          ← Về Tổng quan
        </Link>
      </div>
    )
  }

  const pairedNote = note.translationPath ? notesByPath[note.translationPath] : null
  const isBookmarked = Boolean(progress.bookmarks[note.path])

  const relatedNotes = note.relatedPaths.map((p) => notesByPath[p]).filter(Boolean)
  const backlinkNotes = note.backlinkPaths
    .filter((p) => !note.relatedPaths.includes(p))
    .map((p) => notesByPath[p])
    .filter(Boolean)

  const linkedLessons = relatedNotes.filter((n) => n.type === 'lesson')

  const totalQuestions = note.checklists.length
  const checkedQuestions = note.checklists.filter((c) =>
    isChecklistChecked(note.path, c.index, c.checkedInFile)
  ).length
  const checklistPct = totalQuestions > 0 ? Math.round((checkedQuestions / totalQuestions) * 100) : 0

  return (
    <div className="w-full max-w-[1560px] mx-auto px-5 md:px-8 py-6 pb-20 flex items-start justify-between gap-8">
      {/* Main Detailed Article Column */}
      <article className="min-w-0 flex-1 max-w-4xl space-y-6">
        {/* Clean Breadcrumb & Actions */}
        <div className="flex items-center justify-between gap-3 flex-wrap">
          <div className="flex items-center gap-2 text-sm font-medium text-[var(--text-muted)]">
            <Link to={`/section/${note.type}`} className="hover:text-[#1e4db7] dark:hover:text-blue-400">
              {typeLabel(note.type)}
            </Link>
            <span>/</span>
            <span className="font-mono text-xs truncate max-w-[260px]">{note.slug}</span>
          </div>

          <div className="flex items-center gap-2">
            {pairedNote && (
              <Link
                to={pairedNote.routePath}
                className="px-3 py-1.5 rounded-xl text-xs font-bold bg-purple-50 text-purple-700 border border-purple-200 dark:bg-purple-950/50 dark:text-purple-300 dark:border-purple-800 hover:bg-purple-100 flex items-center gap-1.5"
              >
                <Languages className="w-4 h-4" />
                <span>{pairedNote.lang === 'en' ? 'English' : 'Tiếng Việt'}</span>
              </Link>
            )}

            <button
              type="button"
              onClick={() => toggleBookmark(note.path)}
              className={`px-3 py-1.5 rounded-xl text-xs font-bold border flex items-center gap-1.5 cursor-pointer transition-colors ${
                isBookmarked
                  ? 'bg-amber-50 text-amber-700 border-amber-300 dark:bg-amber-950/60 dark:text-amber-300 dark:border-amber-800'
                  : 'bg-[var(--bg-surface)] text-[var(--text-secondary)] border-[var(--border-subtle)] hover:bg-[var(--bg-subtle)]'
              }`}
            >
              <VerzolBookmarkIcon active={isBookmarked} className="w-4.5 h-4.5" />
              <span>{isBookmarked ? 'Đã ghim' : 'Ghim'}</span>
            </button>
          </div>
        </div>

        {/* Bold Editorial Title & Metadata */}
        <header className="space-y-3.5 pb-6 border-b border-[var(--border-subtle)]">
          <h1 className="text-3xl md:text-[34px] font-extrabold leading-tight tracking-tight m-0">
            {note.title}
          </h1>

          <div className="flex items-center gap-2 flex-wrap">
            <TypeBadge type={note.type} />
            <DomainBadge domain={note.domain} />
            <StatusBadge status={note.status} />
            <ConfidenceBadge confidence={note.confidence} />
            <span className="text-xs text-[var(--text-muted)] font-mono ml-1">
              {note.updated}
            </span>
          </div>

          {note.tags.length > 0 && (
            <div className="flex items-center gap-2 flex-wrap pt-1">
              {note.tags.map((t) => (
                <span
                  key={t}
                  className="px-2.5 py-0.5 rounded-lg text-xs font-medium bg-[var(--bg-subtle)] text-[var(--text-muted)]"
                >
                  #{t}
                </span>
              ))}
            </div>
          )}
        </header>

        {/* Hub-Note Interactive Study Banner */}
        {(totalQuestions > 0 || linkedLessons.length > 0) && (
          <div className="vk-card p-5 bg-[#eaf5ff]/60 dark:bg-blue-950/20 border-[#cde3fa] dark:border-blue-900/60 space-y-3.5">
            {totalQuestions > 0 && (
              <div className="space-y-2">
                <div className="flex items-center justify-between text-sm">
                  <span className="font-bold flex items-center gap-2">
                    <VerzolCheckBadgeIcon className="w-5 h-5" />
                    Tiến độ đúc kết
                  </span>
                  <span className="font-extrabold text-[#1e4db7] dark:text-blue-300">
                    {checkedQuestions} / {totalQuestions} ({checklistPct}%)
                  </span>
                </div>
                <div className="h-2.5 rounded-full bg-blue-100 dark:bg-slate-800 overflow-hidden">
                  <div className="h-full bg-[#1e4db7] rounded-full transition-all duration-500" style={{ width: `${checklistPct}%` }} />
                </div>
              </div>
            )}

            {linkedLessons.length > 0 && (
              <div className="flex items-center gap-2.5 flex-wrap pt-1">
                <span className="text-sm font-semibold text-[var(--text-secondary)] flex items-center gap-1.5">
                  <VerzolGradCapIcon className="w-5 h-5" /> Thực hành:
                </span>
                {linkedLessons.map((les) => (
                  <Link
                    key={les.path}
                    to={les.routePath}
                    className="px-3.5 py-1.5 rounded-xl text-xs vk-btn-primary"
                  >
                    {les.title} →
                  </Link>
                ))}
              </div>
            )}
          </div>
        )}

        {/* Full Detailed Markdown Content */}
        <MarkdownView note={note} />

        {/* Sources */}
        {note.sources.length > 0 && (
          <section className="pt-6 border-t border-[var(--border-subtle)] space-y-2.5">
            <h3 className="text-xs font-extrabold uppercase tracking-wider text-[var(--text-muted)] m-0">
              Nguồn ({note.sources.length})
            </h3>
            <ul className="space-y-1.5 m-0 pl-4 text-sm text-[var(--text-secondary)] list-disc">
              {note.sources.map((src, i) => {
                const urlMatch = src.match(/(https?:\/\/\S+)/)
                return (
                  <li key={i}>
                    {urlMatch ? (
                      <>
                        {src.replace(urlMatch[1], '').replace(/:\s*$/, '')}
                        {src.replace(urlMatch[1], '').trim() ? ': ' : ''}
                        <a
                          href={urlMatch[1]}
                          target="_blank"
                          rel="noopener noreferrer"
                          className="text-[#1e4db7] dark:text-blue-400 hover:underline inline-flex items-center gap-1 break-all"
                        >
                          <span>{urlMatch[1]}</span>
                          <ExternalLink className="w-3.5 h-3.5 shrink-0" />
                        </a>
                      </>
                    ) : (
                      src
                    )}
                  </li>
                )
              })}
            </ul>
          </section>
        )}

        {/* Bidirectional Connections Footer */}
        {(relatedNotes.length > 0 || backlinkNotes.length > 0) && (
          <section className="pt-6 border-t border-[var(--border-subtle)] grid grid-cols-1 md:grid-cols-2 gap-4">
            {relatedNotes.length > 0 && (
              <div className="vk-card p-4 space-y-2.5">
                <div className="text-sm font-bold flex items-center gap-1.5">
                  <ArrowUpRight className="w-4 h-4 text-[#1e4db7]" />
                  <span>Liên kết tới ({relatedNotes.length})</span>
                </div>
                <div className="space-y-1">
                  {relatedNotes.map((rn) => (
                    <Link
                      key={rn.path}
                      to={rn.routePath}
                      className="flex items-center justify-between gap-2 p-2 rounded-xl hover:bg-[var(--bg-subtle)] text-sm"
                    >
                      <span className="font-semibold truncate">{rn.title}</span>
                      <TypeBadge type={rn.type} />
                    </Link>
                  ))}
                </div>
              </div>
            )}

            {backlinkNotes.length > 0 && (
              <div className="vk-card p-4 space-y-2.5">
                <div className="text-sm font-bold flex items-center gap-1.5">
                  <ArrowDownLeft className="w-4 h-4 text-emerald-500" />
                  <span>Được dẫn từ ({backlinkNotes.length})</span>
                </div>
                <div className="space-y-1">
                  {backlinkNotes.map((bn) => (
                    <Link
                      key={bn.path}
                      to={bn.routePath}
                      className="flex items-center justify-between gap-2 p-2 rounded-xl hover:bg-[var(--bg-subtle)] text-sm"
                    >
                      <span className="font-semibold truncate">{bn.title}</span>
                      <TypeBadge type={bn.type} />
                    </Link>
                  ))}
                </div>
              </div>
            )}
          </section>
        )}
      </article>

      {/* Sticky Right-Hand Table of Contents */}
      {note.headings.length > 1 && (
        <aside className="hidden xl:block w-60 shrink-0 sticky top-8 space-y-3">
          <div className="text-xs font-extrabold uppercase tracking-wider text-[var(--text-muted)]">
            Mục lục
          </div>
          <nav className="space-y-1.5 border-l-2 border-[var(--border-subtle)] pl-3.5">
            {note.headings.map((h) => (
              <a
                key={h.slug}
                href={`#${h.slug}`}
                className={`block text-[13px] text-[var(--text-muted)] hover:text-[#1e4db7] dark:hover:text-blue-400 leading-snug py-0.5 ${
                  h.level === 3 ? 'pl-3 text-xs' : 'font-semibold'
                }`}
              >
                {h.text}
              </a>
            ))}
          </nav>
        </aside>
      )}
    </div>
  )
}
