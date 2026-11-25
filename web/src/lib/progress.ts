// Progress helpers shared by the dashboard and the course pages, so "Học tiếp"
// always points at the same lesson everywhere.
import type { CourseLesson, KBCourse, KBData, LearningProgress } from '../types'

export interface LessonStats {
  key: string
  done: boolean
  solvedTasks: number
  totalTasks: number
  /** Index of the first unsolved lab exercise, or null when all are solved or there is no lab. */
  nextTaskIdx: number | null
  quizBest: number
  quizTotal: number
  quizAttempts: number
}

export function lessonStats(course: KBCourse, lesson: CourseLesson, progress: LearningProgress): LessonStats {
  const key = `${course.slug}/${lesson.id}`
  const tasks = lesson.lab?.tasks ?? []
  const solvedFlags = tasks.map((_, i) => Boolean(progress.solvedExercises[`${key}#${i}`]))
  const firstOpen = solvedFlags.findIndex((s) => !s)
  const attempts = progress.quizHistory[key] || []
  return {
    key,
    done: Boolean(progress.completedLessons[key]),
    solvedTasks: solvedFlags.filter(Boolean).length,
    totalTasks: tasks.length,
    nextTaskIdx: firstOpen >= 0 ? firstOpen : null,
    quizBest: attempts.reduce((m, a) => Math.max(m, a.score), 0),
    quizTotal: lesson.quiz?.questions.length ?? 0,
    quizAttempts: attempts.length,
  }
}

export interface CourseStats {
  done: number
  total: number
  pct: number
  started: boolean
  /** First lesson not marked done; null when the course is finished. */
  nextLesson: CourseLesson | null
}

export function courseStats(course: KBCourse, progress: LearningProgress): CourseStats {
  const per = course.lessons.map((l) => lessonStats(course, l, progress))
  const done = per.filter((s) => s.done).length
  const started = per.some((s) => s.done || s.solvedTasks > 0 || s.quizAttempts > 0)
  const nextIdx = per.findIndex((s) => !s.done)
  return {
    done,
    total: course.lessons.length,
    pct: course.lessons.length ? Math.round((done / course.lessons.length) * 100) : 0,
    started,
    nextLesson: nextIdx >= 0 ? course.lessons[nextIdx] : null,
  }
}

export interface NextStep {
  course: KBCourse
  lesson: CourseLesson
  stats: LessonStats
  /** True when nothing has been started yet anywhere. */
  fresh: boolean
}

/**
 * Pick what "Học tiếp" should open: a started, unfinished course first, then the
 * course behind the current roadmap goal, then the first unfinished course.
 */
export function pickNextStep(data: KBData, progress: LearningProgress): NextStep | null {
  const open = data.courses
    .map((course) => ({ course, stats: courseStats(course, progress) }))
    .filter((c) => c.stats.nextLesson)
  if (!open.length) return null

  const roadmapHubs = new Set(
    (data.roadmap[0]?.studying ?? []).map((s) => s.notePath).filter((p): p is string => Boolean(p))
  )
  const started = open.find((c) => c.stats.started)
  const onRoadmap = open.find((c) => c.course.hubNotePath && roadmapHubs.has(c.course.hubNotePath))
  const chosen = started ?? onRoadmap ?? open[0]
  const lesson = chosen.stats.nextLesson!
  return {
    course: chosen.course,
    lesson,
    stats: lessonStats(chosen.course, lesson, progress),
    fresh: !open.some((c) => c.stats.started),
  }
}
