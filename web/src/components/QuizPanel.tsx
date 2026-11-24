import React, { useState } from 'react'
import { History, Shuffle, XCircle } from 'lucide-react'
import { useApp } from '../context/AppContext'
import type { LessonQuiz, QuizQuestion } from '../types'
import { VerzolCheckBadgeIcon, VerzolTrophyIcon } from './VerzolIcons'

function InlineCodeText({ text }: { text: string }) {
  const parts = String(text).split(/(`[^`]+`)/g)
  return (
    <>
      {parts.map((part, i) =>
        part.startsWith('`') && part.endsWith('`') ? (
          <code
            key={i}
            className="px-1.5 py-0.5 rounded bg-slate-100 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 text-[0.88em] font-mono"
          >
            {part.slice(1, -1)}
          </code>
        ) : (
          <React.Fragment key={i}>{part}</React.Fragment>
        )
      )}
    </>
  )
}

function shuffle<T>(arr: T[]): T[] {
  const copy = [...arr]
  for (let i = copy.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1))
    ;[copy[i], copy[j]] = [copy[j], copy[i]]
  }
  return copy
}

export function QuizPanel({
  lessonKey,
  quiz,
}: {
  lessonKey: string
  quiz: LessonQuiz
}) {
  const { progress, recordQuizAttempt, triggerBuddy } = useApp()
  const [questions, setQuestions] = useState<QuizQuestion[]>(() => quiz.questions)
  const [selections, setSelections] = useState<Record<string, string | string[]>>({})
  const [checkedMap, setCheckedMap] = useState<Record<string, boolean>>({})
  const [attemptRecorded, setAttemptRecorded] = useState(false)

  const attempts = progress.quizHistory[lessonKey] || []
  const bestScore = attempts.reduce((max, a) => Math.max(max, a.score), 0)

  const resetQuiz = (shouldShuffle: boolean) => {
    setQuestions(shouldShuffle ? shuffle(quiz.questions) : quiz.questions)
    setSelections({})
    setCheckedMap({})
    setAttemptRecorded(false)
  }

  const evaluateQuestion = (q: QuizQuestion): boolean => {
    const sel = selections[q.id]
    if (sel === undefined) return false
    if (q.type === 'short_answer') {
      const val = String(sel).trim().toLowerCase()
      const accepted = Array.isArray(q.answer) ? q.answer : [q.answer]
      return accepted.some((a) => String(a).trim().toLowerCase() === val)
    }
    if (q.type === 'multi_choice') {
      const picked = (Array.isArray(sel) ? sel : []).map(String).sort()
      const expected = (Array.isArray(q.answer) ? q.answer : [q.answer]).map(String).sort()
      return picked.length === expected.length && picked.every((v, idx) => v === expected[idx])
    }
    return String(sel) === String(q.answer)
  }

  const handleCheck = (q: QuizQuestion) => {
    const sel = selections[q.id]
    if (sel === undefined || (Array.isArray(sel) && sel.length === 0) || String(sel).trim() === '') return

    const nextChecked = { ...checkedMap, [q.id]: true }
    setCheckedMap(nextChecked)
    const isNowCorrect = evaluateQuestion(q)

    if (!attemptRecorded && Object.keys(nextChecked).length === questions.length) {
      const totalCorrect = questions.filter((item) =>
        item.id === q.id ? isNowCorrect : evaluateQuestion(item)
      ).length
      recordQuizAttempt(lessonKey, totalCorrect, questions.length)
      setAttemptRecorded(true)
    } else {
      triggerBuddy({
        mood: isNowCorrect ? 'jumping' : 'failed',
        pose: isNowCorrect ? 'proud' : 'oops',
        text: isNowCorrect
          ? 'Tỉnh đòn quá! Qua câu tiếp luôn anh!'
          : 'Dính bẫy rồi! Đọc giải thích bên dưới để nhớ bài nhé.',
        durationMs: 4800,
      })
    }
  }

  const answeredCount = Object.keys(checkedMap).length
  const correctCount = questions.filter((q) => checkedMap[q.id] && evaluateQuestion(q)).length

  return (
    <div className="space-y-6">
      {/* Header & History Summary */}
      <div className="p-4 rounded-xl border border-slate-200 dark:border-slate-800 bg-slate-50/70 dark:bg-slate-900/60 flex items-center justify-between gap-4 flex-wrap">
        <div className="space-y-1">
          <div className="flex items-center gap-2.5">
            <span className="font-extrabold text-base text-slate-900 dark:text-slate-100">
              Điểm: {correctCount}/{questions.length}
            </span>
            <span className="text-xs font-medium text-slate-500 dark:text-slate-400">
              · Đã làm {answeredCount}/{questions.length}
            </span>
          </div>
          {attempts.length > 0 && (
            <div className="flex items-center gap-3 text-xs text-slate-500 dark:text-slate-400">
              <span className="inline-flex items-center gap-1 text-emerald-600 dark:text-emerald-400 font-semibold">
                <VerzolTrophyIcon className="w-4 h-4" /> Kỷ lục: {bestScore}/{questions.length}
              </span>
              <span className="inline-flex items-center gap-1">
                <History className="w-3.5 h-3.5" /> {attempts.length} lần làm
              </span>
            </div>
          )}
        </div>

        <div className="flex items-center gap-2">
          <button
            type="button"
            onClick={() => resetQuiz(true)}
            className="px-3.5 py-2 rounded-xl text-xs font-bold bg-white dark:bg-slate-800 border-2 border-slate-200 dark:border-slate-700 text-slate-700 dark:text-slate-200 hover:bg-slate-100 flex items-center gap-1.5 cursor-pointer"
          >
            <Shuffle className="w-3.5 h-3.5" />
            <span>Làm lại</span>
          </button>
        </div>
      </div>

      {/* Question Cards */}
      <div className="space-y-4">
        {questions.map((q, idx) => {
          const isChecked = Boolean(checkedMap[q.id])
          const isCorrect = isChecked && evaluateQuestion(q)
          const sel = selections[q.id]

          const typeText =
            q.type === 'multi_choice'
              ? 'Chọn nhiều đáp án'
              : q.type === 'true_false'
                ? 'Đúng / Sai'
                : q.type === 'short_answer'
                  ? 'Điền từ khoá'
                  : 'Chọn 1 đáp án'

          const expectedDisplay = Array.isArray(q.answer)
            ? q.answer.map((k) => String(k).toUpperCase()).join(', ')
            : q.type === 'short_answer'
              ? String(q.answer)
              : String(q.answer).toUpperCase()

          return (
            <div
              key={q.id}
              className="p-5 rounded-xl border border-slate-200 dark:border-slate-800 bg-white dark:bg-slate-900/60 space-y-3.5"
            >
              <div className="flex items-center justify-between gap-2 text-xs">
                <span className="font-semibold text-blue-600 dark:text-blue-400">
                  Câu {idx + 1} · {typeText}
                </span>
                <span className="px-2 py-0.5 rounded-full bg-slate-100 dark:bg-slate-800 text-slate-500 dark:text-slate-400">
                  {q.difficulty}
                </span>
              </div>

              <div className="text-sm font-medium text-slate-900 dark:text-slate-100 leading-relaxed">
                <InlineCodeText text={q.prompt} />
              </div>

              {q.type === 'short_answer' ? (
                <input
                  type="text"
                  disabled={isChecked}
                  value={typeof sel === 'string' ? sel : ''}
                  onChange={(e) => setSelections((s) => ({ ...s, [q.id]: e.target.value }))}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter') handleCheck(q)
                  }}
                  placeholder="Nhập câu trả lời ngắn rồi nhấn Enter..."
                  className="w-full px-3.5 py-2 rounded-lg border border-slate-300 dark:border-slate-700 bg-slate-50 dark:bg-slate-800/80 text-sm font-mono focus:outline-none focus:border-blue-500"
                />
              ) : (
                <div className="space-y-2">
                  {Object.entries(q.options || {}).map(([optKey, optText]) => {
                    const isMulti = q.type === 'multi_choice'
                    const checked = isMulti
                      ? Array.isArray(sel) && sel.includes(optKey)
                      : sel === optKey

                    const isOptionAnswer = Array.isArray(q.answer)
                      ? q.answer.includes(optKey)
                      : String(q.answer) === optKey

                    let borderStyle = 'border-slate-200 dark:border-slate-800 hover:bg-slate-50 dark:hover:bg-slate-800/50'
                    if (isChecked) {
                      if (isOptionAnswer) {
                        borderStyle = 'border-emerald-400 bg-emerald-50/60 dark:border-emerald-700 dark:bg-emerald-950/30'
                      } else if (checked && !isOptionAnswer) {
                        borderStyle = 'border-rose-400 bg-rose-50/60 dark:border-rose-700 dark:bg-rose-950/30'
                      }
                    } else if (checked) {
                      borderStyle = 'border-blue-500 bg-blue-50/50 dark:border-blue-500 dark:bg-blue-950/30'
                    }

                    return (
                      <label
                        key={optKey}
                        className={`flex items-start gap-3 p-3 rounded-lg border text-sm transition-colors cursor-pointer ${borderStyle}`}
                      >
                        <input
                          type={isMulti ? 'checkbox' : 'radio'}
                          name={`q-${q.id}`}
                          disabled={isChecked}
                          checked={checked}
                          onChange={() => {
                            if (isMulti) {
                              const prev = Array.isArray(sel) ? sel : []
                              const next = prev.includes(optKey)
                                ? prev.filter((k) => k !== optKey)
                                : [...prev, optKey]
                              setSelections((s) => ({ ...s, [q.id]: next }))
                            } else {
                              setSelections((s) => ({ ...s, [q.id]: optKey }))
                            }
                          }}
                          className="mt-1"
                        />
                        <span className="leading-relaxed text-slate-800 dark:text-slate-200">
                          <strong className="mr-1.5 font-mono uppercase">{optKey}.</strong>
                          <InlineCodeText text={optText} />
                        </span>
                      </label>
                    )
                  })}
                </div>
              )}

              {!isChecked ? (
                <div>
                  <button
                    type="button"
                    onClick={() => handleCheck(q)}
                    className="px-4 py-2 rounded-xl text-xs vk-btn-primary cursor-pointer"
                  >
                    Chốt đáp án
                  </button>
                </div>
              ) : (
                <div
                  className={`p-3.5 rounded-xl border text-xs leading-relaxed ${
                    isCorrect
                      ? 'bg-emerald-50/80 border-emerald-200 text-emerald-900 dark:bg-emerald-950/40 dark:border-emerald-800 dark:text-emerald-200'
                      : 'bg-rose-50/80 border-rose-200 text-rose-900 dark:bg-rose-950/40 dark:border-rose-800 dark:text-rose-200'
                  }`}
                >
                  <div className="font-bold flex items-center gap-1.5 mb-1">
                    {isCorrect ? (
                      <>
                        <VerzolCheckBadgeIcon className="w-4.5 h-4.5" />
                        <span>Chính xác!</span>
                      </>
                    ) : (
                      <>
                        <XCircle className="w-4 h-4 text-rose-600 dark:text-rose-400" />
                        <span>Đáp án đúng: {expectedDisplay}</span>
                      </>
                    )}
                  </div>
                  <div>
                    <InlineCodeText text={q.explanation} />
                  </div>
                </div>
              )}
            </div>
          )
        })}
      </div>
    </div>
  )
}
