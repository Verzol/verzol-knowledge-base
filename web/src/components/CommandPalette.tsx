import React, { useEffect, useMemo, useRef, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { X } from 'lucide-react'
import { useApp } from '../context/AppContext'
import { DomainBadge, StatusBadge } from './Badges'
import {
  VerzolBriefcaseTieIcon,
  VerzolFlaskIcon,
  VerzolGlossaryTagIcon,
  VerzolGradCapIcon,
  VerzolNotebookPawIcon,
  VerzolResourceMouseIcon,
  VerzolSearchIcon,
} from './VerzolIcons'

export function CommandPalette() {
  const { data, searchOpen, setSearchOpen } = useApp()
  const [query, setQuery] = useState('')
  const [selectedIdx, setSelectedIdx] = useState(0)
  const inputRef = useRef<HTMLInputElement | null>(null)
  const navigate = useNavigate()

  useEffect(() => {
    if (searchOpen) {
      setQuery('')
      setSelectedIdx(0)
      setTimeout(() => inputRef.current?.focus(), 20)
    }
  }, [searchOpen])

  const results = useMemo(() => {
    if (!data) return []
    const q = query.trim().toLowerCase()
    const notes = data.notes
    if (!q) {
      return [...notes]
        .sort((a, b) => b.updated.localeCompare(a.updated))
        .slice(0, 8)
    }

    return notes
      .map((n) => {
        let score = 0
        if (n.title.toLowerCase().includes(q)) score += 50
        if (n.tags.some((t) => t.toLowerCase().includes(q))) score += 30
        if (n.summary.toLowerCase().includes(q)) score += 15
        if (n.body.toLowerCase().includes(q)) score += 5
        return { note: n, score }
      })
      .filter((item) => item.score > 0)
      .sort((a, b) => b.score - a.score || b.note.updated.localeCompare(a.note.updated))
      .slice(0, 12)
      .map((item) => item.note)
  }, [data, query])

  useEffect(() => {
    setSelectedIdx(0)
  }, [query])

  if (!searchOpen) return null

  const openResult = (routePath: string) => {
    setSearchOpen(false)
    navigate(routePath)
  }

  const onKeyDown = (e: React.KeyboardEvent) => {
    if (e.key === 'Escape') {
      setSearchOpen(false)
    } else if (e.key === 'ArrowDown') {
      e.preventDefault()
      setSelectedIdx((i) => Math.min(i + 1, Math.max(0, results.length - 1)))
    } else if (e.key === 'ArrowUp') {
      e.preventDefault()
      setSelectedIdx((i) => Math.max(i - 1, 0))
    } else if (e.key === 'Enter' && results[selectedIdx]) {
      e.preventDefault()
      openResult(results[selectedIdx].routePath)
    }
  }

  return (
    <div
      onClick={() => setSearchOpen(false)}
      className="fixed inset-0 z-100 bg-slate-950/60 backdrop-blur-xs flex items-start justify-center pt-[11vh] px-4"
    >
      <div
        onClick={(e) => e.stopPropagation()}
        onKeyDown={onKeyDown}
        className="w-full max-w-2xl rounded-2xl border-2 border-[#0b2240] dark:border-blue-500/60 bg-[var(--bg-surface)] shadow-2xl overflow-hidden vk-speech-pop"
      >
        <div className="flex items-center gap-3.5 px-5 py-4 border-b border-[var(--border-subtle)]">
          <VerzolSearchIcon className="w-6 h-6 shrink-0" />
          <input
            ref={inputRef}
            type="text"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Tìm bài học, ghi chú, #tag..."
            className="w-full bg-transparent text-base font-medium text-[var(--text-primary)] placeholder-slate-400 focus:outline-none"
          />
          <button
            type="button"
            onClick={() => setSearchOpen(false)}
            className="p-1.5 rounded-lg text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 cursor-pointer"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        <div className="max-h-[58vh] overflow-y-auto divide-y divide-[var(--border-subtle)]">
          {results.length === 0 ? (
            <div className="py-10 px-4 text-center space-y-2.5">
              <img
                src={`${import.meta.env.BASE_URL}verzol/talk/base-oops.png`}
                alt="Verzol oops"
                className="w-20 h-24 object-contain mx-auto"
              />
              <div className="text-base font-bold text-[var(--text-primary)]">
                Chưa tìm thấy "{query}"
              </div>
              <div className="text-sm text-[var(--text-muted)]">
                Thử từ khóa khác hoặc dùng <code>/learn</code> để tạo mới.
              </div>
            </div>
          ) : (
            results.map((n, idx) => {
              const active = idx === selectedIdx
              const Icon =
                n.type === 'lesson'
                  ? VerzolGradCapIcon
                  : n.type === 'glossary'
                    ? VerzolGlossaryTagIcon
                    : n.type === 'finding'
                      ? VerzolFlaskIcon
                      : n.type === 'experience'
                        ? VerzolBriefcaseTieIcon
                        : n.type === 'resource'
                          ? VerzolResourceMouseIcon
                          : VerzolNotebookPawIcon
              return (
                <button
                  key={n.path}
                  type="button"
                  onMouseEnter={() => setSelectedIdx(idx)}
                  onClick={() => openResult(n.routePath)}
                  className={`w-full text-left px-5 py-3.5 flex items-center gap-3.5 transition-colors cursor-pointer ${
                    active ? 'bg-[#eaf5ff] dark:bg-blue-950/45' : 'hover:bg-[var(--bg-subtle)]'
                  }`}
                >
                  <Icon className="w-6 h-6 shrink-0" />
                  <div className="min-w-0 flex-1">
                    <div className="flex items-center gap-2">
                      <span className="font-bold text-[15px] text-[var(--text-primary)] truncate">
                        {n.title}
                      </span>
                      {n.lang === 'en' && (
                        <span className="px-1.5 py-0.5 rounded text-[10px] font-bold bg-purple-100 text-purple-700 dark:bg-purple-950 dark:text-purple-300">
                          EN
                        </span>
                      )}
                    </div>
                    {n.summary && (
                      <p className="text-sm text-[var(--text-muted)] line-clamp-1 mt-0.5 mb-0">
                        {n.summary}
                      </p>
                    )}
                  </div>
                  <div className="hidden sm:flex items-center gap-2 shrink-0">
                    <DomainBadge domain={n.domain} />
                    <StatusBadge status={n.status} />
                  </div>
                </button>
              )
            })
          )}
        </div>

        <div className="px-5 py-2.5 bg-[var(--bg-subtle)] border-t border-[var(--border-subtle)] flex items-center justify-between text-xs font-medium text-[var(--text-muted)]">
          <span>↑↓ chọn · Enter mở · Esc đóng</span>
          <span className="font-mono">Ctrl + K</span>
        </div>
      </div>
    </div>
  )
}
