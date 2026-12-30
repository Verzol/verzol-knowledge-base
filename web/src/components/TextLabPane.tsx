import React, { useEffect, useState } from 'react'
import ReactMarkdown from 'react-markdown'
import remarkGfm from 'remark-gfm'
import { BookOpenCheck, Check, Eye, EyeOff, FileText } from 'lucide-react'
import { useApp } from '../context/AppContext'
import type { LessonLab } from '../types'

interface Props {
  courseSlug: string
  lessonId: string
  lab: LessonLab
  requestedTab?: 'editor' | 'schema' | 'full-files' | null
}

export function TextLabPane({ courseSlug, lessonId, lab, requestedTab }: Props) {
  const { progress, toggleExerciseSolved, saveSqlDraft } = useApp()
  const [activeTab, setActiveTab] = useState<'tasks' | 'full-files'>('tasks')
  const [activeTaskIdx, setActiveTaskIdx] = useState(0)
  const [showSolution, setShowSolution] = useState(false)
  const [showFullSolution, setShowFullSolution] = useState(false)

  useEffect(() => {
    setActiveTaskIdx(0)
    setShowSolution(false)
    setShowFullSolution(false)
    setActiveTab('tasks')
  }, [courseSlug, lessonId])

  useEffect(() => {
    if (requestedTab === 'full-files') setActiveTab('full-files')
    else if (requestedTab === 'editor') setActiveTab('tasks')
  }, [requestedTab])

  useEffect(() => {
    setShowSolution(false)
  }, [activeTaskIdx])

  const tasks = lab.tasks || []
  const currentTask = tasks[activeTaskIdx] || null
  const currentSolution = lab.solutions?.[activeTaskIdx] || null
  const exKey = `${courseSlug}/${lessonId}/task-${activeTaskIdx + 1}`
  const isSolved = Boolean(progress.solvedExercises[exKey])
  const draft = progress.sqlDrafts[exKey] ?? ''

  const solvedCount = tasks.filter(
    (_, idx) => progress.solvedExercises[`${courseSlug}/${lessonId}/task-${idx + 1}`],
  ).length

  return (
    <div className="h-full flex flex-col bg-[var(--bg-surface)] border-l border-[var(--border-subtle)] min-h-0">
      {/* Top Bar */}
      <div className="px-4 py-2.5 border-b border-[var(--border-subtle)] bg-[var(--bg-subtle)]/60 flex items-center justify-between gap-2 shrink-0">
        <div className="flex items-center gap-1.5">
          <button
            type="button"
            onClick={() => setActiveTab('tasks')}
            className={`px-3 py-1.5 rounded-xl text-xs font-extrabold flex items-center gap-1.5 cursor-pointer transition-colors ${
              activeTab === 'tasks'
                ? 'bg-[#1e4db7] text-white border-2 border-[#0b2240] shadow-[2px_2px_0_#0b2240]'
                : 'text-[var(--text-secondary)] hover:bg-[var(--bg-surface)]'
            }`}
          >
            <BookOpenCheck className="w-3.5 h-3.5" />
            <span>
              Bài tập ({solvedCount}/{tasks.length})
            </span>
          </button>

          <button
            type="button"
            onClick={() => setActiveTab('full-files')}
            className={`px-3 py-1.5 rounded-xl text-xs font-bold flex items-center gap-1.5 cursor-pointer transition-colors ${
              activeTab === 'full-files'
                ? 'bg-[var(--bg-surface)] text-[#1e4db7] dark:text-blue-400 border border-[var(--border-subtle)]'
                : 'text-[var(--text-muted)] hover:text-[var(--text-primary)]'
            }`}
          >
            <FileText className="w-3.5 h-3.5" />
            <span>Toàn bộ đề & đáp án</span>
          </button>
        </div>

        <span className="text-[11px] font-bold px-2.5 py-1 rounded-full bg-emerald-50 dark:bg-emerald-950/50 text-emerald-700 dark:text-emerald-300 border border-emerald-200 dark:border-emerald-800/60">
          Applied Lab
        </span>
      </div>

      {/* Main Scrollable Content */}
      <div className="flex-1 overflow-y-auto px-5 py-5 space-y-5">
        {activeTab === 'tasks' ? (
          <>
            {lab.intro && (
              <div className="p-3.5 rounded-xl bg-[#eaf5ff]/60 dark:bg-blue-950/25 border border-[#cde3fa] dark:border-blue-900/50 text-sm text-[var(--text-secondary)] kb-prose">
                <ReactMarkdown remarkPlugins={[remarkGfm]}>{lab.intro}</ReactMarkdown>
              </div>
            )}

            {/* Task Stepper Pills */}
            {tasks.length > 0 && (
              <div className="flex flex-wrap items-center gap-2">
                {tasks.map((t, idx) => {
                  const key = `${courseSlug}/${lessonId}/task-${idx + 1}`
                  const done = Boolean(progress.solvedExercises[key])
                  const active = idx === activeTaskIdx
                  return (
                    <button
                      key={t.index}
                      type="button"
                      onClick={() => setActiveTaskIdx(idx)}
                      className={`px-3 py-1.5 rounded-xl text-xs font-extrabold flex items-center gap-1.5 cursor-pointer border-2 transition-all ${
                        active
                          ? 'bg-[#1e4db7] text-white border-[#0b2240] shadow-[2px_2px_0_#0b2240]'
                          : done
                            ? 'bg-emerald-50 dark:bg-emerald-950/40 text-emerald-700 dark:text-emerald-300 border-emerald-400 dark:border-emerald-700'
                            : 'bg-[var(--bg-surface)] text-[var(--text-secondary)] border-[var(--border-subtle)] hover:border-[#1e4db7]'
                      }`}
                    >
                      {done && <Check className="w-3.5 h-3.5" />}
                      <span>Bài {idx + 1}</span>
                    </button>
                  )
                })}
              </div>
            )}

            {/* Current Task Prompt */}
            {currentTask ? (
              <div className="space-y-4">
                <div className="p-5 rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-subtle)]/35 space-y-3">
                  <h3 className="text-base font-extrabold text-[var(--text-primary)]">
                    {currentTask.title}
                  </h3>
                  <div className="kb-prose text-[14.5px] leading-relaxed">
                    <ReactMarkdown remarkPlugins={[remarkGfm]}>{currentTask.prompt}</ReactMarkdown>
                  </div>
                </div>

                {/* Personal Scratchpad */}
                <div className="space-y-2">
                  <label
                    htmlFor={`lab-draft-${exKey}`}
                    className="block text-xs font-extrabold uppercase tracking-wider text-[var(--text-muted)]"
                  >
                    Bài làm / Ghi chú của bạn (tự lưu trên trình duyệt)
                  </label>
                  <textarea
                    id={`lab-draft-${exKey}`}
                    value={draft}
                    onChange={(e) => saveSqlDraft(exKey, e.target.value)}
                    rows={6}
                    placeholder="Viết nháp câu trả lời, phép tính hoặc phân tích của bạn trước khi mở lời giải..."
                    className="w-full rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-3.5 py-2.5 text-sm leading-relaxed text-[var(--text-primary)] placeholder:text-[var(--text-muted)] focus:outline-none focus:ring-2 focus:ring-[#1e4db7]/40 resize-y"
                  />
                </div>

                {/* Action Row */}
                <div className="flex flex-wrap items-center justify-between gap-2.5">
                  <div className="flex items-center gap-2">
                    {currentSolution && (
                      <button
                        type="button"
                        onClick={() => setShowSolution((v) => !v)}
                        className="px-3.5 py-2 rounded-xl text-xs font-extrabold border-2 border-[var(--border-subtle)] bg-[var(--bg-surface)] hover:border-[#1e4db7] text-[var(--text-primary)] flex items-center gap-1.5 cursor-pointer"
                      >
                        {showSolution ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
                        <span>{showSolution ? 'Ẩn lời giải' : 'Xem lời giải'}</span>
                      </button>
                    )}

                    <button
                      type="button"
                      onClick={() => toggleExerciseSolved(exKey)}
                      className={`px-3.5 py-2 rounded-xl text-xs font-extrabold border-2 flex items-center gap-1.5 cursor-pointer transition-colors ${
                        isSolved
                          ? 'bg-emerald-600 text-white border-emerald-700'
                          : 'bg-[var(--bg-surface)] text-[var(--text-primary)] border-[var(--border-subtle)] hover:border-emerald-500'
                      }`}
                    >
                      <Check className="w-4 h-4" />
                      <span>{isSolved ? 'Đã hoàn thành' : 'Đánh dấu đã làm'}</span>
                    </button>
                  </div>

                  {activeTaskIdx < tasks.length - 1 && (
                    <button
                      type="button"
                      onClick={() => setActiveTaskIdx((i) => i + 1)}
                      className="px-3.5 py-2 rounded-xl text-xs font-extrabold vk-btn-primary cursor-pointer"
                    >
                      Bài tiếp theo →
                    </button>
                  )}
                </div>

                {/* Solution Reveal */}
                {showSolution && currentSolution && (
                  <div className="p-5 rounded-2xl border-2 border-emerald-300 dark:border-emerald-800/70 bg-emerald-50/50 dark:bg-emerald-950/20 space-y-3">
                    <div className="text-xs font-extrabold uppercase tracking-wider text-emerald-700 dark:text-emerald-300">
                      Lời giải & phân tích — {currentSolution.title}
                    </div>
                    <div className="kb-prose text-[14.5px] leading-relaxed">
                      <ReactMarkdown remarkPlugins={[remarkGfm]}>
                        {currentSolution.fullText}
                      </ReactMarkdown>
                    </div>
                  </div>
                )}
              </div>
            ) : (
              <div className="kb-prose text-sm">
                <ReactMarkdown remarkPlugins={[remarkGfm]}>{lab.exerciseCode}</ReactMarkdown>
              </div>
            )}
          </>
        ) : (
          <div className="space-y-6">
            <div className="p-5 rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-subtle)]/30 space-y-3">
              <div className="text-xs font-extrabold uppercase tracking-wider text-[#1e4db7] dark:text-blue-400">
                Đề bài ({lab.exercisePath})
              </div>
              <div className="kb-prose text-[14.5px] leading-relaxed">
                <ReactMarkdown remarkPlugins={[remarkGfm]}>{lab.exerciseCode}</ReactMarkdown>
              </div>
            </div>

            {lab.solutionCode && (
              <div className="space-y-3">
                <button
                  type="button"
                  onClick={() => setShowFullSolution((v) => !v)}
                  className="px-4 py-2 rounded-xl text-xs font-extrabold border-2 border-[var(--border-subtle)] bg-[var(--bg-surface)] hover:border-emerald-500 flex items-center gap-1.5 cursor-pointer"
                >
                  {showFullSolution ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
                  <span>{showFullSolution ? 'Ẩn toàn bộ lời giải' : 'Hiện toàn bộ lời giải'}</span>
                </button>

                {showFullSolution && (
                  <div className="p-5 rounded-2xl border-2 border-emerald-300 dark:border-emerald-800/70 bg-emerald-50/50 dark:bg-emerald-950/20 space-y-3">
                    <div className="text-xs font-extrabold uppercase tracking-wider text-emerald-700 dark:text-emerald-300">
                      Lời giải ({lab.solutionPath})
                    </div>
                    <div className="kb-prose text-[14.5px] leading-relaxed">
                      <ReactMarkdown remarkPlugins={[remarkGfm]}>{lab.solutionCode}</ReactMarkdown>
                    </div>
                  </div>
                )}
              </div>
            )}
          </div>
        )}
      </div>
    </div>
  )
}
