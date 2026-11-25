import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import CodeMirror from '@uiw/react-codemirror'
import { sql as sqlLang } from '@codemirror/lang-sql'
import { oneDark } from '@codemirror/theme-one-dark'
import { keymap } from '@codemirror/view'
import { Prec } from '@codemirror/state'
import initSqlJs, { type Database, type QueryExecResult, type SqlJsStatic } from 'sql.js'
import {
  CheckCircle2,
  Circle,
  XCircle,
  Eye,
  EyeOff,
  Play,
  RotateCcw,
  Sparkles,
  Table2,
} from 'lucide-react'
import { useApp } from '../context/AppContext'
import type { LessonLab } from '../types'
import { VerzolSqlLabIcon } from './VerzolIcons'
import { gradeQuery, type GradeVerdict } from '../lib/sqlGrader'
import { LabTaskPrompt } from './LabTaskPrompt'

interface TableSchema {
  name: string
  rowCount: number
  columns: Array<{ name: string; type: string; notnull: boolean; pk: boolean }>
}

interface SqlLabPaneProps {
  courseSlug: string
  lessonId: string
  lab: LessonLab
  requestedTab?: 'editor' | 'schema' | 'full-files' | null
}

export function SqlLabPane({ courseSlug, lessonId, lab, requestedTab }: SqlLabPaneProps) {
  const { theme, progress, saveSqlDraft, toggleExerciseSolved, triggerBuddy } = useApp()
  const [selectedTaskIdx, setSelectedTaskIdx] = useState<number>(0)
  const [activeSubTab, setActiveSubTab] = useState<'editor' | 'schema' | 'full-files'>('editor')
  const [showSolution, setShowSolution] = useState(false)
  const typingCooldownRef = useRef<number>(0)

  const sqlStaticRef = useRef<SqlJsStatic | null>(null)
  const dbRef = useRef<Database | null>(null)
  const [dbReady, setDbReady] = useState(false)
  const [dbError, setDbError] = useState<string | null>(null)
  const [schemas, setSchemas] = useState<TableSchema[]>([])
  const [queryResults, setQueryResults] = useState<QueryExecResult[] | null>(null)
  const [queryError, setQueryError] = useState<string | null>(null)
  const [execMs, setExecMs] = useState<number | null>(null)
  const [grade, setGrade] = useState<GradeVerdict | null>(null)
  // Last grading result per exercise in this session, for the ✓ / ✗ stepper.
  const [lastResultByTask, setLastResultByTask] = useState<Record<number, 'pass' | 'fail'>>({})

  // Editor height is draggable; the results panel takes the rest.
  const [editorH, setEditorH] = useState<number>(() => {
    try {
      const v = Number(window.localStorage.getItem('vk-editor-h'))
      return v >= 110 && v <= 520 ? v : 240
    } catch {
      return 240
    }
  })
  const editorHRef = useRef(editorH)
  editorHRef.current = editorH
  const saveEditorH = (h: number) => {
    try {
      window.localStorage.setItem('vk-editor-h', String(Math.round(h)))
    } catch {
      /* per-browser convenience only */
    }
  }
  const startEditorResize = (e: React.MouseEvent) => {
    e.preventDefault()
    const startY = e.clientY
    const startH = editorHRef.current
    const onMove = (ev: MouseEvent) => setEditorH(Math.min(520, Math.max(110, startH + ev.clientY - startY)))
    const onUp = () => {
      window.removeEventListener('mousemove', onMove)
      window.removeEventListener('mouseup', onUp)
      document.body.style.cursor = ''
      document.body.style.userSelect = ''
      saveEditorH(editorHRef.current)
    }
    document.body.style.cursor = 'row-resize'
    document.body.style.userSelect = 'none'
    window.addEventListener('mousemove', onMove)
    window.addEventListener('mouseup', onUp)
  }

  useEffect(() => {
    if (requestedTab) setActiveSubTab(requestedTab)
  }, [requestedTab])

  const exKey = `${courseSlug}/${lessonId}#${selectedTaskIdx}`
  const isSolved = Boolean(progress.solvedExercises[exKey])

  const defaultStarterQuery = useMemo(() => {
    const t = lab.tasks[selectedTaskIdx]
    if (!t) return 'SELECT * FROM sqlite_master;'
    return `-- ${t.title}\nSELECT * `
  }, [lab.tasks, selectedTaskIdx])

  const [code, setCode] = useState<string>(() => progress.sqlDrafts[exKey] || '')

  // Depend on the first table name, not the schemas array: every query run calls
  // setSchemas with a new array, which used to re-run this effect and wipe the
  // grade and the open solution right after they were shown.
  const firstTableName = schemas[0]?.name ?? null

  useEffect(() => {
    const saved = progress.sqlDrafts[exKey]
    if (saved !== undefined) {
      setCode(saved)
    } else if (firstTableName) {
      setCode(`-- Viết câu lệnh SQL cho Bài ${selectedTaskIdx + 1}\nSELECT * FROM ${firstTableName} LIMIT 5;`)
    } else {
      setCode(defaultStarterQuery)
    }
  }, [exKey, firstTableName, defaultStarterQuery]) // eslint-disable-line react-hooks/exhaustive-deps

  useEffect(() => {
    setShowSolution(false)
    setGrade(null)
  }, [exKey])

  const inspectSchemas = useCallback((db: Database) => {
    try {
      const tablesRes = db.exec(
        "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name;"
      )
      if (!tablesRes.length) {
        setSchemas([])
        return
      }
      const list: TableSchema[] = []
      for (const row of tablesRes[0].values) {
        const tableName = String(row[0])
        const countRes = db.exec(`SELECT COUNT(*) FROM "${tableName}";`)
        const rowCount = countRes.length ? Number(countRes[0].values[0][0]) : 0
        const infoRes = db.exec(`PRAGMA table_info("${tableName}");`)
        const columns = infoRes.length
          ? infoRes[0].values.map((c) => ({
              name: String(c[1]),
              type: String(c[2] || 'ANY'),
              notnull: Boolean(c[3]),
              pk: Boolean(c[5]),
            }))
          : []
        list.push({ name: tableName, rowCount, columns })
      }
      setSchemas(list)
    } catch {
      setSchemas([])
    }
  }, [])

  const resetDatabase = useCallback(() => {
    if (!sqlStaticRef.current) return
    try {
      if (dbRef.current) dbRef.current.close()
      const fresh = new sqlStaticRef.current.Database()
      if (lab.setupSql) fresh.run(lab.setupSql)
      dbRef.current = fresh
      inspectSchemas(fresh)
      setDbReady(true)
      setDbError(null)
    } catch (err) {
      setDbError(err instanceof Error ? err.message : String(err))
    }
  }, [lab.setupSql, inspectSchemas])

  useEffect(() => {
    let cancelled = false
    setSelectedTaskIdx(0)
    setQueryResults(null)
    setQueryError(null)
    setLastResultByTask({})

    initSqlJs({
      locateFile: () => `${import.meta.env.BASE_URL}sql-wasm.wasm`,
    })
      .then((SQL) => {
        if (cancelled) return
        sqlStaticRef.current = SQL
        resetDatabase()
      })
      .catch((err) => {
        if (!cancelled) setDbError(err instanceof Error ? err.message : String(err))
      })

    return () => {
      cancelled = true
      if (dbRef.current) {
        dbRef.current.close()
        dbRef.current = null
      }
    }
  }, [courseSlug, lessonId, resetDatabase])

  const sniffSqlPitfalls = useCallback(
    (sqlText: string): boolean => {
      const stripped = sqlText.replace(/--.*$/gm, '').trim()
      // 1) = NULL or <> NULL or != NULL
      if (/(?:=|<>|!=)\s*null\b/i.test(stripped)) {
        triggerBuddy({
          mood: 'failed',
          pose: 'oops',
          text: 'Bẫy 3VL! Đừng viết `= NULL` hay `<> NULL`, dùng `IS NULL` nha anh!',
          durationMs: 7500,
        })
        return true
      }
      // 2) SELECT alias referenced in WHERE (SQLite allows, Postgres errors!)
      const aliasMatches = [...stripped.matchAll(/\bAS\s+([a-zA-Z_][a-zA-Z0-9_]*)/gi)].map((m) => m[1].toLowerCase())
      const wherePart = stripped.split(/\bWHERE\b/i)[1]?.split(/\b(?:GROUP|ORDER|LIMIT)\b/i)[0] || ''
      const leakedAlias = aliasMatches.find((al) => new RegExp(`\\b${al}\\b`, 'i').test(wherePart))
      if (leakedAlias) {
        triggerBuddy({
          mood: 'thinking',
          pose: 'oops',
          text: `Coi chừng! Postgres cấm gọi alias \`${leakedAlias}\` ngay trong \`WHERE\` đó anh!`,
          durationMs: 8000,
        })
        return true
      }
      // 3) CASE WHEN without ELSE
      if (/\bCASE\b/i.test(stripped) && !/\bELSE\b/i.test(stripped)) {
        triggerBuddy({
          mood: 'thinking',
          pose: 'think',
          text: '`CASE WHEN` đang thiếu `ELSE` kìa anh — dòng lọt lưới sẽ thành `NULL` đó!',
          durationMs: 7000,
        })
        return true
      }
      // 4) LIMIT without ORDER BY (excluding quick table peek SELECT * FROM x LIMIT n)
      if (/\bLIMIT\b/i.test(stripped) && !/\bORDER\s+BY\b/i.test(stripped) && /\bWHERE\b/i.test(stripped)) {
        triggerBuddy({
          mood: 'thinking',
          pose: 'think',
          text: 'Dùng `LIMIT` mà quên `ORDER BY` là thứ tự dòng nhảy hên xui nha anh!',
          durationMs: 7000,
        })
        return true
      }

      return false
    },
    [triggerBuddy]
  )

  const executeSql = useCallback(
    (sqlToRun?: string, opts: { grade?: boolean } = {}) => {
      const target = (sqlToRun ?? code).trim()
      if (!target || !dbRef.current) return
      const shouldGrade = opts.grade !== false
      const t0 = performance.now()
      try {
        const res = dbRef.current.exec(target)
        const elapsed = Math.round((performance.now() - t0) * 10) / 10
        setQueryResults(res)
        setQueryError(null)
        setExecMs(elapsed)
        inspectSchemas(dbRef.current)

        if (!shouldGrade || !sqlStaticRef.current) {
          setGrade(null)
          return
        }
        const verdict = gradeQuery({
          SQL: sqlStaticRef.current,
          setupSql: lab.setupSql,
          cacheKey: exKey,
          userSql: target,
          solutionSql: lab.solutions[selectedTaskIdx]?.codeOnly,
        })
        setGrade(verdict)
        if (verdict.status !== 'skip') {
          setLastResultByTask((prev) => ({ ...prev, [selectedTaskIdx]: verdict.status as 'pass' | 'fail' }))
        }

        if (verdict.status === 'pass') {
          if (!isSolved) {
            toggleExerciseSolved(exKey, true)
          } else {
            triggerBuddy({ mood: 'review', pose: 'proud', text: 'Vẫn khớp đáp án, chuẩn rồi anh!', durationMs: 4000 })
          }
          return
        }
        if (sniffSqlPitfalls(target)) return
        if (verdict.status === 'fail') {
          triggerBuddy({ mood: 'thinking', pose: 'think', text: verdict.reason, durationMs: 6000 })
        }
      } catch (err) {
        const msg = err instanceof Error ? err.message : String(err)
        setQueryResults(null)
        setQueryError(msg)
        setExecMs(null)
        setGrade(null)
        triggerBuddy({
          mood: 'failed',
          pose: 'oops',
          text: `Lỗi cú pháp rồi (${msg}). Anh soi lại dấu phẩy hoặc tên cột nhé!`,
          durationMs: 7500,
        })
      }
    },
    [code, exKey, isSolved, lab.setupSql, lab.solutions, selectedTaskIdx, inspectSchemas, sniffSqlPitfalls, toggleExerciseSolved, triggerBuddy]
  )

  const handleCodeChange = (val: string) => {
    setCode(val)
    saveSqlDraft(exKey, val)
    const now = Date.now()
    if (now - typingCooldownRef.current > 2400) {
      typingCooldownRef.current = now
      triggerBuddy({ mood: 'running', durationMs: 2200 })
    }
  }

  const runKeymap = useMemo(
    () =>
      Prec.highest(
        keymap.of([
          {
            key: 'Mod-Enter',
            run: () => {
              executeSql()
              return true
            },
          },
        ])
      ),
    [executeSql]
  )

  const sqlCompletionSchema = useMemo(() => {
    const map: Record<string, string[]> = {}
    for (const s of schemas) {
      map[s.name] = s.columns.map((c) => c.name)
    }
    return map
  }, [schemas])

  const currentTask = lab.tasks[selectedTaskIdx]
  // Table and column names, so the task brief can show them as code.
  const schemaIdentifiers = useMemo(
    () => new Set(schemas.flatMap((t) => [t.name.toLowerCase(), ...t.columns.map((c) => c.name.toLowerCase())])),
    [schemas],
  )
  const currentSolution = lab.solutions[selectedTaskIdx]
  const solvedCount = lab.tasks.filter((_, i) => progress.solvedExercises[`${courseSlug}/${lessonId}#${i}`]).length

  return (
    <div className="h-full flex flex-col bg-white dark:bg-[#0c121e] border-l border-slate-200 dark:border-slate-800">
      {/* Top IDE Bar */}
      <div className="px-3.5 py-2.5 border-b border-slate-200 dark:border-slate-800 flex items-center justify-between gap-2 bg-slate-50/90 dark:bg-[#0f1726]">
        <div className="flex items-center gap-1">
          <button
            type="button"
            onClick={() => setActiveSubTab('editor')}
            className={`px-2.5 py-1 rounded-md text-xs font-medium whitespace-nowrap flex items-center gap-1.5 cursor-pointer transition-colors ${
              activeSubTab === 'editor'
                ? 'bg-blue-600 text-white shadow-xs'
                : 'text-slate-600 dark:text-slate-300 hover:bg-slate-200/70 dark:hover:bg-slate-800'
            }`}
          >
            <VerzolSqlLabIcon className="w-4 h-4" />
            <span>SQL Lab ({solvedCount}/{lab.tasks.length})</span>
          </button>
          <button
            type="button"
            onClick={() => setActiveSubTab('schema')}
            className={`px-2.5 py-1 rounded-md text-xs font-medium whitespace-nowrap flex items-center gap-1.5 cursor-pointer transition-colors ${
              activeSubTab === 'schema'
                ? 'bg-blue-600 text-white shadow-xs'
                : 'text-slate-600 dark:text-slate-300 hover:bg-slate-200/70 dark:hover:bg-slate-800'
            }`}
          >
            <Table2 className="w-3.5 h-3.5" />
            <span>Schema ({schemas.length})</span>
          </button>
          <button
            type="button"
            onClick={() => setActiveSubTab('full-files')}
            className={`px-2.5 py-1 rounded-md text-xs font-medium whitespace-nowrap cursor-pointer transition-colors ${
              activeSubTab === 'full-files'
                ? 'bg-blue-600 text-white shadow-xs'
                : 'text-slate-600 dark:text-slate-300 hover:bg-slate-200/70 dark:hover:bg-slate-800'
            }`}
          >
            Files (.sql)
          </button>
        </div>

        <div className="flex items-center gap-2">
          <span
            className={`inline-flex items-center gap-1.5 px-2 py-0.5 rounded-full text-[11px] font-medium ${
              dbReady
                ? 'bg-emerald-50 text-emerald-700 dark:bg-emerald-950/60 dark:text-emerald-300'
                : 'bg-amber-50 text-amber-700 dark:bg-amber-950/60 dark:text-amber-300'
            }`}
          >
            <span
              aria-label={dbReady ? 'SQLite sẵn sàng' : dbError ? 'Lỗi DB' : 'Đang tải'}
              className={`w-1.5 h-1.5 rounded-full ${dbReady ? 'bg-emerald-500' : 'bg-amber-500'}`}
            />
            <span className="hidden sm:inline">{dbReady ? 'SQLite WASM Ready' : dbError ? 'DB Error' : 'Loading...'}</span>
          </span>
        </div>
      </div>

      {activeSubTab === 'schema' && (
        <div className="flex-1 overflow-y-auto p-4 space-y-4">
          <div className="text-xs font-medium text-slate-500 dark:text-slate-400">
            Dữ liệu mẫu đã sẵn sàng. Bấm <code>SELECT *</code> để xem nhanh:
          </div>
          {schemas.map((tbl) => (
            <div
              key={tbl.name}
              className="rounded-xl border border-slate-200 dark:border-slate-800 bg-slate-50/50 dark:bg-slate-900/50 overflow-hidden"
            >
              <div className="px-3.5 py-2.5 bg-slate-100/80 dark:bg-slate-800/70 flex items-center justify-between">
                <div className="font-mono text-xs font-semibold text-slate-900 dark:text-slate-100">
                  {tbl.name}{' '}
                  <span className="font-sans font-normal text-slate-500 dark:text-slate-400">
                    ({tbl.rowCount} rows)
                  </span>
                </div>
                <button
                  type="button"
                  onClick={() => {
                    const q = `SELECT * FROM ${tbl.name} LIMIT 12;`
                    handleCodeChange(q)
                    setActiveSubTab('editor')
                    setTimeout(() => executeSql(q, { grade: false }), 30)
                  }}
                  className="text-xs font-medium text-blue-600 dark:text-blue-400 hover:underline cursor-pointer"
                >
                  SELECT * →
                </button>
              </div>
              <div className="divide-y divide-slate-200/70 dark:divide-slate-800/70 text-xs">
                {tbl.columns.map((c) => (
                  <div key={c.name} className="px-3.5 py-1.5 flex items-center justify-between font-mono">
                    <span className="text-slate-800 dark:text-slate-200">
                      {c.name}
                      {c.pk && (
                        <span className="ml-1.5 px-1 py-0.2 rounded text-[10px] bg-amber-100 text-amber-800 dark:bg-amber-950 dark:text-amber-300 font-sans">
                          PK
                        </span>
                      )}
                    </span>
                    <span className="text-slate-500 dark:text-slate-400">
                      {c.type} {c.notnull ? 'NOT NULL' : 'NULL'}
                    </span>
                  </div>
                ))}
              </div>
            </div>
          ))}
        </div>
      )}

      {activeSubTab === 'full-files' && (
        <div className="flex-1 overflow-y-auto p-4 space-y-5">
          <div>
            <div className="text-xs font-semibold text-slate-700 dark:text-slate-300 mb-1.5">
              {lab.exercisePath}
            </div>
            <pre className="p-3 rounded-lg bg-slate-900 text-slate-100 text-xs overflow-x-auto max-h-72">
              {lab.exerciseCode}
            </pre>
          </div>
          {lab.solutionCode && (
            <div>
              <div className="text-xs font-semibold text-slate-700 dark:text-slate-300 mb-1.5">
                {lab.solutionPath}
              </div>
              <pre className="p-3 rounded-lg bg-slate-900 text-slate-100 text-xs overflow-x-auto max-h-96">
                {lab.solutionCode}
              </pre>
            </div>
          )}
        </div>
      )}

      {activeSubTab === 'editor' && (
        <div className="flex-1 flex flex-col min-h-0 overflow-hidden">
          {/* Exercise Selector Pills */}
          {lab.tasks.length > 0 && (
            <div className="px-3.5 pt-3 pb-2 border-b border-slate-200 dark:border-slate-800 space-y-2">
              <div className="flex items-center justify-between gap-2">
                <div className="flex items-center gap-1.5 flex-wrap">
                  {lab.tasks.map((t, idx) => {
                    const solved = Boolean(progress.solvedExercises[`${courseSlug}/${lessonId}#${idx}`])
                    const failed = !solved && lastResultByTask[idx] === 'fail'
                    const active = idx === selectedTaskIdx
                    const state = solved ? 'đã giải' : failed ? 'lần chạy gần nhất chưa khớp' : 'chưa làm'
                    return (
                      <button
                        key={idx}
                        type="button"
                        onClick={() => setSelectedTaskIdx(idx)}
                        aria-current={active ? 'step' : undefined}
                        aria-label={`Bài ${idx + 1}: ${state}`}
                        title={`${t.title || `Bài ${idx + 1}`} (${state})`}
                        className={`px-3 py-1.5 rounded-lg text-[13px] font-semibold flex items-center gap-1.5 transition-colors cursor-pointer border-2 ${
                          solved
                            ? 'bg-emerald-50 text-emerald-700 border-emerald-300 dark:bg-emerald-950/40 dark:text-emerald-300 dark:border-emerald-800'
                            : failed
                              ? 'bg-amber-50 text-amber-800 border-amber-300 dark:bg-amber-950/40 dark:text-amber-300 dark:border-amber-800'
                              : 'bg-slate-50 text-slate-700 border-slate-200 dark:bg-slate-800/70 dark:text-slate-300 dark:border-slate-700 hover:bg-slate-100'
                        } ${active ? 'ring-2 ring-blue-600 ring-offset-1 ring-offset-white dark:ring-offset-[#0c121e]' : ''}`}
                      >
                        {solved ? (
                          <CheckCircle2 className="w-3.5 h-3.5" />
                        ) : failed ? (
                          <XCircle className="w-3.5 h-3.5" />
                        ) : (
                          <Circle className="w-3.5 h-3.5 opacity-60" />
                        )}
                        <span>Bài {idx + 1}</span>
                      </button>
                    )
                  })}
                </div>

                <button
                  type="button"
                  onClick={() => toggleExerciseSolved(exKey)}
                  title={
                    isSolved
                      ? 'Bấm để bỏ đánh dấu'
                      : 'Chạy SQL khớp đáp án sẽ tự đánh dấu. Nút này để tự đánh dấu khi không chấm được.'
                  }
                  className={`px-3 py-1 rounded-lg text-xs font-bold flex items-center gap-1.5 cursor-pointer border transition-colors shrink-0 ${
                    isSolved
                      ? 'bg-emerald-600 text-white border-emerald-600'
                      : 'bg-transparent text-slate-500 dark:text-slate-400 border-dashed border-slate-300 dark:border-slate-700 hover:border-emerald-500 hover:text-emerald-700'
                  }`}
                >
                  <CheckCircle2 className="w-3.5 h-3.5" />
                  <span>{isSolved ? 'Đã giải' : 'Tự đánh dấu'}</span>
                </button>
              </div>

              {currentTask && (
                <LabTaskPrompt prompt={currentTask.prompt} identifiers={schemaIdentifiers} />
              )}
            </div>
          )}

          {/* CodeMirror SQL Editor */}
          <div>
            <CodeMirror
              value={code}
              height={`${editorH}px`}
              theme={theme === 'dark' ? oneDark : 'light'}
              extensions={[sqlLang({ schema: sqlCompletionSchema }), runKeymap]}
              onChange={handleCodeChange}
              basicSetup={{
                lineNumbers: true,
                foldGutter: false,
                highlightActiveLine: true,
                autocompletion: true,
              }}
              className="vk-sql-editor"
            />
            <div
              role="separator"
              aria-orientation="horizontal"
              aria-label="Kéo để đổi chiều cao khung soạn SQL"
              aria-valuenow={editorH}
              aria-valuemin={110}
              aria-valuemax={520}
              tabIndex={0}
              onMouseDown={startEditorResize}
              onKeyDown={(e) => {
                if (e.key !== 'ArrowUp' && e.key !== 'ArrowDown') return
                e.preventDefault()
                const next = Math.min(520, Math.max(110, editorH + (e.key === 'ArrowDown' ? 20 : -20)))
                setEditorH(next)
                saveEditorH(next)
              }}
              title="Kéo để đổi chiều cao"
              className="h-2 flex items-center justify-center cursor-row-resize border-y border-slate-200 dark:border-slate-800 bg-slate-50 dark:bg-slate-900 hover:bg-blue-100 dark:hover:bg-blue-950 focus-visible:bg-blue-100 focus:outline-none"
            >
              <span className="w-8 h-0.5 rounded-full bg-slate-300 dark:bg-slate-600" />
            </div>
          </div>

          {/* Action Toolbar */}
          <div className="px-3.5 py-2 border-b border-slate-200 dark:border-slate-800 bg-slate-50/70 dark:bg-slate-900/60 flex items-center justify-between gap-2 flex-wrap">
            <div className="flex items-center gap-2">
              <button
                type="button"
                disabled={!dbReady}
                onClick={() => executeSql()}
                className="px-3.5 py-1.5 rounded-xl text-xs vk-btn-primary disabled:opacity-50 flex items-center gap-1.5 cursor-pointer"
              >
                <Play className="w-3.5 h-3.5 fill-current" />
                <span>Chạy SQL</span>
                <kbd className="ml-0.5 px-1 py-0.2 rounded bg-white/20 text-[10px] font-mono">Ctrl↵</kbd>
              </button>
              <button
                type="button"
                onClick={() => {
                  resetDatabase()
                  setQueryResults(null)
                  setQueryError(null)
                  setGrade(null)
                }}
                className="px-2.5 py-1.5 rounded-lg text-xs font-semibold bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 text-slate-700 dark:text-slate-300 hover:bg-slate-100 dark:hover:bg-slate-700 flex items-center gap-1 cursor-pointer"
              >
                <RotateCcw className="w-3.5 h-3.5" />
                <span>Reset DB</span>
              </button>
            </div>

            {currentSolution && (
              <div className="flex items-center gap-1.5">
                <button
                  type="button"
                  onClick={() => setShowSolution((v) => !v)}
                  className="px-2.5 py-1.5 rounded-lg text-xs font-semibold bg-white dark:bg-slate-800 border border-slate-200 dark:border-slate-700 text-slate-700 dark:text-slate-300 hover:bg-slate-100 dark:hover:bg-slate-700 flex items-center gap-1 cursor-pointer"
                >
                  {showSolution ? <EyeOff className="w-3.5 h-3.5" /> : <Eye className="w-3.5 h-3.5" />}
                  <span>{showSolution ? 'Ẩn đáp án' : 'Đáp án'}</span>
                </button>
                {showSolution && currentSolution.codeOnly && (
                  <button
                    type="button"
                    onClick={() => {
                      handleCodeChange(currentSolution.codeOnly)
                      executeSql(currentSolution.codeOnly, { grade: false })
                    }}
                    className="px-2.5 py-1.5 rounded-lg text-xs font-semibold bg-indigo-50 text-indigo-700 dark:bg-indigo-950/60 dark:text-indigo-300 border border-indigo-200 dark:border-indigo-800 hover:bg-indigo-100 flex items-center gap-1 cursor-pointer"
                  >
                    <Sparkles className="w-3.5 h-3.5" />
                    <span>Chạy thử</span>
                  </button>
                )}
              </div>
            )}
          </div>

          {/* Output & Solution Console */}
          <div className="flex-1 overflow-y-auto p-3.5 space-y-3">
            {showSolution && currentSolution && (
              <div className="rounded-xl border border-indigo-200 dark:border-indigo-900/70 bg-indigo-50/50 dark:bg-indigo-950/25 p-3">
                <div className="text-xs font-semibold text-indigo-800 dark:text-indigo-300 mb-1.5">
                  Đáp án & Phân tích bẫy — Bài {selectedTaskIdx + 1}
                </div>
                <pre className="p-2.5 rounded-lg bg-slate-900 text-slate-100 text-xs overflow-x-auto whitespace-pre-wrap">
                  {currentSolution.fullText}
                </pre>
              </div>
            )}

            {grade && <GradePanel verdict={grade} />}

            {dbError && (
              <div className="p-3 rounded-lg bg-rose-50 dark:bg-rose-950/40 border border-rose-200 dark:border-rose-800 text-xs text-rose-700 dark:text-rose-300">
                Lỗi khởi tạo SQLite: {dbError}
              </div>
            )}

            {queryError && (
              <div className="p-3 rounded-lg bg-rose-50 dark:bg-rose-950/40 border border-rose-200 dark:border-rose-800 text-xs font-mono text-rose-700 dark:text-rose-300">
                SQL Error: {queryError}
              </div>
            )}

            {!queryError && queryResults === null && (
              <div className="py-8 text-center text-xs text-slate-400">
                Nhấn <kbd className="px-1.5 py-0.5 rounded bg-slate-100 dark:bg-slate-800 border border-slate-300 dark:border-slate-700">Ctrl + Enter</kbd> để chạy truy vấn.
              </div>
            )}

            {queryResults !== null && queryResults.length === 0 && (
              <div className="p-3 rounded-lg bg-emerald-50 dark:bg-emerald-950/40 border border-emerald-200 dark:border-emerald-800 text-xs text-emerald-700 dark:text-emerald-300">
                Chạy xong ({execMs} ms) · 0 dòng trả về.
              </div>
            )}

            {queryResults &&
              queryResults.map((tbl, tIdx) => (
                <div key={tIdx} className="space-y-1.5">
                  <div className="flex items-center justify-between text-xs text-slate-500 dark:text-slate-400">
                    <span>
                      Kết quả: <strong className="text-slate-800 dark:text-slate-200">{tbl.values.length} dòng</strong>
                    </span>
                    {execMs !== null && <span>{execMs} ms</span>}
                  </div>
                  <div className="overflow-x-auto rounded-lg border border-slate-200 dark:border-slate-800">
                    <table className="w-full text-left border-collapse text-xs">
                      <thead>
                        <tr className="bg-slate-100 dark:bg-slate-800/80 border-b border-slate-200 dark:border-slate-700">
                          {tbl.columns.map((col, cIdx) => (
                            <th key={cIdx} className="px-2.5 py-2 font-mono font-semibold text-slate-700 dark:text-slate-200 whitespace-nowrap">
                              {col}
                            </th>
                          ))}
                        </tr>
                      </thead>
                      <tbody className="divide-y divide-slate-100 dark:divide-slate-800/70 font-mono">
                        {tbl.values.map((row, rIdx) => (
                          <tr key={rIdx} className="hover:bg-slate-50 dark:hover:bg-slate-800/40">
                            {row.map((val, vIdx) => (
                              <td key={vIdx} className="px-2.5 py-1.5 whitespace-nowrap text-slate-800 dark:text-slate-200">
                                {val === null ? (
                                  <span className="px-1.5 py-0.2 rounded text-[10px] italic bg-slate-100 dark:bg-slate-800 text-slate-400">
                                    NULL
                                  </span>
                                ) : (
                                  String(val)
                                )}
                              </td>
                            ))}
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                </div>
              ))}
          </div>
        </div>
      )}
    </div>
  )
}

function GradePanel({ verdict }: { verdict: GradeVerdict }) {
  if (verdict.status === 'pass') {
    return (
      <div role="status" className="p-3 rounded-xl border-2 border-emerald-300 dark:border-emerald-800 bg-emerald-50 dark:bg-emerald-950/40 text-xs text-emerald-800 dark:text-emerald-200 flex items-start gap-2">
        <CheckCircle2 className="w-4 h-4 shrink-0 mt-px" />
        <div className="space-y-1">
          <div className="font-bold">
            Khớp đáp án ({verdict.rows} dòng{verdict.ordered ? ', đúng thứ tự' : ''}). Đã tự đánh dấu bài này.
          </div>
          {verdict.columnNamesDiffer && (
            <div className="opacity-80">Tên cột khác đáp án, dữ liệu vẫn đúng. Nên đặt alias theo đề.</div>
          )}
        </div>
      </div>
    )
  }
  if (verdict.status === 'fail') {
    return (
      <div role="status" className="p-3 rounded-xl border-2 border-amber-300 dark:border-amber-800 bg-amber-50 dark:bg-amber-950/40 text-xs text-amber-900 dark:text-amber-200 space-y-1">
        <div className="font-bold">Chưa khớp đề: {verdict.reason}</div>
        {verdict.detail && <div className="opacity-85">{verdict.detail}</div>}
      </div>
    )
  }
  return (
    <div role="status" className="p-2.5 rounded-lg border border-slate-200 dark:border-slate-800 bg-slate-50 dark:bg-slate-900/60 text-xs text-slate-500 dark:text-slate-400">
      Không chấm tự động: {verdict.reason}
    </div>
  )
}
