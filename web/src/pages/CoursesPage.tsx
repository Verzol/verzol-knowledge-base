import React from 'react'
import { Link } from 'react-router-dom'
import { ArrowRight, ChevronDown } from 'lucide-react'
import { useApp } from '../context/AppContext'
import {
  VerzolCheckBadgeIcon,
  VerzolNotebookPawIcon,
  VerzolSqlLabIcon,
  VerzolTimerIcon,
  VerzolTrophyIcon,
} from '../components/VerzolIcons'

function ProgressRing({ pct }: { pct: number }) {
  const size = 60
  const stroke = 6
  const radius = (size - stroke) / 2
  const circumference = 2 * Math.PI * radius
  const offset = circumference - (pct / 100) * circumference

  return (
    <div className="relative w-[60px] h-[60px] flex items-center justify-center shrink-0">
      <svg width={size} height={size} className="-rotate-90">
        <circle
          cx={size / 2}
          cy={size / 2}
          r={radius}
          fill="none"
          stroke="currentColor"
          strokeWidth={stroke}
          className="text-slate-200 dark:text-slate-800"
        />
        <circle
          cx={size / 2}
          cy={size / 2}
          r={radius}
          fill="none"
          stroke="currentColor"
          strokeWidth={stroke}
          strokeDasharray={circumference}
          strokeDashoffset={offset}
          strokeLinecap="round"
          className="text-[#1e4db7] dark:text-blue-400 transition-all duration-500"
        />
      </svg>
      <span className="absolute text-xs font-extrabold vk-heading">{pct}%</span>
    </div>
  )
}

export function CoursesPage() {
  const { data, notesByPath, progress } = useApp()
  if (!data) return null

  return (
    <div className="w-full max-w-[1660px] mx-auto px-5 md:px-7 py-5 md:py-6 pb-20 space-y-6">
      <div className="space-y-1 vk-stagger-1">
        <h1 className="text-2xl md:text-3xl font-extrabold tracking-tight m-0">
          Khóa học thực hành
        </h1>
        <p className="text-[15px] text-[var(--text-secondary)] m-0">
          Lý thuyết chuẩn xác, thực hành SQL trực tiếp và Quiz bẫy thực tế.
        </p>
      </div>

      <div className="grid grid-cols-1 2xl:grid-cols-2 gap-5 items-start vk-stagger-2">
        {data.courses.map((course) => {
          const completedCount = course.lessons.filter(
            (l) => progress.completedLessons[`${course.slug}/${l.id}`]
          ).length
          const pct = course.lessons.length ? Math.round((completedCount / course.lessons.length) * 100) : 0
          const hubNote = course.hubNotePath ? notesByPath[course.hubNotePath] : null

          return (
            <section key={course.slug} className="vk-card overflow-hidden">
              <div className="h-2 w-full vk-tie-stripe" />

              {/* Clean Airy Course Header */}
              <div className="p-5 md:p-6 border-b border-[var(--border-subtle)] space-y-3">
                <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-5">
                  <div className="space-y-2 max-w-2xl">
                    <div className="flex items-center gap-3 text-[13px] font-semibold text-[var(--text-muted)] flex-wrap">
                      <span className="inline-flex items-center gap-1.5">
                        <VerzolNotebookPawIcon className="w-4.5 h-4.5" />
                        {course.lessons.length} bài
                      </span>
                      <span>·</span>
                      <span className="inline-flex items-center gap-1.5">
                        <VerzolTimerIcon className="w-4.5 h-4.5" />
                        {course.estimatedHours} giờ
                      </span>
                      {hubNote && (
                        <>
                          <span>·</span>
                          <Link
                            to={hubNote.routePath}
                            className="text-[#1e4db7] dark:text-blue-400 font-bold hover:underline"
                          >
                            Hub Note ↗
                          </Link>
                        </>
                      )}
                    </div>

                    <h2 className="text-2xl font-extrabold m-0">
                      {course.title}
                    </h2>
                    <p className="text-sm text-[var(--text-secondary)] leading-relaxed line-clamp-2 m-0">
                      {course.description}
                    </p>
                  </div>

                  <div className="flex items-center gap-3.5 shrink-0">
                    <div className="text-right hidden sm:block">
                      <div className="text-xs font-bold uppercase tracking-wider text-[var(--text-muted)]">
                        Tiến độ
                      </div>
                      <div className="text-sm font-extrabold">
                        {completedCount}/{course.lessons.length} bài
                      </div>
                    </div>
                    <ProgressRing pct={pct} />
                  </div>
                </div>

                {/* Collapsible Goals Disclosure (keeps card ultra-clean!) */}
                {course.goals.length > 0 && (
                  <details className="group pt-1">
                    <summary className="list-none inline-flex items-center gap-1.5 text-xs font-bold text-[#1e4db7] dark:text-blue-400 cursor-pointer select-none hover:underline">
                      <span>Mục tiêu đầu ra ({course.goals.length})</span>
                      <ChevronDown className="w-3.5 h-3.5 transition-transform group-open:rotate-180" />
                    </summary>
                    <div className="mt-3 p-4 rounded-xl bg-[var(--bg-subtle)] grid grid-cols-1 md:grid-cols-2 gap-2.5">
                      {course.goals.map((g, idx) => (
                        <div key={idx} className="flex items-start gap-2 text-sm text-[var(--text-secondary)]">
                          <VerzolCheckBadgeIcon className="w-4.5 h-4.5 mt-0.5 shrink-0" />
                          <span>{g}</span>
                        </div>
                      ))}
                    </div>
                  </details>
                )}
              </div>

              {/* Spacious Syllabus Rows */}
              <div className="divide-y divide-[var(--border-subtle)]">
                {course.lessons.map((lesson) => {
                  const lessonKey = `${course.slug}/${lesson.id}`
                  const isDone = Boolean(progress.completedLessons[lessonKey])
                  const totalTasks = lesson.lab?.tasks.length || 0
                  const solvedTasks = lesson.lab
                    ? lesson.lab.tasks.filter((_, i) => progress.solvedExercises[`${lessonKey}#${i}`]).length
                    : 0
                  const attempts = progress.quizHistory[lessonKey] || []
                  const bestQuiz = attempts.reduce((m, a) => Math.max(m, a.score), 0)
                  const totalQuiz = lesson.quiz?.questions.length || 0

                  return (
                    <Link
                      key={lesson.id}
                      to={lesson.routePath}
                      className="px-6 md:px-8 py-4.5 flex flex-col sm:flex-row sm:items-center justify-between gap-4 hover:bg-[var(--bg-subtle)] transition-colors"
                    >
                      <div className="flex items-center gap-4 min-w-0">
                        <div
                          className={`w-9 h-9 rounded-xl flex items-center justify-center text-sm font-extrabold vk-heading shrink-0 ${
                            isDone
                              ? 'bg-emerald-600 text-white'
                              : 'bg-[var(--bg-subtle)] text-[var(--text-primary)] border border-[var(--border-subtle)]'
                          }`}
                        >
                          {String(lesson.number).padStart(2, '0')}
                        </div>
                        <div className="min-w-0 space-y-1">
                          <div className="font-bold text-base text-[var(--text-primary)]">
                            {lesson.title}
                          </div>
                          {lesson.summary && (
                            <p className="text-sm text-[var(--text-muted)] line-clamp-1 m-0">
                              {lesson.summary}
                            </p>
                          )}
                        </div>
                      </div>

                      <div className="flex items-center gap-3 shrink-0 text-[13px] font-semibold">
                        {totalTasks > 0 && (
                          <span className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg bg-[var(--bg-subtle)] text-[var(--text-secondary)]">
                            <VerzolSqlLabIcon className="w-4.5 h-4.5" />
                            Lab {solvedTasks}/{totalTasks}
                          </span>
                        )}
                        {totalQuiz > 0 && (
                          <span className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg bg-[var(--bg-subtle)] text-[var(--text-secondary)]">
                            <VerzolTrophyIcon className="w-4.5 h-4.5" />
                            {attempts.length ? `${bestQuiz}/${totalQuiz}` : `${totalQuiz} câu`}
                          </span>
                        )}
                        <span className="px-3.5 py-1.5 rounded-xl text-xs vk-btn-primary inline-flex items-center gap-1.5">
                          <span>{isDone ? 'Ôn lại' : 'Vào học'}</span>
                          <ArrowRight className="w-3.5 h-3.5" />
                        </span>
                      </div>
                    </Link>
                  )
                })}
              </div>
            </section>
          )
        })}
      </div>
    </div>
  )
}
