import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { useLocation, useNavigate } from 'react-router-dom'
import {
  ArrowRight,
  BellOff,
  Lock,
  Play,
  Square,
  Unlock,
  X,
} from 'lucide-react'
import { useApp } from '../context/AppContext'
import type { BuddyMood, BuddyTalkPose, QuizQuestion } from '../types'
import {
  VerzolBoneIcon,
  VerzolFlameIcon,
  VerzolQuizBoltIcon,
  VerzolSparkleTipIcon,
  VerzolTimerIcon,
} from './VerzolIcons'

const WITTY_TIPS = [
  "Coi chừng: `WHERE status <> 'cancelled'` sẽ làm rơi sạch các dòng `NULL` đó anh!",
  "Trên Postgres, gọi alias của `SELECT` trong `WHERE` là báo lỗi liền — bọc `CTE` nhé anh!",
  "Phân trang `LIMIT` nhớ thêm `PRIMARY KEY` cuối `ORDER BY` kẻo dòng nhảy loạn nha!",
  "Đọc 10 trang không bằng tự tóm tắt 3 dòng vào Hub Note (+3 Xương)!",
  "Cẩn thận chia số nguyên: `75 / 100` ra `0` đó, nhớ chia `100.0` nha anh!",
]

export function VerzolBuddy() {
  const {
    data,
    notesByPath,
    progress,
    studiedToday,
    buddyMood,
    buddyEvent,
    dismissBuddySpeech,
    triggerBuddy,
    awardBones,
    updateBuddyPrefs,
    isChecklistChecked,
  } = useApp()
  const navigate = useNavigate()
  const location = useLocation()

  const [panelOpen, setPanelOpen] = useState(false)
  const [patrolRightPx, setPatrolRightPx] = useState(24)
  const [patrolWalkMood, setPatrolWalkMood] = useState<'running-left' | 'running-right' | null>(null)
  const [isSleepingIdle, setIsSleepingIdle] = useState(false)

  // In Course Studio the lesson fills the left and the SQL results fill the bottom
  // right, so on desktop Buddy shrinks and docks in the empty part of the sidebar
  // rail, and stops patrolling. Speech bubbles open just right of the rail.
  const isStudio = /^\/courses\/[^/]+\/[^/]+/.test(location.pathname)
  const dockInRail = isStudio && typeof window !== 'undefined' && window.innerWidth >= 1024
  // Small screens get the compact sprite so it covers less of the content.
  const compactSprite = dockInRail || (typeof window !== 'undefined' && window.innerWidth < 640)
  const spriteDock = dockInRail ? { left: 4, bottom: 150 } : { left: 16 }
  const popupDock = dockInRail ? { left: 76, bottom: 170 } : { left: 16 }

  // Pomodoro 25m state
  const [pomoSecondsLeft, setPomoSecondsLeft] = useState<number | null>(null)
  const [pomoRunning, setPomoRunning] = useState(false)

  // 15s Pop-Quiz state
  const [popQuiz, setPopQuiz] = useState<{
    courseTitle: string
    question: QuizQuestion
    selected: string
    checked: boolean
    correct: boolean
  } | null>(null)

  useEffect(() => {
    setPanelOpen(false)
  }, [location.pathname])

  const idleTimeoutRef = useRef<number | null>(null)
  const baseUrl = import.meta.env.BASE_URL

  const { muted, lockPosition } = progress.buddyPrefs

  // Ultra-concise Smart Nudge (10–16 words max!)
  const smartNudge = useMemo(() => {
    if (!data) {
      return {
        text: 'Đang mở Studio cho anh đây!',
        pose: 'talk' as BuddyTalkPose,
        ctaLabel: undefined,
        ctaRoute: undefined,
      }
    }

    const sqlCourse = data.courses.find((c) => c.slug === 'sql-for-analytics') || data.courses[0]
    const lesson1 = sqlCourse?.lessons[0]
    const hub = notesByPath['10-knowledge/data-engineering/sql-for-analytics.md']

    const solvedLabCount = lesson1?.lab
      ? lesson1.lab.tasks.filter((_, i) => progress.solvedExercises[`${sqlCourse.slug}/${lesson1.id}#${i}`]).length
      : 0
    const totalLabCount = lesson1?.lab?.tasks.length || 0

    const checkedHubCount = hub
      ? hub.checklists.filter((c) => isChecklistChecked(hub.path, c.index, c.checkedInFile)).length
      : 0

    if (!studiedToday) {
      return {
        text: 'Hôm nay em chưa có cục xương nào! Mở hàng 1 bài Lab SQL nha anh?',
        pose: 'talk' as BuddyTalkPose,
        ctaLabel: 'Cày Bài 01',
        ctaRoute: lesson1?.routePath || '/courses',
      }
    }

    if (lesson1 && solvedLabCount < totalLabCount) {
      return {
        text: `Đang vào phom! Xong ${solvedLabCount}/${totalLabCount} Lab rồi, dứt điểm Bài ${solvedLabCount + 1} (+2 Xương) luôn anh!`,
        pose: 'proud' as BuddyTalkPose,
        ctaLabel: `Làm Bài ${solvedLabCount + 1}`,
        ctaRoute: lesson1.routePath,
      }
    }

    if (hub && checkedHubCount === 0) {
      return {
        text: 'Code mượt rồi mà Hub Note vẫn 0 câu đúc kết kìa! Qua ghi nhanh 3 dòng nha!',
        pose: 'oops' as BuddyTalkPose,
        ctaLabel: 'Mở Hub Note',
        ctaRoute: hub.routePath,
      }
    }

    const tip = WITTY_TIPS[(progress.bones + progress.streakDays) % WITTY_TIPS.length]
    return {
      text: tip,
      pose: 'think' as BuddyTalkPose,
      ctaLabel: 'Mở Bản đồ',
      ctaRoute: '/graph',
    }
  }, [data, notesByPath, progress.solvedExercises, progress.bones, progress.streakDays, studiedToday, isChecklistChecked])

  // Initial welcome greeting once data loads
  const greetedRef = useRef(false)
  useEffect(() => {
    if (!data || greetedRef.current || muted) return
    greetedRef.current = true
    const timer = window.setTimeout(() => {
      triggerBuddy({
        mood: studiedToday ? 'waving' : 'waiting',
        pose: smartNudge.pose,
        text: smartNudge.text,
        ctaLabel: smartNudge.ctaLabel,
        ctaRoute: smartNudge.ctaRoute,
        durationMs: 9000,
      })
    }, 900)
    return () => window.clearTimeout(timer)
  }, [data, muted, studiedToday, smartNudge, triggerBuddy])

  // Inactivity detector -> curls up sleeping after 90s idle
  useEffect(() => {
    if (muted) return
    const resetIdle = () => {
      setIsSleepingIdle((wasSleeping) => {
        if (wasSleeping) {
          triggerBuddy({
            mood: 'waving',
            pose: 'oops',
            text: 'Á ngủ quên mất! Anh quay lại rồi, chiến tiếp thôi!',
            durationMs: 5500,
          })
        }
        return false
      })
      if (idleTimeoutRef.current) window.clearTimeout(idleTimeoutRef.current)
      idleTimeoutRef.current = window.setTimeout(() => {
        if (!pomoRunning && !panelOpen) {
          setIsSleepingIdle(true)
        }
      }, 90_000)
    }

    resetIdle()
    const events = ['mousemove', 'keydown', 'scroll', 'mousedown'] as const
    events.forEach((ev) => window.addEventListener(ev, resetIdle, { passive: true }))
    return () => {
      if (idleTimeoutRef.current) window.clearTimeout(idleTimeoutRef.current)
      events.forEach((ev) => window.removeEventListener(ev, resetIdle))
    }
  }, [muted, pomoRunning, panelOpen, triggerBuddy])

  // Patrol Walk along the bottom edge every ~32 seconds
  useEffect(() => {
    if (muted || lockPosition || panelOpen || isSleepingIdle || isStudio) {
      setPatrolRightPx(24)
      setPatrolWalkMood(null)
      return
    }
    const interval = window.setInterval(() => {
      if (window.innerWidth < 900) return
      const maxOffset = Math.min(340, Math.floor(window.innerWidth * 0.26))
      const nextRight = Math.floor(24 + Math.random() * maxOffset)
      setPatrolRightPx((prev) => {
        const delta = Math.abs(nextRight - prev)
        if (delta < 45) return prev
        setPatrolWalkMood(nextRight > prev ? 'running-left' : 'running-right')
        const duration = Math.min(2600, Math.max(1100, delta * 9))
        window.setTimeout(() => setPatrolWalkMood(null), duration)
        return nextRight
      })
    }, 32_000)
    return () => window.clearInterval(interval)
  }, [muted, lockPosition, panelOpen, isSleepingIdle, isStudio])

  // Pomodoro countdown ticker
  useEffect(() => {
    if (!pomoRunning || pomoSecondsLeft === null) return
    if (pomoSecondsLeft <= 0) {
      setPomoRunning(false)
      setPomoSecondsLeft(null)
      awardBones(5, true)
      triggerBuddy({
        mood: 'jumping',
        pose: 'proud',
        text: 'Trọn vẹn 25 phút tập trung (+5 Xương)! Đứng dậy uống miếng nước nha anh!',
        durationMs: 10_000,
      })
      return
    }
    const t = window.setTimeout(() => {
      setPomoSecondsLeft((s) => (s !== null ? s - 1 : null))
    }, 1000)
    return () => window.clearTimeout(t)
  }, [pomoRunning, pomoSecondsLeft, awardBones, triggerBuddy])

  const startRandomPopQuiz = useCallback(() => {
    if (!data) return
    const pool: Array<{ courseTitle: string; q: QuizQuestion }> = []
    for (const c of data.courses) {
      for (const l of c.lessons) {
        if (l.quiz) {
          for (const q of l.quiz.questions) {
            if (q.type === 'single_choice' || q.type === 'true_false' || q.type === 'short_answer') {
              pool.push({ courseTitle: `${c.title} · Bài ${l.number}`, q })
            }
          }
        }
      }
    }
    if (!pool.length) return
    const pick = pool[Math.floor(Math.random() * pool.length)]
    setPopQuiz({
      courseTitle: pick.courseTitle,
      question: pick.q,
      selected: '',
      checked: false,
      correct: false,
    })
    setPanelOpen(true)
    dismissBuddySpeech()
  }, [data, dismissBuddySpeech])

  const submitPopQuiz = () => {
    if (!popQuiz || !popQuiz.selected.trim()) return
    const q = popQuiz.question
    let isRight = false
    if (q.type === 'short_answer') {
      const accepted = Array.isArray(q.answer) ? q.answer : [q.answer]
      isRight = accepted.some((a) => String(a).trim().toLowerCase() === popQuiz.selected.trim().toLowerCase())
    } else {
      isRight = String(popQuiz.selected) === String(q.answer)
    }
    setPopQuiz({ ...popQuiz, checked: true, correct: isRight })
    if (isRight) {
      awardBones(2)
      triggerBuddy({ mood: 'jumping', durationMs: 3200 })
    } else {
      triggerBuddy({ mood: 'failed', durationMs: 3200 })
    }
  }

  const activeMood: BuddyMood = useMemo(() => {
    if (patrolWalkMood) return patrolWalkMood
    if (buddyMood !== 'idle') return buddyMood
    if (pomoRunning) return 'running'
    if (isSleepingIdle) return 'sleeping'
    if (!studiedToday) return 'waiting'
    return 'idle'
  }, [patrolWalkMood, buddyMood, pomoRunning, isSleepingIdle, studiedToday])

  const formatMmSs = (sec: number) => {
    const m = Math.floor(sec / 60)
    const s = sec % 60
    return `${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`
  }

  if (muted) {
    return (
      <button
        type="button"
        onClick={() => updateBuddyPrefs({ muted: false })}
        title="Gọi cún Verzol dậy đồng hành"
        className="fixed bottom-4 right-4 z-60 flex items-center gap-2 px-3.5 py-2 rounded-full bg-[var(--bg-surface)] border-2 border-[#0b2240] dark:border-slate-700 shadow-md hover:scale-105 transition-transform cursor-pointer"
      >
        <img
          src={`${baseUrl}verzol/avatars/Verzol-avatar-cam-chuot.png`}
          alt="Verzol"
          className="w-7 h-7 rounded-full object-cover"
        />
        <span className="text-sm font-bold">Gọi Verzol</span>
      </button>
    )
  }

  const portraitPose: BuddyTalkPose = popQuiz
    ? popQuiz.checked
      ? popQuiz.correct
        ? 'proud'
        : 'oops'
      : 'think'
    : buddyEvent?.pose || smartNudge.pose

  return (
    <>
      {/* Companion Hub Popover */}
      {panelOpen && (
        <div
          style={isStudio ? popupDock : { right: Math.max(16, Math.min(patrolRightPx, window.innerWidth - 400)) }}
          className="fixed bottom-28 z-70 w-[375px] max-w-[calc(100vw-2rem)] rounded-2xl border-2 border-[#0b2240] dark:border-blue-500/60 bg-[var(--bg-surface)] shadow-2xl overflow-hidden vk-speech-pop"
        >
          <div className="h-2.5 w-full vk-tie-stripe" />

          <div className="p-4 bg-[#eaf5ff] dark:bg-[#132544] border-b border-[var(--border-subtle)] flex items-center gap-3.5">
            <img
              src={`${baseUrl}verzol/talk/base-${portraitPose}.png`}
              alt="Verzol pose"
              className="w-16 h-20 object-contain shrink-0 drop-shadow-sm"
            />
            <div className="min-w-0 flex-1 space-y-2">
              <div className="flex items-center justify-between">
                <span className="font-extrabold text-base text-[#0b2240] dark:text-white vk-heading">
                  Verzol đồng hành
                </span>
                <button
                  type="button"
                  onClick={() => {
                    setPanelOpen(false)
                    setPopQuiz(null)
                  }}
                  className="p-1 rounded-lg text-slate-500 hover:bg-white/60 dark:hover:bg-slate-800 cursor-pointer"
                >
                  <X className="w-4.5 h-4.5" />
                </button>
              </div>

              <div className="flex items-center gap-2 flex-wrap text-xs font-extrabold">
                <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full vk-peach-pill">
                  <VerzolFlameIcon className="w-4 h-4" />
                  {progress.streakDays} ngày
                </span>
                <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full bg-white dark:bg-slate-900 text-[#1e4db7] dark:text-blue-300 border border-blue-200 dark:border-blue-800">
                  <VerzolBoneIcon className="w-4 h-4" />
                  {progress.bones} Xương
                </span>
              </div>
            </div>
          </div>

          <div className="p-4 space-y-3.5 max-h-[56vh] overflow-y-auto">
            {popQuiz ? (
              <div className="space-y-3">
                <div className="flex items-center justify-between text-xs font-bold text-[#1e4db7] dark:text-blue-400">
                  <span>Đố nhanh · {popQuiz.courseTitle}</span>
                  <button
                    type="button"
                    onClick={() => setPopQuiz(null)}
                    className="text-slate-400 hover:text-slate-600 cursor-pointer"
                  >
                    Đóng
                  </button>
                </div>

                <p className="text-sm font-semibold leading-snug">
                  {popQuiz.question.prompt}
                </p>

                {popQuiz.question.type === 'short_answer' ? (
                  <input
                    type="text"
                    disabled={popQuiz.checked}
                    value={popQuiz.selected}
                    onChange={(e) => setPopQuiz({ ...popQuiz, selected: e.target.value })}
                    onKeyDown={(e) => {
                      if (e.key === 'Enter') submitPopQuiz()
                    }}
                    placeholder="Nhập đáp án..."
                    className="w-full px-3.5 py-2 rounded-xl border-2 border-[var(--border-subtle)] bg-[var(--bg-subtle)] text-sm font-mono"
                  />
                ) : (
                  <div className="space-y-1.5">
                    {Object.entries(popQuiz.question.options || {}).map(([k, v]) => (
                      <label
                        key={k}
                        className={`flex items-start gap-2.5 p-2.5 rounded-xl border text-xs leading-snug cursor-pointer ${
                          popQuiz.selected === k
                            ? 'border-blue-600 bg-blue-50/70 dark:bg-blue-950/40'
                            : 'border-[var(--border-subtle)]'
                        }`}
                      >
                        <input
                          type="radio"
                          name="pop-q"
                          disabled={popQuiz.checked}
                          checked={popQuiz.selected === k}
                          onChange={() => setPopQuiz({ ...popQuiz, selected: k })}
                          className="mt-0.5"
                        />
                        <span>
                          <strong className="uppercase font-mono mr-1">{k}.</strong>
                          {v}
                        </span>
                      </label>
                    ))}
                  </div>
                )}

                {!popQuiz.checked ? (
                  <button
                    type="button"
                    onClick={submitPopQuiz}
                    className="w-full py-2.5 rounded-xl text-sm vk-btn-primary cursor-pointer"
                  >
                    Chốt đáp án
                  </button>
                ) : (
                  <div className="space-y-2">
                    <div
                      className={`p-3 rounded-xl text-xs leading-relaxed border ${
                        popQuiz.correct
                          ? 'bg-emerald-50 border-emerald-300 text-emerald-900 dark:bg-emerald-950/40 dark:border-emerald-800 dark:text-emerald-200'
                          : 'bg-rose-50 border-rose-300 text-rose-900 dark:bg-rose-950/40 dark:border-rose-800 dark:text-rose-200'
                      }`}
                    >
                      <strong>
                        {popQuiz.correct
                          ? 'Chuẩn luôn (+2 Xương)!'
                          : `Tiếc quá, đáp án là ${String(popQuiz.question.answer).toUpperCase()}!`}
                      </strong>
                      <div className="mt-1 opacity-90">{popQuiz.question.explanation}</div>
                    </div>
                    <button
                      type="button"
                      onClick={startRandomPopQuiz}
                      className="w-full py-2 rounded-xl text-xs font-bold bg-[var(--bg-subtle)] hover:opacity-90 cursor-pointer"
                    >
                      Câu tiếp →
                    </button>
                  </div>
                )}
              </div>
            ) : (
              <>
                <div className="p-3.5 rounded-xl bg-[var(--bg-subtle)] border border-[var(--border-subtle)] space-y-3">
                  <p className="text-sm font-medium leading-snug">
                    "{smartNudge.text}"
                  </p>
                  {smartNudge.ctaRoute && (
                    <button
                      type="button"
                      onClick={() => {
                        setPanelOpen(false)
                        navigate(smartNudge.ctaRoute!)
                      }}
                      className="w-full py-2.5 px-4 rounded-xl text-sm vk-btn-primary flex items-center justify-center gap-1.5 cursor-pointer"
                    >
                      <span>{smartNudge.ctaLabel}</span>
                      <ArrowRight className="w-4 h-4" />
                    </button>
                  )}
                </div>

                <div className="grid grid-cols-2 gap-2.5">
                  {!pomoRunning ? (
                    <button
                      type="button"
                      onClick={() => {
                        setPomoSecondsLeft(25 * 60)
                        setPomoRunning(true)
                        setPanelOpen(false)
                        triggerBuddy({
                          mood: 'running',
                          pose: 'proud',
                          text: 'Bắt đầu 25 phút tập trung! Em bấm giờ rồi, chiến thôi anh!',
                          durationMs: 5500,
                        })
                      }}
                      className="p-3 rounded-xl border-2 border-[var(--border-subtle)] hover:border-[var(--vk-cobalt)] bg-[var(--bg-surface)] text-left space-y-1 cursor-pointer transition-colors"
                    >
                      <div className="flex items-center gap-1.5 text-sm font-extrabold text-[#1e4db7] dark:text-blue-400 vk-heading">
                        <VerzolTimerIcon className="w-5 h-5" />
                        <span>Focus 25p</span>
                      </div>
                      <div className="text-xs text-[var(--text-muted)] font-medium">+5 Xương</div>
                    </button>
                  ) : (
                    <button
                      type="button"
                      onClick={() => {
                        setPomoRunning(false)
                        setPomoSecondsLeft(null)
                      }}
                      className="p-3 rounded-xl border-2 border-rose-300 dark:border-rose-800 bg-rose-50/70 dark:bg-rose-950/30 text-left space-y-1 cursor-pointer"
                    >
                      <div className="flex items-center gap-1.5 text-sm font-extrabold text-rose-600 dark:text-rose-400">
                        <Square className="w-3.5 h-3.5 fill-current" />
                        <span>Dừng ({formatMmSs(pomoSecondsLeft || 0)})</span>
                      </div>
                      <div className="text-xs text-slate-500">Huỷ phiên</div>
                    </button>
                  )}

                  <button
                    type="button"
                    onClick={startRandomPopQuiz}
                    className="p-3 rounded-xl border-2 border-[var(--border-subtle)] hover:border-[var(--vk-cobalt)] bg-[var(--bg-surface)] text-left space-y-1 cursor-pointer transition-colors"
                  >
                    <div className="flex items-center gap-1.5 text-sm font-extrabold text-[#b83b24] dark:text-[#ffb2a0] vk-heading">
                      <VerzolQuizBoltIcon className="w-5 h-5" />
                      <span>Đố nhanh</span>
                    </div>
                    <div className="text-xs text-[var(--text-muted)] font-medium">15 giây · +2 Xương</div>
                  </button>
                </div>

                <button
                  type="button"
                  onClick={() => {
                    const msg = WITTY_TIPS[Math.floor(Math.random() * WITTY_TIPS.length)]
                    setPanelOpen(false)
                    triggerBuddy({
                      mood: 'waving',
                      pose: 'talk',
                      text: msg,
                      durationMs: 7500,
                    })
                  }}
                  className="w-full py-2 px-3 rounded-xl text-xs font-bold text-[var(--text-secondary)] bg-[var(--bg-subtle)] hover:opacity-90 flex items-center justify-center gap-1.5 cursor-pointer"
                >
                  <VerzolSparkleTipIcon className="w-4.5 h-4.5" />
                  <span>Xin 1 mẹo SQL ngẫu nhiên</span>
                </button>
              </>
            )}
          </div>

          <div className="px-4 py-2.5 bg-[var(--bg-subtle)] border-t border-[var(--border-subtle)] flex items-center justify-between text-xs font-semibold text-[var(--text-muted)]">
            <button
              type="button"
              onClick={() => updateBuddyPrefs({ lockPosition: !lockPosition })}
              className="inline-flex items-center gap-1.5 hover:text-[var(--text-primary)] cursor-pointer"
            >
              {lockPosition ? <Lock className="w-3.5 h-3.5" /> : <Unlock className="w-3.5 h-3.5" />}
              <span>{lockPosition ? 'Đứng yên' : 'Chạy tự do'}</span>
            </button>

            <button
              type="button"
              onClick={() => {
                setPanelOpen(false)
                updateBuddyPrefs({ muted: true })
              }}
              className="inline-flex items-center gap-1.5 hover:text-rose-600 cursor-pointer"
            >
              <BellOff className="w-3.5 h-3.5" />
              <span>Tạm ẩn</span>
            </button>
          </div>
        </div>
      )}

      {/* Punchy 14px Floating Speech Bubble */}
      {!panelOpen && buddyEvent?.text && (
        <div
          style={isStudio ? popupDock : { right: Math.max(16, Math.min(patrolRightPx, window.innerWidth - 355)) }}
          className="fixed bottom-27 z-60 w-[330px] max-w-[calc(100vw-2rem)] rounded-2xl border-2 border-[#0b2240] dark:border-blue-400/70 bg-[var(--bg-surface)] p-4 shadow-xl vk-speech-pop"
        >
          <button
            type="button"
            onClick={dismissBuddySpeech}
            className="absolute top-2.5 right-2.5 p-1 rounded-md text-slate-400 hover:text-slate-700 cursor-pointer"
          >
            <X className="w-4 h-4" />
          </button>
          <div className="text-xs font-extrabold uppercase tracking-wider text-[#1e4db7] dark:text-blue-400 mb-1">
            Verzol
          </div>
          <p className="text-sm font-medium text-[var(--text-primary)] leading-snug pr-4">
            {buddyEvent.text}
          </p>
          {buddyEvent.ctaRoute && (
            <button
              type="button"
              onClick={() => {
                const target = buddyEvent.ctaRoute!
                dismissBuddySpeech()
                navigate(target)
              }}
              className="mt-3 px-3.5 py-1.5 rounded-xl text-xs vk-btn-primary inline-flex items-center gap-1.5 cursor-pointer"
            >
              <Play className="w-3 h-3 fill-current" />
              <span>{buddyEvent.ctaLabel || 'Mở ngay'}</span>
            </button>
          )}
        </div>
      )}

      {/* Living Animated Verzol Sprite */}
      <div
        style={
          isStudio
            ? spriteDock
            : {
                right: patrolRightPx,
                transition: patrolWalkMood ? 'right 1.8s linear' : 'right 0.3s ease',
              }
        }
        className={`fixed bottom-2 z-60 flex flex-col select-none ${isStudio ? 'items-start' : 'items-end'} ${isStudio && !dockInRail ? 'hidden' : ''}`}
      >
        {pomoRunning && pomoSecondsLeft !== null && (
          <button
            type="button"
            onClick={() => setPanelOpen((v) => !v)}
            className="mb-1 px-3 py-1 rounded-full bg-[#0b2240] text-white border border-blue-400 text-xs font-mono font-bold flex items-center gap-1.5 shadow-md cursor-pointer"
          >
            <span className="w-2 h-2 rounded-full bg-[#ff9b85] animate-ping" />
            <span>{formatMmSs(pomoSecondsLeft)}</span>
          </button>
        )}

        <button
          type="button"
          onClick={() => {
            dismissBuddySpeech()
            setPanelOpen((v) => !v)
          }}
          title="Trò chuyện cùng Verzol"
          className="relative group cursor-pointer focus:outline-none"
        >
          {activeMood === 'sleeping' && (
            <span className="absolute -top-2 right-2 font-extrabold text-sm text-blue-600 dark:text-blue-300 vk-zzz pointer-events-none">
              Zzz...
            </span>
          )}

          {!studiedToday && !panelOpen && (
            <span className="absolute top-1 right-1 w-3.5 h-3.5 rounded-full bg-[#ff9b85] border-2 border-[#0b2240] animate-bounce" />
          )}

          <img
            src={`${baseUrl}verzol/animations/${activeMood}.webp`}
            alt="Verzol Buddy"
            className={`${compactSprite ? 'w-14 h-16' : 'w-22 h-24'} object-contain drop-shadow-[0_4px_8px_rgba(11,34,64,0.28)] group-hover:scale-108 transition-transform`}
          />
        </button>
      </div>
    </>
  )
}
