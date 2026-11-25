import { useNavigate } from 'react-router-dom'
import { Check, ChevronDown } from 'lucide-react'
import { useApp } from '../context/AppContext'
import type { KBCourse, CourseLesson } from '../types'
import { Menu, MenuContent, MenuItem, MenuLabel, MenuTrigger } from './ui/Menu'

const pad2 = (n: number) => String(n).padStart(2, '0')

/** Lesson switcher for the Course Studio header: number, title, lab progress and done state. */
export function LessonPicker({ course, lesson }: { course: KBCourse; lesson: CourseLesson }) {
  const navigate = useNavigate()
  const { progress } = useApp()

  const labStats = (l: CourseLesson) => {
    const total = l.lab?.tasks.length ?? 0
    const solved = l.lab
      ? l.lab.tasks.filter((_, i) => progress.solvedExercises[`${course.slug}/${l.id}#${i}`]).length
      : 0
    return { total, solved }
  }

  return (
    <Menu>
      <MenuTrigger
        aria-label="Chọn bài học"
        className="group inline-flex items-center gap-2 pl-3 pr-2 py-1.5 rounded-xl border-2 border-[var(--border-subtle)] bg-[var(--bg-subtle)] text-[13px] font-bold max-w-[300px] cursor-pointer hover:border-[var(--vk-cobalt)] data-[state=open]:border-[var(--vk-cobalt)] focus:outline-none focus-visible:border-[var(--vk-cobalt)]"
      >
        <span className="font-mono text-[var(--vk-cobalt)]">{pad2(lesson.number)}</span>
        <span className="truncate">{lesson.shortTitle}</span>
        <ChevronDown className="w-4 h-4 shrink-0 text-[var(--text-muted)] transition-transform group-data-[state=open]:rotate-180" />
      </MenuTrigger>

      <MenuContent className="w-[420px] max-w-[calc(100vw-24px)]">
        <MenuLabel>
          {course.title} · {course.lessons.length} bài
        </MenuLabel>
        {course.lessons.map((l) => {
          const { total, solved } = labStats(l)
          const done = Boolean(progress.completedLessons[`${course.slug}/${l.id}`])
          const current = l.id === lesson.id
          return (
            <MenuItem
              key={l.id}
              active={current}
              onSelect={() => navigate(l.routePath)}
              icon={
                <span
                  className={`w-7 h-7 rounded-lg grid place-items-center text-xs font-extrabold font-mono ${
                    done
                      ? 'bg-emerald-600 text-white'
                      : current
                        ? 'bg-[var(--vk-cobalt)] text-white'
                        : 'bg-[var(--bg-subtle)] text-[var(--text-muted)]'
                  }`}
                >
                  {done ? <Check className="w-4 h-4" /> : pad2(l.number)}
                </span>
              }
              trailing={total > 0 ? `Lab ${solved}/${total}` : undefined}
            >
              <span className="block truncate">{l.shortTitle}</span>
            </MenuItem>
          )
        })}
      </MenuContent>
    </Menu>
  )
}
