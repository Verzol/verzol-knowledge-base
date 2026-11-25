import React from 'react'
import { Link } from 'react-router-dom'
import { ArrowRight } from 'lucide-react'
import { useApp } from '../context/AppContext'
import { DomainBadge, StatusBadge } from '../components/Badges'
import { courseStats, pickNextStep } from '../lib/progress'
import {
  VerzolBoneIcon,
  VerzolCheckBadgeIcon,
  VerzolFlameIcon,
  VerzolGradCapIcon,
  VerzolQuizBoltIcon,
  VerzolSparkleTipIcon,
  VerzolSqlLabIcon,
  VerzolTargetIcon,
} from '../components/VerzolIcons'

function greetingByHour(): string {
  const h = new Date().getHours()
  if (h < 12) return 'Chào buổi sáng'
  if (h < 18) return 'Chào buổi chiều'
  return 'Chào buổi tối'
}

function ProgressRow({
  label,
  done,
  total,
  barClass,
}: {
  label: string
  done: number
  total: number
  barClass: string
}) {
  const pct = total > 0 ? Math.round((done / total) * 100) : 0
  return (
    <div className="space-y-1.5">
      <div className="flex items-baseline justify-between text-sm">
        <span className="font-semibold text-[var(--text-secondary)]">{label}</span>
        <span className="font-extrabold tabular-nums vk-heading">
          {done}
          <span className="text-[var(--text-muted)] font-semibold"> / {total}</span>
        </span>
      </div>
      <div className="h-2 rounded-full bg-[var(--bg-subtle)] overflow-hidden">
        <div className={`h-full rounded-full transition-[width] duration-500 ${barClass}`} style={{ width: `${pct}%` }} />
      </div>
    </div>
  )
}

export function DashboardPage() {
  const { data, notesByPath, progress, studiedToday, isChecklistChecked } = useApp()
  if (!data) return null

  const baseUrl = import.meta.env.BASE_URL
  const next = pickNextStep(data, progress)

  const primaryNotes = data.notes.filter((n) => n.lang === 'vi' && n.type !== 'lesson')
  const totalLessons = data.courses.reduce((acc, c) => acc + c.lessons.length, 0)
  const completedLessonsCount = data.courses.reduce((acc, c) => acc + courseStats(c, progress).done, 0)
  const totalLabTasks = data.courses.reduce(
    (acc, c) => acc + c.lessons.reduce((s, l) => s + (l.lab?.tasks.length || 0), 0),
    0
  )
  const solvedExCount = Object.values(progress.solvedExercises).filter(Boolean).length
  const totalHubQuestions = primaryNotes.reduce((acc, n) => acc + n.checklists.length, 0)
  const checkedHubQuestions = primaryNotes.reduce(
    (acc, n) => acc + n.checklists.filter((c) => isChecklistChecked(n.path, c.index, c.checkedInFile)).length,
    0
  )

  const recentNotes = [...data.notes]
    .filter((n) => n.lang === 'vi')
    .sort((a, b) => b.updated.localeCompare(a.updated) || a.title.localeCompare(b.title))
    .slice(0, 6)

  const currentQuarter = data.roadmap[0]

  // Next owner question to distill: first unchecked guiding question of a hub note on the roadmap.
  const nextQuestion = (() => {
    for (const s of currentQuarter?.studying ?? []) {
      const hub = s.notePath ? notesByPath[s.notePath] : null
      if (!hub) continue
      const item = hub.checklists.find((c) => !isChecklistChecked(hub.path, c.index, c.checkedInFile))
      if (item) return { hub, item }
    }
    return null
  })()

  return (
    <div className="w-full max-w-[1480px] mx-auto px-5 md:px-7 py-5 md:py-6 pb-20 space-y-6">
      {/* Row 1: continue where you left off + overall progress */}
      <div className="grid grid-cols-1 xl:grid-cols-12 gap-5 vk-stagger-1">
        <section
          aria-labelledby="continue-heading"
          className="xl:col-span-8 vk-card overflow-hidden border-2 border-[#0b2240] dark:border-blue-500/50"
        >
          <div className="h-2 w-full vk-tie-stripe" />
          <div className="p-5 md:p-6 bg-gradient-to-br from-[#eaf5ff] via-white to-[#fff2ee] dark:from-[#0f213d] dark:via-[#0e1a2f] dark:to-[#241826] flex flex-col sm:flex-row gap-5 sm:items-center">
            <img
              src={`${baseUrl}verzol/mascot/Verzol-cam-chuot-toan-than.png`}
              alt=""
              className="hidden sm:block w-24 h-24 object-contain shrink-0 vk-mascot-bob drop-shadow-[0_6px_10px_rgba(11,34,64,0.18)]"
            />
            <div className="min-w-0 flex-1 space-y-3">
              <div className="flex items-center gap-2 flex-wrap text-xs font-extrabold">
                <span className="text-[var(--text-muted)] uppercase tracking-wider">{greetingByHour()}</span>
                <span className="inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full vk-peach-pill">
                  <VerzolFlameIcon className="w-4 h-4" />
                  {studiedToday ? `Chuỗi ${progress.streakDays} ngày` : 'Hôm nay chưa học'}
                </span>
              </div>

              {next ? (
                <>
                  <div className="space-y-1">
                    <div className="text-sm font-bold text-[var(--vk-cobalt)]">
                      {next.fresh ? 'Bắt đầu với' : 'Học tiếp'} · {next.course.title} · Bài{' '}
                      {String(next.lesson.number).padStart(2, '0')}
                    </div>
                    <h1
                      id="continue-heading"
                      className="text-2xl md:text-[28px] font-extrabold leading-tight tracking-[-0.02em] text-[#0b2240] dark:text-white m-0"
                    >
                      {next.lesson.title}
                    </h1>
                  </div>
                  <div className="flex items-center gap-2 flex-wrap text-xs font-bold text-[var(--text-secondary)]">
                    {next.stats.totalTasks > 0 && (
                      <span className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg bg-white/80 dark:bg-slate-900/60 border border-[var(--border-subtle)]">
                        <VerzolSqlLabIcon className="w-4 h-4" />
                        Lab {next.stats.solvedTasks}/{next.stats.totalTasks}
                        {next.stats.nextTaskIdx !== null && ` · tiếp: Bài ${next.stats.nextTaskIdx + 1}`}
                      </span>
                    )}
                    {next.stats.quizTotal > 0 && (
                      <span className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg bg-white/80 dark:bg-slate-900/60 border border-[var(--border-subtle)]">
                        <VerzolQuizBoltIcon className="w-4 h-4" />
                        {next.stats.quizAttempts > 0
                          ? `Quiz tốt nhất ${next.stats.quizBest}/${next.stats.quizTotal}`
                          : `Quiz ${next.stats.quizTotal} câu, chưa làm`}
                      </span>
                    )}
                  </div>
                </>
              ) : (
                <h1 id="continue-heading" className="text-2xl font-extrabold m-0">
                  Đã xong mọi bài hiện có. Giờ là lúc đúc kết vào sổ tay!
                </h1>
              )}
            </div>

            {next && (
              <Link
                to={next.lesson.routePath}
                className="shrink-0 self-start sm:self-center px-5 py-3 rounded-xl text-[15px] vk-btn-primary flex items-center gap-2"
              >
                <VerzolGradCapIcon className="w-5.5 h-5.5" />
                <span>{next.fresh ? 'Bắt đầu' : 'Học tiếp'}</span>
                <ArrowRight className="w-4 h-4" />
              </Link>
            )}
          </div>
        </section>

        <section aria-labelledby="progress-heading" className="xl:col-span-4 vk-card p-5 space-y-4">
          <div className="flex items-center justify-between">
            <h2 id="progress-heading" className="text-base font-extrabold m-0">
              Tiến độ chung
            </h2>
            <span className="inline-flex items-center gap-1.5 text-sm font-extrabold text-[#1e4db7] dark:text-blue-300">
              <VerzolBoneIcon className="w-4.5 h-4.5" />
              {progress.bones} Xương
            </span>
          </div>
          <ProgressRow label="Bài học" done={completedLessonsCount} total={totalLessons} barClass="bg-[#1e4db7]" />
          <ProgressRow label="Bài Lab" done={solvedExCount} total={totalLabTasks} barClass="bg-emerald-500" />
          <ProgressRow
            label="Câu hỏi đã đúc kết"
            done={checkedHubQuestions}
            total={totalHubQuestions}
            barClass="bg-[#ff9b85]"
          />
        </section>
      </div>

      {/* Row 2: courses + recent notes | plan + next question */}
      <div className="grid grid-cols-1 xl:grid-cols-12 gap-5 items-start vk-stagger-2">
        <div className="xl:col-span-8 space-y-6">
          <section aria-labelledby="courses-heading" className="space-y-3">
            <div className="flex items-center justify-between">
              <h2 id="courses-heading" className="text-lg font-extrabold tracking-tight m-0">
                Khóa học
              </h2>
              <Link to="/courses" className="text-sm font-bold text-[var(--vk-cobalt)] hover:underline">
                Xem tất cả →
              </Link>
            </div>
            <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
              {data.courses.map((course) => {
                const st = courseStats(course, progress)
                const target = st.nextLesson ?? course.lessons[0]
                return (
                  <div key={course.slug} className="vk-card p-5 flex flex-col justify-between gap-4">
                    <div className="space-y-1.5">
                      <div className="flex items-center justify-between text-xs font-bold text-[var(--text-muted)]">
                        <span>
                          {course.lessons.length} bài · {course.estimatedHours} giờ
                        </span>
                        <span className="tabular-nums">
                          {st.done}/{st.total} xong
                        </span>
                      </div>
                      <h3 className="font-extrabold text-lg m-0 leading-snug">{course.title}</h3>
                      <p className="text-sm text-[var(--text-secondary)] line-clamp-2 m-0 leading-relaxed">
                        {course.description}
                      </p>
                    </div>
                    <div className="space-y-3">
                      <div className="h-2 rounded-full bg-[var(--bg-subtle)] overflow-hidden">
                        <div className="h-full bg-[#1e4db7] rounded-full" style={{ width: `${st.pct}%` }} />
                      </div>
                      {target && (
                        <Link
                          to={target.routePath}
                          className="w-full py-2 px-4 rounded-xl text-sm vk-btn-primary flex items-center justify-center gap-2"
                        >
                          <span>
                            {!st.nextLesson ? 'Ôn lại' : st.started ? 'Học tiếp' : 'Bắt đầu'} · Bài{' '}
                            {String(target.number).padStart(2, '0')}
                          </span>
                          <ArrowRight className="w-4 h-4" />
                        </Link>
                      )}
                    </div>
                  </div>
                )
              })}
            </div>
          </section>

          <section aria-labelledby="recent-heading" className="space-y-3">
            <div className="flex items-center justify-between">
              <h2 id="recent-heading" className="text-lg font-extrabold tracking-tight m-0">
                Mới cập nhật
              </h2>
              <Link to="/section/knowledge" className="text-sm font-bold text-[var(--vk-cobalt)] hover:underline">
                Kho tri thức →
              </Link>
            </div>
            <div className="vk-card divide-y divide-[var(--border-subtle)] overflow-hidden">
              {recentNotes.map((note) => (
                <Link
                  key={note.path}
                  to={note.routePath}
                  className="px-5 py-3 flex flex-col sm:flex-row sm:items-center justify-between gap-2 hover:bg-[var(--bg-subtle)] transition-colors"
                >
                  <div className="min-w-0 space-y-0.5">
                    <div className="font-bold text-[15px] text-[var(--text-primary)] truncate">{note.title}</div>
                    {note.summary && (
                      <p className="text-[13px] text-[var(--text-muted)] line-clamp-1 m-0">{note.summary}</p>
                    )}
                  </div>
                  <div className="flex items-center gap-2 shrink-0">
                    <DomainBadge domain={note.domain} />
                    <StatusBadge status={note.status} />
                    <span className="text-xs text-[var(--text-muted)] font-mono">{note.updated.slice(5)}</span>
                  </div>
                </Link>
              ))}
            </div>
          </section>
        </div>

        <div className="xl:col-span-4 space-y-5">
          {nextQuestion && (
            <section
              aria-labelledby="next-question-heading"
              className="vk-card p-5 space-y-3 border-2 border-[#ffd2c7] dark:border-orange-900/60"
            >
              <h2 id="next-question-heading" className="text-base font-extrabold m-0 flex items-center gap-2">
                <VerzolSparkleTipIcon className="w-5 h-5" />
                Câu tiếp theo để đúc kết
              </h2>
              <div className="text-xs font-bold text-[var(--text-muted)]">{nextQuestion.item.group}</div>
              <p className="text-sm text-[var(--text-primary)] leading-relaxed m-0 line-clamp-5">
                {nextQuestion.item.text.replace(/`/g, '')}
              </p>
              <Link
                to={nextQuestion.hub.routePath}
                className="inline-flex items-center gap-1.5 text-sm font-bold text-[var(--vk-cobalt)] hover:underline"
              >
                Mở {nextQuestion.hub.title} <ArrowRight className="w-4 h-4" />
              </Link>
            </section>
          )}

          <section aria-labelledby="plan-heading" className="vk-card p-5 space-y-4">
            <h2 id="plan-heading" className="text-base font-extrabold m-0 flex items-center gap-2">
              <VerzolTargetIcon className="w-5 h-5" />
              Kế hoạch {currentQuarter?.quarter || ''}
            </h2>
            {currentQuarter ? (
              <>
                {currentQuarter.goals.length ? (
                  <ul className="space-y-1.5 m-0 pl-4 text-sm text-[var(--text-secondary)] list-disc">
                    {currentQuarter.goals.map((g, i) => (
                      <li key={i} className="leading-snug">
                        {g.text}
                      </li>
                    ))}
                  </ul>
                ) : (
                  <p className="text-sm text-[var(--text-muted)] m-0">Chưa có mục tiêu.</p>
                )}
                {currentQuarter.studying.map((s, i) => {
                  const hub = s.notePath ? notesByPath[s.notePath] : null
                  const totalQ = hub ? hub.checklists.length : 0
                  const doneQ = hub
                    ? hub.checklists.filter((c) => isChecklistChecked(hub.path, c.index, c.checkedInFile)).length
                    : 0
                  const content = (
                    <>
                      <div className="flex items-center justify-between text-sm font-extrabold">
                        <span>{s.label}</span>
                        {s.routePath && <ArrowRight className="w-4 h-4" />}
                      </div>
                      {totalQ > 0 && (
                        <div className="text-xs text-[var(--text-muted)] flex items-center gap-1.5 font-medium">
                          <VerzolCheckBadgeIcon className="w-4 h-4" />
                          {doneQ}/{totalQ} câu đã đúc kết
                        </div>
                      )}
                    </>
                  )
                  return s.routePath ? (
                    <Link
                      key={i}
                      to={s.routePath}
                      className="block p-3 rounded-xl bg-[var(--bg-subtle)] hover:bg-[var(--vk-ice-soft)] text-[var(--vk-cobalt)] space-y-1 transition-colors"
                    >
                      {content}
                    </Link>
                  ) : (
                    <div key={i} className="p-3 rounded-xl bg-[var(--bg-subtle)] space-y-1">
                      {content}
                    </div>
                  )
                })}
              </>
            ) : (
              <p className="text-sm text-[var(--text-muted)] m-0">Chưa có kế hoạch quý.</p>
            )}
          </section>
        </div>
      </div>
    </div>
  )
}
