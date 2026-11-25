import React, { useMemo, useState } from 'react'
import { Link, useParams, useSearchParams } from 'react-router-dom'
import { LayoutGrid, List } from 'lucide-react'
import { useApp } from '../context/AppContext'
import type { Domain, NoteStatus, NoteType } from '../types'
import { DomainBadge, StatusBadge, typeLabel } from '../components/Badges'
import { Select } from '../components/ui/Select'
import { DOMAINS, STATUSES, countBy } from '../lib/taxonomy'
import {
  VerzolBriefcaseTieIcon,
  VerzolFlaskIcon,
  VerzolGlossaryTagIcon,
  VerzolNotebookPawIcon,
  VerzolResourceMouseIcon,
  VerzolSearchIcon,
  type VerzolIconProps,
} from '../components/VerzolIcons'

const SECTION_ICONS: Record<string, React.ComponentType<VerzolIconProps>> = {
  knowledge: VerzolNotebookPawIcon,
  finding: VerzolFlaskIcon,
  experience: VerzolBriefcaseTieIcon,
  resource: VerzolResourceMouseIcon,
  glossary: VerzolGlossaryTagIcon,
}

const SECTION_DESCRIPTIONS: Record<string, string> = {
  knowledge: 'Kiến thức cốt lõi tự đúc kết bằng lời riêng.',
  finding: 'Phát hiện ngắn (TIL) kèm truy vấn kiểm chứng.',
  experience: 'Bài học thực chiến đúc rút từ dự án.',
  resource: 'Sách và tài liệu gốc đáng tin cậy.',
  glossary: 'Định nghĩa thuật ngữ và các cặp khái niệm dễ nhầm.',
}

const VIEW_KEY = 'vk-section-view'

function readView(): 'grid' | 'list' {
  try {
    return window.localStorage.getItem(VIEW_KEY) === 'list' ? 'list' : 'grid'
  } catch {
    return 'grid'
  }
}

export function SectionListPage() {
  const { type } = useParams<{ type: string }>()
  const [searchParams, setSearchParams] = useSearchParams()
  const { data } = useApp()

  const noteType = (type || 'knowledge') as NoteType
  const domainParam = searchParams.get('domain') || 'all'
  const [statusFilter, setStatusFilter] = useState<NoteStatus | 'all'>('all')
  const [langFilter, setLangFilter] = useState<'vi' | 'en' | 'all'>('vi')
  const [tagFilter, setTagFilter] = useState<string>('all')
  const [query, setQuery] = useState('')
  const [view, setView] = useState<'grid' | 'list'>(readView)
  const changeView = (v: 'grid' | 'list') => {
    setView(v)
    try {
      window.localStorage.setItem(VIEW_KEY, v)
    } catch {
      /* per-browser convenience only */
    }
  }

  const sectionNotes = useMemo(() => {
    if (!data) return []
    return data.notes.filter((n) => n.type === noteType)
  }, [data, noteType])

  const allTags = useMemo(() => {
    const counts: Record<string, number> = {}
    for (const n of sectionNotes) {
      if (langFilter !== 'all' && n.lang !== langFilter) continue
      for (const t of n.tags) counts[t] = (counts[t] || 0) + 1
    }
    return Object.entries(counts)
      .sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]))
      .map(([t]) => t)
  }, [sectionNotes, langFilter])

  const langNotes = useMemo(
    () => sectionNotes.filter((n) => langFilter === 'all' || n.lang === langFilter),
    [sectionNotes, langFilter]
  )
  const domainCounts = useMemo(() => countBy(langNotes, (n) => n.domain), [langNotes])
  const statusCounts = useMemo(() => countBy(langNotes, (n) => n.status), [langNotes])

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase()
    return sectionNotes
      .filter((n) => {
        if (langFilter !== 'all' && n.lang !== langFilter) return false
        if (domainParam !== 'all' && n.domain !== domainParam) return false
        if (statusFilter !== 'all' && n.status !== statusFilter) return false
        if (tagFilter !== 'all' && !n.tags.includes(tagFilter)) return false
        if (q) {
          const hay = `${n.title} ${n.summary} ${n.tags.join(' ')}`.toLowerCase()
          if (!hay.includes(q)) return false
        }
        return true
      })
      .sort((a, b) => b.updated.localeCompare(a.updated) || a.title.localeCompare(b.title))
  }, [sectionNotes, langFilter, domainParam, statusFilter, tagFilter, query])

  if (!data) return null

  const HeaderIcon = SECTION_ICONS[noteType] || VerzolNotebookPawIcon

  return (
    <div className="w-full max-w-[1660px] mx-auto px-5 md:px-7 py-5 md:py-6 pb-20 space-y-5">
      <div className="space-y-2 vk-stagger-1">
        <div className="flex items-center gap-3">
          <HeaderIcon className="w-8.5 h-8.5" />
          <h1 className="text-2xl md:text-3xl font-extrabold tracking-tight">
            {typeLabel(noteType)}
          </h1>
        </div>
        <p className="text-[15px] text-[var(--text-secondary)]">
          {SECTION_DESCRIPTIONS[noteType] || ''}
        </p>
      </div>

      {/* Compact Responsive Filter Bar */}
      <div className="vk-card p-4 space-y-3 sticky top-3 z-20 shadow-[0_8px_20px_-14px_rgba(11,34,64,0.35)]">
        <div className="flex flex-col md:flex-row gap-3">
          <div className="relative flex-1">
            <VerzolSearchIcon className="w-5 h-5 absolute left-3.5 top-1/2 -translate-y-1/2 pointer-events-none" />
            <input
              type="text"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="Tìm tiêu đề, tóm tắt, #tag..."
              className="w-full pl-10 pr-4 py-2.5 rounded-xl border-2 border-[var(--border-subtle)] bg-[var(--bg-subtle)] text-sm focus:outline-none focus:border-[var(--vk-cobalt)]"
            />
          </div>

          <div className="flex items-center gap-2.5 flex-wrap">
            <Select
              ariaLabel="Lọc theo mảng"
              value={domainParam}
              onChange={(v) => {
                if (v === 'all') searchParams.delete('domain')
                else searchParams.set('domain', v)
                setSearchParams(searchParams)
              }}
              className="min-w-[190px]"
              options={[
                { value: 'all', label: 'Tất cả mảng', count: langNotes.length },
                ...DOMAINS.filter((d) => domainCounts[d.id] || d.id === domainParam).map((d) => ({
                  value: d.id as string,
                  label: d.label,
                  dot: d.color,
                  count: domainCounts[d.id] || 0,
                })),
              ]}
            />

            <Select
              ariaLabel="Lọc theo trạng thái"
              value={statusFilter}
              onChange={(v) => setStatusFilter(v as NoteStatus | 'all')}
              className="min-w-[170px]"
              options={[
                { value: 'all', label: 'Mọi trạng thái', count: langNotes.length },
                ...STATUSES.map((st) => ({
                  value: st.id as string,
                  label: st.label,
                  dot: st.color,
                  count: statusCounts[st.id] || 0,
                })),
              ]}
            />

            <div role="group" aria-label="Kiểu hiển thị" className="inline-flex rounded-xl border-2 border-[var(--border-subtle)] overflow-hidden">
              {([
                ['grid', LayoutGrid, 'Lưới'],
                ['list', List, 'Danh sách'],
              ] as const).map(([v, Icon, label]) => (
                <button
                  key={v}
                  type="button"
                  title={label}
                  aria-label={label}
                  aria-pressed={view === v}
                  onClick={() => changeView(v)}
                  className={`px-2.5 py-2 cursor-pointer ${
                    view === v ? 'bg-[#1e4db7] text-white' : 'bg-[var(--bg-subtle)] text-[var(--text-secondary)]'
                  }`}
                >
                  <Icon className="w-4 h-4" />
                </button>
              ))}
            </div>

            <div className="inline-flex rounded-xl border-2 border-[var(--border-subtle)] overflow-hidden text-sm font-bold">
              {(['vi', 'en', 'all'] as const).map((l) => (
                <button
                  key={l}
                  type="button"
                  onClick={() => setLangFilter(l)}
                  className={`px-3 py-2 cursor-pointer ${
                    langFilter === l
                      ? 'bg-[#1e4db7] text-white'
                      : 'bg-[var(--bg-subtle)] text-[var(--text-secondary)]'
                  }`}
                >
                  {l.toUpperCase()}
                </button>
              ))}
            </div>
          </div>
        </div>

        {allTags.length > 0 && (
          <div className="flex items-center gap-2 flex-wrap pt-1">
            <button
              type="button"
              onClick={() => setTagFilter('all')}
              className={`px-3 py-1 rounded-full text-xs font-semibold cursor-pointer border ${
                tagFilter === 'all'
                  ? 'bg-[#0b2240] text-white border-[#0b2240] dark:bg-slate-100 dark:text-slate-900'
                  : 'bg-[var(--bg-subtle)] text-[var(--text-secondary)] border-transparent'
              }`}
            >
              Tất cả
            </button>
            {allTags.slice(0, 10).map((t) => (
              <button
                key={t}
                type="button"
                onClick={() => setTagFilter(tagFilter === t ? 'all' : t)}
                className={`px-3 py-1 rounded-full text-xs font-semibold cursor-pointer border transition-colors ${
                  tagFilter === t
                    ? 'bg-[#1e4db7] text-white border-[#1e4db7]'
                    : 'bg-[var(--bg-subtle)] text-[var(--text-secondary)] border-transparent hover:border-[var(--border-subtle)]'
                }`}
              >
                #{t}
              </button>
            ))}
          </div>
        )}
      </div>

      <div className="text-sm font-semibold text-[var(--text-muted)]">
        {filtered.length} ghi chú
      </div>

      <div className="vk-stagger-3">
        {filtered.length === 0 ? (
          <div className="vk-card p-10 text-center text-base text-[var(--text-muted)]">
            Không có ghi chú phù hợp.
          </div>
        ) : view === 'list' ? (
          <div className="vk-card divide-y divide-[var(--border-subtle)] overflow-hidden">
            {filtered.map((n) => (
              <Link
                key={n.path}
                to={n.routePath}
                className="px-5 py-3 flex flex-col md:flex-row md:items-center justify-between gap-2 hover:bg-[var(--bg-subtle)] transition-colors"
              >
                <div className="min-w-0 space-y-1">
                  <div className="flex items-center gap-2">
                    <span className="font-bold text-[15px] text-[var(--text-primary)] truncate">{n.title}</span>
                    {n.lang === 'en' && (
                      <span className="px-1.5 py-0.5 rounded text-[10px] font-bold bg-purple-100 text-purple-700 dark:bg-purple-950 dark:text-purple-300">
                        EN
                      </span>
                    )}
                  </div>
                  {n.summary && <p className="text-[13px] text-[var(--text-muted)] line-clamp-1">{n.summary}</p>}
                </div>
                <div className="flex items-center gap-2 shrink-0">
                  <DomainBadge domain={n.domain as Domain} />
                  <StatusBadge status={n.status} />
                  <span className="text-xs text-[var(--text-muted)] font-mono">{n.updated.slice(5)}</span>
                </div>
              </Link>
            ))}
          </div>
        ) : (
          <div className="grid grid-cols-1 md:grid-cols-2 2xl:grid-cols-3 gap-4">
            {filtered.map((n) => {
              const visibleTags = n.tags.slice(0, 2)
              const extraTagCount = Math.max(0, n.tags.length - visibleTags.length)
              return (
                <Link
                  key={n.path}
                  to={n.routePath}
                  className="vk-card vk-card-interactive p-5 flex flex-col justify-between gap-3"
                >
                  <div className="space-y-2">
                    <div className="flex items-start justify-between gap-3">
                      <div className="flex items-center gap-2 flex-wrap">
                        <h2 className="text-[17px] font-extrabold text-[var(--text-primary)] leading-snug">
                          {n.title}
                        </h2>
                        {n.lang === 'en' && (
                          <span className="px-2 py-0.5 rounded-md text-[11px] font-bold bg-purple-100 text-purple-700 dark:bg-purple-950 dark:text-purple-300">
                            EN
                          </span>
                        )}
                      </div>
                      <StatusBadge status={n.status} />
                    </div>

                    {n.summary && (
                      <p className="text-sm text-[var(--text-secondary)] leading-relaxed line-clamp-2">
                        {n.summary}
                      </p>
                    )}
                  </div>

                  <div className="flex items-center justify-between gap-2 pt-2 border-t border-[var(--border-subtle)] text-xs text-[var(--text-muted)]">
                    <div className="flex items-center gap-1.5 min-w-0 overflow-hidden">
                      <DomainBadge domain={n.domain as Domain} />
                      {visibleTags.map((t) => (
                        <span
                          key={t}
                          className="px-2 py-0.5 rounded-md bg-[var(--bg-subtle)] font-medium truncate min-w-0 max-w-[8.5rem]"
                        >
                          #{t}
                        </span>
                      ))}
                      {extraTagCount > 0 && (
                        <span className="font-semibold shrink-0">+{extraTagCount}</span>
                      )}
                    </div>
                    <span className="font-mono shrink-0">{n.updated.slice(5)}</span>
                  </div>
                </Link>
              )
            })}
          </div>
        )}
      </div>
    </div>
  )
}
