import React, { useEffect, useLayoutEffect, useRef, useState } from 'react'
import { Link, useNavigate, useParams } from 'react-router-dom'
import {
  ChevronLeft,
  ChevronRight,
  Columns2,
  ListChecks,
  Maximize2,
  Menu,
} from 'lucide-react'
import { useApp } from '../context/AppContext'
import { MarkdownView } from '../components/MarkdownView'
import { SqlLabPane } from '../components/SqlLabPane'
import { TextLabPane } from '../components/TextLabPane'
import { LessonSummaryRail } from '../components/LessonSummaryRail'
import { QuizPanel } from '../components/QuizPanel'
import { LessonPicker } from '../components/LessonPicker'
import {
  VerzolCheckBadgeIcon,
  VerzolMoonIcon,
  VerzolNotebookPawIcon,
  VerzolQuizBoltIcon,
  VerzolSearchIcon,
  VerzolSunIcon,
} from '../components/VerzolIcons'

export function CourseStudioPage({ onOpenSidebar }: { onOpenSidebar?: () => void }) {
  const { courseSlug, lessonId } = useParams<{ courseSlug: string; lessonId: string }>()
  const navigate = useNavigate()
  const {
    data,
    notesByPath,
    theme,
    toggleTheme,
    setSearchOpen,
    progress,
    toggleLessonCompleted,
  } = useApp()

  const [leftTab, setLeftTab] = useState<'theory' | 'quiz'>('theory')
  const [layoutMode, setLayoutMode] = useState<'split' | 'reading' | 'lab'>('split')
  const [splitPct, setSplitPct] = useState<number>(() => {
    try {
      const v = Number(window.localStorage.getItem('vk-studio-split'))
      return v >= 30 && v <= 72 ? v : 53
    } catch {
      return 53
    }
  })
  // Phones and small tablets show one pane at a time instead of a cramped split.
  const [mobilePane, setMobilePane] = useState<'lesson' | 'lab'>('lesson')
  const splitPctRef = useRef(splitPct)
  splitPctRef.current = splitPct
  const [requestedLabTab, setRequestedLabTab] = useState<'editor' | 'schema' | 'full-files' | null>(null)
  const draggingRef = useRef(false)
  const containerRef = useRef<HTMLDivElement | null>(null)
  // Each left tab keeps its own scroll position; the shared scroll box used to
  // open the Quiz halfway down because it kept the lesson's offset.
  const leftScrollRef = useRef<HTMLDivElement | null>(null)
  const tabScrollRef = useRef<Record<'theory' | 'quiz', number>>({ theory: 0, quiz: 0 })

  const switchLeftTab = (tab: 'theory' | 'quiz') => {
    if (tab === leftTab) return
    tabScrollRef.current[leftTab] = leftScrollRef.current?.scrollTop ?? 0
    setLeftTab(tab)
  }

  useLayoutEffect(() => {
    if (leftScrollRef.current) leftScrollRef.current.scrollTop = tabScrollRef.current[leftTab]
  }, [leftTab])

  useEffect(() => {
    tabScrollRef.current = { theory: 0, quiz: 0 }
    if (leftScrollRef.current) leftScrollRef.current.scrollTop = 0
    setLeftTab('theory')
    setRequestedLabTab(null)
    setMobilePane('lesson')
  }, [courseSlug, lessonId])

  useEffect(() => {
    const onMouseMove = (e: MouseEvent) => {
      if (!draggingRef.current || !containerRef.current) return
      const rect = containerRef.current.getBoundingClientRect()
      const pct = ((e.clientX - rect.left) / rect.width) * 100
      setSplitPct(Math.min(72, Math.max(30, pct)))
    }
    const onMouseUp = () => {
      if (draggingRef.current) {
        try {
          window.localStorage.setItem('vk-studio-split', String(Math.round(splitPctRef.current)))
        } catch {
          /* per-browser convenience only */
        }
      }
      draggingRef.current = false
      document.body.style.cursor = ''
      document.body.style.userSelect = ''
    }
    window.addEventListener('mousemove', onMouseMove)
    window.addEventListener('mouseup', onMouseUp)
    return () => {
      window.removeEventListener('mousemove', onMouseMove)
      window.removeEventListener('mouseup', onMouseUp)
    }
  }, [])

  if (!data) return null

  const course = data.courses.find((c) => c.slug === courseSlug)
  const lessonIdx = course ? course.lessons.findIndex((l) => l.id === lessonId) : -1
  const lesson = course && lessonIdx >= 0 ? course.lessons[lessonIdx] : null
  const note = lesson ? notesByPath[lesson.notePath] : null

  if (!course || !lesson || !note) {
    return (
      <div className="p-12 text-center space-y-3">
        <h1 className="text-xl font-extrabold">Không tìm thấy bài học</h1>
        <Link to="/courses" className="text-sm font-bold text-[#1e4db7] hover:underline">
          ← Về danh sách khóa học
        </Link>
      </div>
    )
  }

  const lessonKey = `${course.slug}/${lesson.id}`
  const isCompleted = Boolean(progress.completedLessons[lessonKey])
  const prevLesson = lessonIdx > 0 ? course.lessons[lessonIdx - 1] : null
  const nextLesson = lessonIdx < course.lessons.length - 1 ? course.lessons[lessonIdx + 1] : null
  const hubNote = course.hubNotePath ? notesByPath[course.hubNotePath] : null
  const hasLab = Boolean(lesson.lab)
  const isSqlLab = lesson.lab?.ext === 'sql'

  return (
    <div className="h-full flex flex-col bg-[var(--bg-app)]">
      <div className="h-1.5 w-full vk-tie-stripe shrink-0" />
      {/* Clean Studio Top Bar */}
      <header className="h-14 px-4 border-b border-[var(--border-subtle)] bg-[var(--bg-surface)] flex items-center justify-between gap-3 shrink-0">
        <div className="flex items-center gap-2.5 min-w-0">
          <button
            type="button"
            onClick={onOpenSidebar}
            title="Mở menu"
            className="lg:hidden p-1.5 rounded-xl hover:bg-[var(--bg-subtle)] flex items-center gap-1.5 cursor-pointer"
          >
            <img
              src={`${import.meta.env.BASE_URL}verzol/avatars/Verzol-avatar-cam-chuot.png`}
              alt="Verzol"
              className="w-7 h-7 rounded-lg border-2 border-[#0b2240]"
            />
            <Menu className="w-4.5 h-4.5 text-[var(--text-secondary)]" />
          </button>

          <Link
            to="/courses"
            className="text-sm font-bold text-[var(--text-muted)] hover:text-[#1e4db7] hidden sm:inline truncate"
          >
            {course.title}
          </Link>
          <span className="text-slate-300 dark:text-slate-700 hidden sm:inline">/</span>

          <LessonPicker course={course} lesson={lesson} />

          <div className="hidden md:flex items-center gap-1 ml-1">
            <button
              type="button"
              disabled={!prevLesson}
              onClick={() => prevLesson && navigate(prevLesson.routePath)}
              className="p-1.5 rounded-lg border border-[var(--border-subtle)] disabled:opacity-35 hover:bg-[var(--bg-subtle)] cursor-pointer"
              title="Bài trước"
            >
              <ChevronLeft className="w-4 h-4" />
            </button>
            <button
              type="button"
              disabled={!nextLesson}
              onClick={() => nextLesson && navigate(nextLesson.routePath)}
              className="p-1.5 rounded-lg border border-[var(--border-subtle)] disabled:opacity-35 hover:bg-[var(--bg-subtle)] cursor-pointer"
              title="Bài tiếp"
            >
              <ChevronRight className="w-4 h-4" />
            </button>
          </div>
        </div>

        <div className="flex items-center gap-2 shrink-0">
          {hasLab && (
            <div className="hidden lg:inline-flex rounded-xl border border-[var(--border-subtle)] p-0.5 bg-[var(--bg-subtle)] text-[13px]">
              <button
                type="button"
                onClick={() => setLayoutMode('reading')}
                className={`px-2.5 py-1 rounded-lg font-semibold cursor-pointer flex items-center gap-1.5 ${
                  layoutMode === 'reading' ? 'bg-[var(--bg-surface)] shadow-2xs text-[#1e4db7] dark:text-blue-400' : 'text-[var(--text-muted)]'
                }`}
              >
                <VerzolNotebookPawIcon className="w-4 h-4" />
                <span>Đọc</span>
              </button>
              <button
                type="button"
                onClick={() => setLayoutMode('split')}
                className={`px-2.5 py-1 rounded-lg font-semibold cursor-pointer flex items-center gap-1.5 ${
                  layoutMode === 'split' ? 'bg-[var(--bg-surface)] shadow-2xs text-[#1e4db7] dark:text-blue-400' : 'text-[var(--text-muted)]'
                }`}
              >
                <Columns2 className="w-3.5 h-3.5" />
                <span>Chia đôi</span>
              </button>
              <button
                type="button"
                onClick={() => setLayoutMode('lab')}
                className={`px-2.5 py-1 rounded-lg font-semibold cursor-pointer flex items-center gap-1.5 ${
                  layoutMode === 'lab' ? 'bg-[var(--bg-surface)] shadow-2xs text-[#1e4db7] dark:text-blue-400' : 'text-[var(--text-muted)]'
                }`}
              >
                <Maximize2 className="w-3.5 h-3.5" />
                <span>Chỉ Lab</span>
              </button>
            </div>
          )}

          <button
            type="button"
            onClick={() => toggleLessonCompleted(lessonKey)}
            className={`px-3 py-1.5 rounded-xl text-[13px] font-bold flex items-center gap-1.5 cursor-pointer border-2 transition-colors ${
              isCompleted
                ? 'bg-emerald-600 text-white border-emerald-700'
                : 'bg-[var(--bg-surface)] text-[var(--text-primary)] border-[var(--border-subtle)] hover:border-emerald-500'
            }`}
          >
            <VerzolCheckBadgeIcon className="w-4.5 h-4.5" />
            <span className="hidden sm:inline">{isCompleted ? 'Đã xong' : 'Xong bài'}</span>
          </button>

          <button
            type="button"
            onClick={() => setSearchOpen(true)}
            title="Tìm kiếm (Ctrl+K)"
            className="lg:hidden p-1.5 rounded-xl border border-[var(--border-subtle)] text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)] cursor-pointer"
          >
            <VerzolSearchIcon className="w-5 h-5" />
          </button>

          <button
            type="button"
            onClick={toggleTheme}
            title="Sáng / Tối"
            className="lg:hidden p-1.5 rounded-xl border border-[var(--border-subtle)] text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)] cursor-pointer"
          >
            {theme === 'dark' ? <VerzolSunIcon className="w-5 h-5" /> : <VerzolMoonIcon className="w-5 h-5" />}
          </button>
        </div>
      </header>

      {hasLab && (
        <div
          role="tablist"
          aria-label="Chọn khung"
          className="lg:hidden flex border-b border-[var(--border-subtle)] bg-[var(--bg-surface)] shrink-0"
        >
          {([
            ['lesson', 'Bài giảng & Quiz'],
            ['lab', isSqlLab ? 'SQL Lab' : 'Bài tập Lab'],
          ] as const).map(([pane, label]) => (
            <button
              key={pane}
              type="button"
              role="tab"
              aria-selected={mobilePane === pane}
              onClick={() => setMobilePane(pane)}
              className={`flex-1 py-2.5 text-sm font-bold border-b-2 cursor-pointer ${
                mobilePane === pane
                  ? 'border-[var(--vk-cobalt)] text-[var(--vk-cobalt)]'
                  : 'border-transparent text-[var(--text-muted)]'
              }`}
            >
              {label}
            </button>
          ))}
        </div>
      )}

      {/* Split Workspace */}
      <div ref={containerRef} className="flex-1 flex flex-col lg:flex-row min-h-0 overflow-hidden">
        {layoutMode !== 'lab' && (
          <div
            style={
              hasLab && layoutMode === 'split'
                ? { width: `${splitPct}%` }
                : { width: '100%' }
            }
            className={`h-full flex flex-col min-h-0 max-lg:!w-full bg-[var(--bg-surface)] ${
              hasLab && mobilePane !== 'lesson' ? 'max-lg:hidden' : ''
            }`}
          >
            {/* Crisp Tabs */}
            <div className="px-6 pt-3 border-b border-[var(--border-subtle)] bg-[var(--bg-subtle)]/50 flex items-center justify-between gap-2 shrink-0">
              <div className="flex items-center gap-5">
                <button
                  type="button"
                  onClick={() => switchLeftTab('theory')}
                  className={`pb-3 text-sm font-bold border-b-2 flex items-center gap-1.5 cursor-pointer transition-colors ${
                    leftTab === 'theory'
                      ? 'border-[#1e4db7] text-[#1e4db7] dark:text-blue-400 dark:border-blue-400'
                      : 'border-transparent text-[var(--text-muted)] hover:text-[var(--text-primary)]'
                  }`}
                >
                  <VerzolNotebookPawIcon className="w-4.5 h-4.5" />
                  <span>Bài giảng</span>
                </button>

                {lesson.quiz && (
                  <button
                    type="button"
                    onClick={() => switchLeftTab('quiz')}
                    className={`pb-3 text-sm font-bold border-b-2 flex items-center gap-1.5 cursor-pointer transition-colors ${
                      leftTab === 'quiz'
                        ? 'border-[#1e4db7] text-[#1e4db7] dark:text-blue-400 dark:border-blue-400'
                        : 'border-transparent text-[var(--text-muted)] hover:text-[var(--text-primary)]'
                    }`}
                  >
                    <VerzolQuizBoltIcon className="w-4.5 h-4.5" />
                    <span>Quiz ({lesson.quiz.questions.length})</span>
                  </button>
                )}
              </div>

              {hubNote && (
                <Link
                  to={hubNote.routePath}
                  className="pb-2.5 text-[13px] font-bold text-[var(--text-muted)] hover:text-[#1e4db7] dark:hover:text-blue-400 flex items-center gap-1"
                >
                  <ListChecks className="w-4 h-4" />
                  <span className="hidden sm:inline">Hub Note ↗</span>
                </Link>
              )}
            </div>

            {/* Detailed Lesson Content (100% preserved!) */}
            <div ref={leftScrollRef} className="flex-1 overflow-y-auto px-6 md:px-8 py-7 pb-24">
              <div className={!hasLab || layoutMode === 'reading' ? 'max-w-3xl mx-auto' : 'max-w-none kb-prose-split'}>
                {leftTab === 'theory' ? (
                  <div className="space-y-6">
                    <div>
                      <div className="text-xs font-extrabold uppercase tracking-wider text-[#1e4db7] dark:text-blue-400 mb-1.5">
                        Bài {String(lesson.number).padStart(2, '0')}
                      </div>
                      <h1 className="text-2xl md:text-[28px] font-extrabold leading-tight">
                        {lesson.title}
                      </h1>
                    </div>

                    <MarkdownView
                      note={note}
                      onOpenLabFile={() => {
                        if (layoutMode === 'reading') setLayoutMode('split')
                        setMobilePane('lab')
                        setRequestedLabTab('full-files')
                      }}
                    />

                    {lesson.quiz && (
                      <div className="p-5 rounded-2xl border-2 border-[#cde3fa] dark:border-blue-900/60 bg-[#eaf5ff]/60 dark:bg-blue-950/20 flex items-center justify-between gap-4">
                        <div className="text-sm font-semibold">
                          {hasLab
                            ? `Làm xong Lab rồi? Thử sức với ${lesson.quiz.questions.length} câu Quiz nhé!`
                            : `Đọc xong bài rồi? Thử sức với ${lesson.quiz.questions.length} câu Quiz nhé!`}
                        </div>
                        <button
                          type="button"
                          onClick={() => switchLeftTab('quiz')}
                          className="px-4 py-2 rounded-xl text-sm vk-btn-primary shrink-0 cursor-pointer"
                        >
                          Mở Quiz →
                        </button>
                      </div>
                    )}
                  </div>
                ) : (
                  lesson.quiz && <QuizPanel lessonKey={lessonKey} quiz={lesson.quiz} />
                )}
              </div>
            </div>
          </div>
        )}

        {hasLab && layoutMode === 'split' && (
          <div
            onMouseDown={() => {
              draggingRef.current = true
              document.body.style.cursor = 'col-resize'
              document.body.style.userSelect = 'none'
            }}
            title="Kéo để thay đổi độ rộng"
            className="hidden lg:flex w-1.5 bg-[var(--border-subtle)] hover:bg-[#1e4db7] cursor-col-resize items-center justify-center transition-colors shrink-0"
          />
        )}

        {hasLab && lesson.lab && layoutMode !== 'reading' && (
          <div
            style={layoutMode === 'split' ? { width: `${100 - splitPct}%` } : { width: '100%' }}
            className={`h-full min-h-[420px] max-lg:!w-full ${mobilePane !== 'lab' ? 'max-lg:hidden' : ''}`}
          >
            {isSqlLab ? (
              <SqlLabPane
                courseSlug={course.slug}
                lessonId={lesson.id}
                lab={lesson.lab}
                requestedTab={requestedLabTab}
              />
            ) : (
              <TextLabPane
                courseSlug={course.slug}
                lessonId={lesson.id}
                lab={lesson.lab}
                requestedTab={requestedLabTab}
              />
            )}
          </div>
        )}

        {!hasLab && leftTab === 'theory' && (
          <LessonSummaryRail
            note={note}
            quiz={lesson.quiz}
            hubNote={hubNote}
            onOpenQuiz={() => switchLeftTab('quiz')}
          />
        )}
      </div>
    </div>
  )
}
