import React, { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState } from 'react'
import type { BuddyEvent, BuddyMood, BuddyPreferences, KBData, KBNote, LearningProgress, QuizAttempt } from '../types'

const PROGRESS_KEY = 'verzol_kb_progress_v1'
const THEME_KEY = 'verzol_kb_theme'

const DEFAULT_PREFS: BuddyPreferences = {
  muted: false,
  lockPosition: false,
}

const EMPTY_PROGRESS: LearningProgress = {
  completedLessons: {},
  solvedExercises: {},
  sqlDrafts: {},
  checkedQuestions: {},
  quizHistory: {},
  bookmarks: {},
  bones: 0,
  streakDays: 0,
  lastStudyDate: null,
  pomodoroSessions: 0,
  buddyPrefs: DEFAULT_PREFS,
}

function localTodayIso(): string {
  const d = new Date()
  const yyyy = d.getFullYear()
  const mm = String(d.getMonth() + 1).padStart(2, '0')
  const dd = String(d.getDate()).padStart(2, '0')
  return `${yyyy}-${mm}-${dd}`
}

function yesterdayIso(): string {
  const d = new Date()
  d.setDate(d.getDate() - 1)
  const yyyy = d.getFullYear()
  const mm = String(d.getMonth() + 1).padStart(2, '0')
  const dd = String(d.getDate()).padStart(2, '0')
  return `${yyyy}-${mm}-${dd}`
}

function bumpStudyReward(prev: LearningProgress, bonusBones: number): Pick<LearningProgress, 'bones' | 'streakDays' | 'lastStudyDate'> {
  const today = localTodayIso()
  let nextStreak = prev.streakDays || 0
  if (prev.lastStudyDate !== today) {
    if (prev.lastStudyDate === yesterdayIso()) {
      nextStreak = nextStreak + 1
    } else {
      nextStreak = 1
    }
  }
  return {
    bones: (prev.bones || 0) + Math.max(0, bonusBones),
    streakDays: nextStreak,
    lastStudyDate: today,
  }
}

interface AppContextValue {
  data: KBData | null
  notesByPath: Record<string, KBNote>
  loading: boolean
  error: string | null
  theme: 'light' | 'dark'
  toggleTheme: () => void
  searchOpen: boolean
  setSearchOpen: (open: boolean) => void
  progress: LearningProgress
  studiedToday: boolean
  toggleLessonCompleted: (lessonKey: string) => void
  toggleExerciseSolved: (exKey: string, forceValue?: boolean) => void
  saveSqlDraft: (exKey: string, sql: string) => void
  toggleNoteChecklist: (notePath: string, itemIdx: number, defaultChecked: boolean) => void
  isChecklistChecked: (notePath: string, itemIdx: number, defaultChecked: boolean) => boolean
  recordQuizAttempt: (lessonKey: string, score: number, total: number) => void
  toggleBookmark: (notePath: string) => void
  awardBones: (amount: number, incrementPomodoro?: boolean) => void
  updateBuddyPrefs: (patch: Partial<BuddyPreferences>) => void
  buddyMood: BuddyMood
  buddyEvent: BuddyEvent | null
  dismissBuddySpeech: () => void
  triggerBuddy: (ev: BuddyEvent) => void
  exportProgressJson: () => string
  importProgressJson: (raw: string) => boolean
}

const AppContext = createContext<AppContextValue | null>(null)

function loadProgress(): LearningProgress {
  try {
    const raw = localStorage.getItem(PROGRESS_KEY)
    if (!raw) return EMPTY_PROGRESS
    const parsed = JSON.parse(raw)
    return {
      completedLessons: parsed.completedLessons || {},
      solvedExercises: parsed.solvedExercises || {},
      sqlDrafts: parsed.sqlDrafts || {},
      checkedQuestions: parsed.checkedQuestions || {},
      quizHistory: parsed.quizHistory || {},
      bookmarks: parsed.bookmarks || {},
      bones: typeof parsed.bones === 'number' ? parsed.bones : 0,
      streakDays: typeof parsed.streakDays === 'number' ? parsed.streakDays : 0,
      lastStudyDate: parsed.lastStudyDate || null,
      pomodoroSessions: typeof parsed.pomodoroSessions === 'number' ? parsed.pomodoroSessions : 0,
      buddyPrefs: { ...DEFAULT_PREFS, ...(parsed.buddyPrefs || {}) },
    }
  } catch {
    return EMPTY_PROGRESS
  }
}

export function AppProvider({ children }: { children: React.ReactNode }) {
  const [data, setData] = useState<KBData | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [searchOpen, setSearchOpen] = useState(false)
  const [progress, setProgress] = useState<LearningProgress>(() => loadProgress())
  const [theme, setTheme] = useState<'light' | 'dark'>(() => {
    const saved = localStorage.getItem(THEME_KEY)
    if (saved === 'dark' || saved === 'light') return saved
    return window.matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light'
  })

  const [buddyMood, setBuddyMood] = useState<BuddyMood>('waving')
  const [buddyEvent, setBuddyEvent] = useState<BuddyEvent | null>(null)
  const moodTimerRef = useRef<number | null>(null)

  const triggerBuddy = useCallback((ev: BuddyEvent) => {
    setBuddyMood(ev.mood)
    if (ev.text) {
      setBuddyEvent(ev)
    }
    if (moodTimerRef.current) window.clearTimeout(moodTimerRef.current)
    const dur = ev.durationMs ?? (ev.text ? 9000 : 2800)
    moodTimerRef.current = window.setTimeout(() => {
      setBuddyMood('idle')
      if (ev.text) {
        setBuddyEvent((curr) => (curr === ev ? null : curr))
      }
    }, dur)
  }, [])

  const dismissBuddySpeech = useCallback(() => {
    setBuddyEvent(null)
  }, [])

  useEffect(() => {
    const root = document.documentElement
    root.classList.toggle('dark', theme === 'dark')
    localStorage.setItem(THEME_KEY, theme)
  }, [theme])

  useEffect(() => {
    try {
      localStorage.setItem(PROGRESS_KEY, JSON.stringify(progress))
    } catch {
      // ignore storage quota errors
    }
  }, [progress])

  const fetchData = useCallback(async () => {
    try {
      const url = `${import.meta.env.BASE_URL}kb-data.json?t=${Date.now()}`
      const res = await fetch(url)
      if (!res.ok) throw new Error(`HTTP ${res.status} khi tải kb-data.json`)
      const json: KBData = await res.json()
      setData(json)
      setError(null)
    } catch (err) {
      setError(err instanceof Error ? err.message : String(err))
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => {
    fetchData()
    if (import.meta.hot) {
      import.meta.hot.on('kb-data-updated', () => {
        fetchData()
      })
    }
  }, [fetchData])

  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') {
        e.preventDefault()
        setSearchOpen((prev) => !prev)
      }
    }
    window.addEventListener('keydown', onKeyDown)
    return () => window.removeEventListener('keydown', onKeyDown)
  }, [])

  const notesByPath = useMemo(() => {
    const map: Record<string, KBNote> = {}
    if (data) {
      for (const n of data.notes) map[n.path] = n
    }
    return map
  }, [data])

  const studiedToday = progress.lastStudyDate === localTodayIso()

  const toggleTheme = useCallback(() => {
    setTheme((prev) => (prev === 'light' ? 'dark' : 'light'))
  }, [])

  const awardBones = useCallback((amount: number, incrementPomodoro = false) => {
    setProgress((prev) => ({
      ...prev,
      ...bumpStudyReward(prev, amount),
      pomodoroSessions: prev.pomodoroSessions + (incrementPomodoro ? 1 : 0),
    }))
  }, [])

  const updateBuddyPrefs = useCallback((patch: Partial<BuddyPreferences>) => {
    setProgress((prev) => ({
      ...prev,
      buddyPrefs: { ...prev.buddyPrefs, ...patch },
    }))
  }, [])

  const toggleLessonCompleted = useCallback(
    (lessonKey: string) => {
      setProgress((prev) => {
        const nextVal = !prev.completedLessons[lessonKey]
        const reward = nextVal ? bumpStudyReward(prev, 4) : {}
        if (nextVal) {
          triggerBuddy({
            mood: 'review',
            pose: 'proud',
            text: 'Xong thêm 1 bài (+4 Xương)! Nhớ ghé Hub Note đúc kết vài dòng nhé anh!',
            durationMs: 7000,
          })
        }
        return {
          ...prev,
          ...reward,
          completedLessons: {
            ...prev.completedLessons,
            [lessonKey]: nextVal,
          },
        }
      })
    },
    [triggerBuddy]
  )

  const toggleExerciseSolved = useCallback(
    (exKey: string, forceValue?: boolean) => {
      setProgress((prev) => {
        const nextVal = forceValue !== undefined ? forceValue : !prev.solvedExercises[exKey]
        const reward = nextVal && !prev.solvedExercises[exKey] ? bumpStudyReward(prev, 2) : {}
        if (nextVal && !prev.solvedExercises[exKey]) {
          triggerBuddy({
            mood: 'jumping',
            pose: 'proud',
            text: 'Quá gọn! Xử đẹp 1 bài Lab, cộng ngay +2 Xương!',
            durationMs: 6000,
          })
        }
        return {
          ...prev,
          ...reward,
          solvedExercises: {
            ...prev.solvedExercises,
            [exKey]: nextVal,
          },
        }
      })
    },
    [triggerBuddy]
  )

  const saveSqlDraft = useCallback((exKey: string, sql: string) => {
    setProgress((prev) => ({
      ...prev,
      sqlDrafts: {
        ...prev.sqlDrafts,
        [exKey]: sql,
      },
    }))
  }, [])

  const isChecklistChecked = useCallback(
    (notePath: string, itemIdx: number, defaultChecked: boolean) => {
      const key = `${notePath}#${itemIdx}`
      if (key in progress.checkedQuestions) return progress.checkedQuestions[key]
      return defaultChecked
    },
    [progress.checkedQuestions]
  )

  const toggleNoteChecklist = useCallback(
    (notePath: string, itemIdx: number, defaultChecked: boolean) => {
      const key = `${notePath}#${itemIdx}`
      setProgress((prev) => {
        const current = key in prev.checkedQuestions ? prev.checkedQuestions[key] : defaultChecked
        const nextVal = !current
        const reward = nextVal ? bumpStudyReward(prev, 3) : {}
        if (nextVal) {
          triggerBuddy({
            mood: 'review',
            pose: 'proud',
            text: 'Chất lượng (+3 Xương)! Tự đúc kết thế này mới nhớ lâu thật sự!',
            durationMs: 6000,
          })
        }
        return {
          ...prev,
          ...reward,
          checkedQuestions: {
            ...prev.checkedQuestions,
            [key]: nextVal,
          },
        }
      })
    },
    [triggerBuddy]
  )

  const recordQuizAttempt = useCallback(
    (lessonKey: string, score: number, total: number) => {
      const attempt: QuizAttempt = {
        score,
        total,
        timestamp: new Date().toISOString(),
      }
      setProgress((prev) => {
        const existing = prev.quizHistory[lessonKey] || []
        const autoComplete = score === total ? { [lessonKey]: true } : {}
        const reward = bumpStudyReward(prev, score === total ? 5 : 2)
        return {
          ...prev,
          ...reward,
          completedLessons: {
            ...prev.completedLessons,
            ...autoComplete,
          },
          quizHistory: {
            ...prev.quizHistory,
            [lessonKey]: [attempt, ...existing].slice(0, 10),
          },
        }
      })
      if (score === total) {
        triggerBuddy({
          mood: 'jumping',
          pose: 'proud',
          text: `Tuyệt đối ${score}/${total} câu (+5 Xương)! Không trượt phát nào!`,
          durationMs: 7000,
        })
      } else {
        triggerBuddy({
          mood: 'thinking',
          pose: 'talk',
          text: `Đạt ${score}/${total} câu (+2 Xương)! Xem lại câu sai rồi phục thù nhé anh.`,
          durationMs: 7000,
        })
      }
    },
    [triggerBuddy]
  )

  const toggleBookmark = useCallback((notePath: string) => {
    setProgress((prev) => ({
      ...prev,
      bookmarks: {
        ...prev.bookmarks,
        [notePath]: !prev.bookmarks[notePath],
      },
    }))
  }, [])

  const exportProgressJson = useCallback(() => {
    return JSON.stringify(progress, null, 2)
  }, [progress])

  const importProgressJson = useCallback((raw: string) => {
    try {
      const parsed = JSON.parse(raw)
      if (typeof parsed !== 'object' || !parsed) return false
      setProgress({
        completedLessons: parsed.completedLessons || {},
        solvedExercises: parsed.solvedExercises || {},
        sqlDrafts: parsed.sqlDrafts || {},
        checkedQuestions: parsed.checkedQuestions || {},
        quizHistory: parsed.quizHistory || {},
        bookmarks: parsed.bookmarks || {},
        bones: typeof parsed.bones === 'number' ? parsed.bones : 0,
        streakDays: typeof parsed.streakDays === 'number' ? parsed.streakDays : 0,
        lastStudyDate: parsed.lastStudyDate || null,
        pomodoroSessions: typeof parsed.pomodoroSessions === 'number' ? parsed.pomodoroSessions : 0,
        buddyPrefs: { ...DEFAULT_PREFS, ...(parsed.buddyPrefs || {}) },
      })
      return true
    } catch {
      return false
    }
  }, [])

  const value: AppContextValue = {
    data,
    notesByPath,
    loading,
    error,
    theme,
    toggleTheme,
    searchOpen,
    setSearchOpen,
    progress,
    studiedToday,
    toggleLessonCompleted,
    toggleExerciseSolved,
    saveSqlDraft,
    toggleNoteChecklist,
    isChecklistChecked,
    recordQuizAttempt,
    toggleBookmark,
    awardBones,
    updateBuddyPrefs,
    buddyMood,
    buddyEvent,
    dismissBuddySpeech,
    triggerBuddy,
    exportProgressJson,
    importProgressJson,
  }

  return <AppContext.Provider value={value}>{children}</AppContext.Provider>
}

export function useApp(): AppContextValue {
  const ctx = useContext(AppContext)
  if (!ctx) throw new Error('useApp must be used inside AppProvider')
  return ctx
}
