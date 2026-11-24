import React from 'react'
import { Link } from 'react-router-dom'
import { ArrowRight } from 'lucide-react'
import { useApp } from '../context/AppContext'
import { DomainBadge, StatusBadge } from '../components/Badges'
import {
  VerzolBoneIcon,
  VerzolCheckBadgeIcon,
  VerzolFlameIcon,
  VerzolGradCapIcon,
  VerzolGraphPawIcon,
  VerzolNotebookPawIcon,
  VerzolSqlLabIcon,
  VerzolTargetIcon,
} from '../components/VerzolIcons'

function heroCopyByHour(): { headline: string; subtitle: string } {
  const h = new Date().getHours()
  if (h < 12) {
    return {
      headline: 'Chào buổi sáng, cày SQL thôi!',
      subtitle: 'Khởi động nhẹ 1 bài Lab rồi tự đúc kết vào sổ tay nhé.',
    }
  }
  if (h < 18) {
    return {
      headline: 'Buổi chiều năng suất nhé!',
      subtitle: 'Mở phòng Lab gõ vài truy vấn thực chiến cùng Verzol nào.',
    }
  }
  return {
    headline: 'Tối nay tập trung 25 phút nhé!',
    subtitle: 'Chốt gọn 1 bài học chất lượng rồi cho Verzol nghỉ ngơi.',
  }
}

export function DashboardPage() {
  const { data, notesByPath, progress, studiedToday, isChecklistChecked, triggerBuddy } = useApp()
  if (!data) return null

  const baseUrl = import.meta.env.BASE_URL
  const hero = heroCopyByHour()

  const primaryNotes = data.notes.filter((n) => n.lang === 'vi' && n.type !== 'lesson')
  const totalLessons = data.courses.reduce((acc, c) => acc + c.lessons.length, 0)
  const completedLessonsCount = Object.values(progress.completedLessons).filter(Boolean).length

  const totalLabTasks = data.courses.reduce(
    (acc, c) => acc + c.lessons.reduce((s, l) => s + (l.lab?.tasks.length || 0), 0),
    0
  )
  const solvedExCount = Object.values(progress.solvedExercises).filter(Boolean).length

  const totalHubQuestions = primaryNotes.reduce((acc, n) => acc + n.checklists.length, 0)
  const checkedHubQuestions = primaryNotes.reduce(
    (acc, n) =>
      acc +
      n.checklists.filter((item) => isChecklistChecked(n.path, item.index, item.checkedInFile)).length,
    0
  )

  const recentNotes = [...data.notes]
    .filter((n) => n.lang === 'vi')
    .sort((a, b) => b.updated.localeCompare(a.updated) || a.title.localeCompare(b.title))
    .slice(0, 5)

  const currentQuarter = data.roadmap[0]
  const lessonPct = totalLessons > 0 ? Math.round((completedLessonsCount / totalLessons) * 100) : 0
  const labPct = totalLabTasks > 0 ? Math.round((solvedExCount / totalLabTasks) * 100) : 0
  const hubPct = totalHubQuestions > 0 ? Math.round((checkedHubQuestions / totalHubQuestions) * 100) : 0

  const domainStats = [
    { id: 'data-engineering', label: 'Data Engineering', dot: 'bg-blue-500' },
    { id: 'banking', label: 'Banking', dot: 'bg-emerald-500' },
    { id: 'project-management', label: 'Project Mgmt', dot: 'bg-amber-500' },
    { id: 'english-teaching', label: 'English Teaching', dot: 'bg-purple-500' },
  ].map((d) => ({
    ...d,
    count: primaryNotes.filter((n) => n.domain === d.id).length,
  }))

  return (
    <div className="w-full max-w-[1660px] mx-auto px-5 md:px-7 py-5 md:py-6 pb-20 space-y-5">
      {/* Wide, Tightly Proportioned Hero Banner */}
      <div className="vk-card vk-stagger-1 overflow-hidden border-2 border-[#0b2240] dark:border-blue-500/50">
        <div className="h-2.5 w-full vk-tie-stripe" />
        <div className="px-6 py-4 md:px-7 md:py-5 bg-gradient-to-br from-[#eaf5ff] via-white to-[#fff2ee] dark:from-[#0f213d] dark:via-[#0e1a2f] dark:to-[#241826] flex flex-col lg:flex-row items-center justify-between gap-5">
          <div className="flex flex-col sm:flex-row items-center gap-5 min-w-0 text-center sm:text-left">
            <button
              type="button"
              onClick={() =>
                triggerBuddy({
                  mood: 'waving',
                  pose: 'proud',
                  text: 'Gâu! Bấm "Học tiếp SQL" bên phải để vào việc luôn nha anh!',
                  durationMs: 5000,
                })
              }
              title="Chào Verzol!"
              className="shrink-0 cursor-pointer focus:outline-none group"
            >
              <img
                src={`${baseUrl}verzol/mascot/Verzol-cam-chuot-toan-than.png`}
                alt="Verzol mascot"
                className="w-24 h-24 md:w-26 md:h-26 object-contain vk-mascot-bob group-hover:scale-106 transition-transform drop-shadow-[0_6px_10px_rgba(11,34,64,0.18)]"
              />
            </button>

            <div className="space-y-2 min-w-0">
              <div className="flex items-center justify-center sm:justify-start gap-2 flex-wrap">
                <span className="inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full text-xs font-extrabold vk-peach-pill">
                  <VerzolFlameIcon className="w-4 h-4" />
                  <span>{studiedToday ? `Chuỗi ${progress.streakDays} ngày` : 'Hôm nay chưa học'}</span>
                </span>
                <span className="inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full text-xs font-extrabold bg-white dark:bg-slate-900 text-[#1e4db7] dark:text-blue-300 border border-[#0b2240]/20 dark:border-blue-800">
                  <VerzolBoneIcon className="w-4 h-4" />
                  <span>{progress.bones} Xương</span>
                </span>
              </div>

              <h1 className="text-2xl md:text-[30px] font-extrabold leading-tight tracking-[-0.025em] text-[#0b2240] dark:text-white m-0">
                {hero.headline}
              </h1>
              <p className="text-[15px] text-[var(--text-secondary)] leading-snug m-0">
                {hero.subtitle}
              </p>
            </div>
          </div>

          <div className="flex items-center gap-3 shrink-0 flex-wrap justify-center">
            <Link
              to="/courses/sql-for-analytics/01-select-filtering-null-logic"
              className="px-5 py-2.5 rounded-xl text-sm md:text-[15px] vk-btn-primary flex items-center gap-2"
            >
              <VerzolGradCapIcon className="w-5.5 h-5.5" />
              <span>Học tiếp SQL</span>
              <ArrowRight className="w-4 h-4" />
            </Link>
            <Link
              to="/graph"
              className="px-4 py-2.5 rounded-xl text-sm md:text-[15px] font-bold bg-white dark:bg-slate-800 border-2 border-[#0b2240] dark:border-slate-600 text-[#0b2240] dark:text-slate-100 hover:bg-slate-50 dark:hover:bg-slate-700 flex items-center gap-2 transition-transform hover:-translate-y-0.5"
            >
              <VerzolGraphPawIcon className="w-5 h-5" />
              <span>Bản đồ</span>
            </Link>
          </div>
        </div>
      </div>

      {/* Zero-Waste Horizontal KPI Stat Strip */}
      <div className="grid grid-cols-2 xl:grid-cols-4 gap-4 vk-stagger-2">
        <div className="vk-card px-4 py-3.5 md:px-5 md:py-4 flex items-center gap-4">
          <span className="w-12 h-12 rounded-2xl bg-blue-50 dark:bg-blue-950/60 flex items-center justify-center shrink-0">
            <VerzolGradCapIcon className="w-7.5 h-7.5" />
          </span>
          <div className="min-w-0 flex-1 space-y-1.5">
            <div className="flex items-baseline justify-between gap-2">
              <span className="text-xs font-bold uppercase tracking-wide text-[var(--text-muted)]">Bài hoàn thành</span>
              <span className="text-xs font-extrabold text-[#1e4db7] dark:text-blue-400">{lessonPct}%</span>
            </div>
            <div className="text-2xl md:text-[28px] font-extrabold leading-none tracking-tight vk-heading">
              {completedLessonsCount}
              <span className="text-sm font-semibold text-slate-400 ml-1">/ {totalLessons}</span>
            </div>
            <div className="h-1.5 rounded-full bg-slate-100 dark:bg-slate-800 overflow-hidden">
              <div className="h-full bg-[#1e4db7] rounded-full transition-all duration-500" style={{ width: `${lessonPct}%` }} />
            </div>
          </div>
        </div>

        <div className="vk-card px-4 py-3.5 md:px-5 md:py-4 flex items-center gap-4">
          <span className="w-12 h-12 rounded-2xl bg-emerald-50 dark:bg-emerald-950/60 flex items-center justify-center shrink-0">
            <VerzolSqlLabIcon className="w-7.5 h-7.5" />
          </span>
          <div className="min-w-0 flex-1 space-y-1.5">
            <div className="flex items-baseline justify-between gap-2">
              <span className="text-xs font-bold uppercase tracking-wide text-[var(--text-muted)]">Lab đã giải</span>
              <span className="text-xs font-extrabold text-emerald-600 dark:text-emerald-400">{labPct}%</span>
            </div>
            <div className="text-2xl md:text-[28px] font-extrabold leading-none tracking-tight vk-heading">
              {solvedExCount}
              <span className="text-sm font-semibold text-slate-400 ml-1">/ {totalLabTasks}</span>
            </div>
            <div className="h-1.5 rounded-full bg-slate-100 dark:bg-slate-800 overflow-hidden">
              <div className="h-full bg-emerald-500 rounded-full transition-all duration-500" style={{ width: `${labPct}%` }} />
            </div>
          </div>
        </div>

        <div className="vk-card px-4 py-3.5 md:px-5 md:py-4 flex items-center gap-4">
          <span className="w-12 h-12 rounded-2xl bg-[#fff1ed] dark:bg-orange-950/50 flex items-center justify-center shrink-0">
            <VerzolFlameIcon className="w-7.5 h-7.5" />
          </span>
          <div className="min-w-0 flex-1 space-y-1.5">
            <div className="flex items-baseline justify-between gap-2">
              <span className="text-xs font-bold uppercase tracking-wide text-[var(--text-muted)]">Câu đã đúc kết</span>
              <span className="text-xs font-extrabold text-[#e05d44] dark:text-[#ff9b85]">{hubPct}%</span>
            </div>
            <div className="text-2xl md:text-[28px] font-extrabold leading-none tracking-tight vk-heading">
              {checkedHubQuestions}
              <span className="text-sm font-semibold text-slate-400 ml-1">/ {totalHubQuestions}</span>
            </div>
            <div className="h-1.5 rounded-full bg-slate-100 dark:bg-slate-800 overflow-hidden">
              <div className="h-full bg-[#ff9b85] rounded-full transition-all duration-500" style={{ width: `${hubPct}%` }} />
            </div>
          </div>
        </div>

        <Link
          to="/section/knowledge"
          className="vk-card vk-card-interactive px-4 py-3.5 md:px-5 md:py-4 flex items-center gap-4"
        >
          <span className="w-12 h-12 rounded-2xl bg-indigo-50 dark:bg-indigo-950/60 flex items-center justify-center shrink-0">
            <VerzolNotebookPawIcon className="w-7.5 h-7.5" />
          </span>
          <div className="min-w-0 flex-1 space-y-1">
            <div className="flex items-baseline justify-between gap-2">
              <span className="text-xs font-bold uppercase tracking-wide text-[var(--text-muted)]">Kho ghi chú</span>
              <span className="text-xs font-bold text-[#1e4db7] dark:text-blue-400">Mở →</span>
            </div>
            <div className="text-2xl md:text-[28px] font-extrabold leading-none tracking-tight vk-heading">
              {primaryNotes.length}
              <span className="text-xs font-semibold tracking-normal text-slate-400 ml-1.5">bản gốc</span>
            </div>
            <div className="text-xs text-[var(--text-muted)] truncate">
              {data.graph.edges.length} liên kết chéo
            </div>
          </div>
        </Link>
      </div>

      {/* Balanced 12-Column Workspace: Left (Courses + Recent Notes) / Right (Quarterly Plan + Domains) */}
      <div className="grid grid-cols-1 xl:grid-cols-12 gap-5 items-start vk-stagger-3">
        {/* Left 8 Columns */}
        <div className="xl:col-span-8 space-y-5">
          <div className="space-y-3">
            <div className="flex items-center justify-between">
              <h2 className="text-lg md:text-xl font-extrabold tracking-tight m-0">
                Khóa học thực hành
              </h2>
              <Link to="/courses" className="text-sm font-bold text-[#1e4db7] dark:text-blue-400 hover:underline">
                Tất cả ({data.courses.length}) →
              </Link>
            </div>

            <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
              {data.courses.map((course) => {
                const done = course.lessons.filter(
                  (l) => progress.completedLessons[`${course.slug}/${l.id}`]
                ).length
                const pct = course.lessons.length ? Math.round((done / course.lessons.length) * 100) : 0
                const firstLesson = course.lessons[0]

                return (
                  <div
                    key={course.slug}
                    className="vk-card vk-card-interactive p-5 flex flex-col justify-between gap-4"
                  >
                    <div className="space-y-2">
                      <div className="flex items-center justify-between text-xs font-bold text-[var(--text-muted)]">
                        <span>{course.lessons.length} bài · {course.estimatedHours} giờ</span>
                        <span className="px-2 py-0.5 rounded-full bg-blue-50 dark:bg-blue-950/60 text-[#1e4db7] dark:text-blue-300">
                          {done}/{course.lessons.length} ({pct}%)
                        </span>
                      </div>
                      <h3 className="font-extrabold text-lg m-0 leading-snug">
                        {course.title}
                      </h3>
                      <p className="text-sm text-[var(--text-secondary)] line-clamp-2 m-0 leading-relaxed">
                        {course.description}
                      </p>
                    </div>

                    <div className="space-y-3">
                      <div className="h-2.5 rounded-full bg-slate-100 dark:bg-slate-800 overflow-hidden border border-slate-200/80 dark:border-slate-700">
                        <div
                          className="h-full bg-gradient-to-r from-[#1e4db7] to-[#3b82f6] rounded-full transition-[width] duration-500 ease-out"
                          style={{ width: `${pct}%` }}
                        />
                      </div>
                      {firstLesson && (
                        <Link
                          to={firstLesson.routePath}
                          className="w-full py-2 px-4 rounded-xl text-sm vk-btn-primary flex items-center justify-center gap-2"
                        >
                          <span>{done > 0 ? 'Học tiếp' : 'Bắt đầu'}</span>
                          <ArrowRight className="w-4 h-4" />
                        </Link>
                      )}
                    </div>
                  </div>
                )
              })}
            </div>
          </div>

          {/* Recent Notes directly visible above/near the fold */}
          <div className="space-y-3">
            <div className="flex items-center justify-between">
              <h2 className="text-lg md:text-xl font-extrabold tracking-tight m-0">
                Mới cập nhật
              </h2>
              <Link to="/section/knowledge" className="text-sm font-bold text-[#1e4db7] dark:text-blue-400 hover:underline">
                Kho tri thức →
              </Link>
            </div>

            <div className="vk-card divide-y divide-[var(--border-subtle)] overflow-hidden">
              {recentNotes.map((note) => (
                <Link
                  key={note.path}
                  to={note.routePath}
                  className="px-5 py-3 flex flex-col sm:flex-row sm:items-center justify-between gap-2.5 hover:bg-[var(--bg-subtle)] transition-colors"
                >
                  <div className="min-w-0 space-y-0.5">
                    <div className="flex items-center gap-2 flex-wrap">
                      <span className="font-bold text-[15px] text-[var(--text-primary)]">{note.title}</span>
                      {note.translationPath && (
                        <span className="px-1.5 py-0.5 rounded text-[10px] font-bold bg-purple-50 text-purple-700 dark:bg-purple-950/60 dark:text-purple-300 border border-purple-200 dark:border-purple-800">
                          EN
                        </span>
                      )}
                    </div>
                    {note.summary && (
                      <p className="text-[13px] text-[var(--text-muted)] line-clamp-1 m-0">{note.summary}</p>
                    )}
                  </div>

                  <div className="flex items-center gap-2 shrink-0">
                    <DomainBadge domain={note.domain} />
                    <StatusBadge status={note.status} />
                    <span className="text-xs text-[var(--text-muted)] font-mono ml-0.5">{note.updated.slice(5)}</span>
                  </div>
                </Link>
              ))}
            </div>
          </div>
        </div>

        {/* Right 4 Columns: Quarterly Plan + Domain Distribution (No empty void below!) */}
        <div className="xl:col-span-4 space-y-5">
          <div className="space-y-3">
            <h2 className="text-lg md:text-xl font-extrabold tracking-tight m-0 flex items-center gap-2">
              <VerzolTargetIcon className="w-5.5 h-5.5" />
              <span>Kế hoạch {currentQuarter?.quarter || ''}</span>
            </h2>

            <div className="vk-card p-5 space-y-4">
              {currentQuarter ? (
                <>
                  <div>
                    <div className="text-[11px] font-extrabold uppercase tracking-wider text-[var(--text-muted)] mb-2">
                      Mục tiêu trọng tâm
                    </div>
                    {currentQuarter.goals.length ? (
                      <ul className="space-y-1.5 m-0 pl-4 text-sm text-[var(--text-secondary)] list-disc">
                        {currentQuarter.goals.map((g, i) => (
                          <li key={i} className="leading-snug">{g.text}</li>
                        ))}
                      </ul>
                    ) : (
                      <p className="text-sm text-slate-400 m-0">Chưa có mục tiêu.</p>
                    )}
                  </div>

                  <div className="pt-3.5 border-t border-[var(--border-subtle)]">
                    <div className="text-[11px] font-extrabold uppercase tracking-wider text-[var(--text-muted)] mb-2">
                      Đang cày
                    </div>
                    <div className="space-y-2.5">
                      {currentQuarter.studying.map((s, i) => {
                        const hub = s.notePath ? notesByPath[s.notePath] : null
                        const totalQ = hub ? hub.checklists.length : 0
                        const doneQ = hub
                          ? hub.checklists.filter((c) => isChecklistChecked(hub.path, c.index, c.checkedInFile)).length
                          : 0
                        return (
                          <div key={i} className="p-3 rounded-xl bg-[var(--bg-subtle)] space-y-1.5">
                            {s.routePath ? (
                              <Link
                                to={s.routePath}
                                className="text-sm font-extrabold text-[#1e4db7] dark:text-blue-400 hover:underline flex items-center justify-between"
                              >
                                <span>{s.label}</span>
                                <ArrowRight className="w-4 h-4" />
                              </Link>
                            ) : (
                              <div className="text-sm font-bold">{s.label}</div>
                            )}
                            {totalQ > 0 && (
                              <div className="text-xs text-[var(--text-muted)] flex items-center justify-between font-medium">
                                <span className="inline-flex items-center gap-1.5">
                                  <VerzolCheckBadgeIcon className="w-4 h-4" />
                                  {doneQ}/{totalQ} câu đúc kết
                                </span>
                                <span className="font-bold">{Math.round((doneQ / totalQ) * 100)}%</span>
                              </div>
                            )}
                          </div>
                        )
                      })}
                    </div>
                  </div>
                </>
              ) : (
                <p className="text-sm text-slate-500 m-0">Chưa có kế hoạch quý.</p>
              )}
            </div>
          </div>

          {/* Domain Snapshot Card fills right column cleanly */}
          <div className="space-y-3">
            <h2 className="text-lg md:text-xl font-extrabold tracking-tight m-0">
              Theo chuyên ngành
            </h2>
            <div className="vk-card p-4 grid grid-cols-2 gap-2.5">
              {domainStats.map((d) => (
                <Link
                  key={d.id}
                  to={`/section/knowledge?domain=${d.id}`}
                  className="p-3 rounded-xl bg-[var(--bg-subtle)] hover:bg-[#eaf5ff] dark:hover:bg-blue-950/40 transition-colors space-y-1"
                >
                  <div className="flex items-center justify-between">
                    <span className={`w-2.5 h-2.5 rounded-full ${d.dot}`} />
                    <span className="text-base font-extrabold vk-heading">{d.count}</span>
                  </div>
                  <div className="text-xs font-semibold text-[var(--text-secondary)] truncate">
                    {d.label}
                  </div>
                </Link>
              ))}
            </div>
          </div>
        </div>
      </div>
    </div>
  )
}
