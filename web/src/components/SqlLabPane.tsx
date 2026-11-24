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

  useEffect(() => {
    const saved = progress.sqlDrafts[exKey]
    if (saved !== undefined) {
      setCode(saved)
    } else if (schemas.length > 0) {
      setCode(`-- Viết câu lệnh SQL cho Bài ${selectedTaskIdx + 1}\nSELECT * FROM ${schemas[0].name} LIMIT 5;`)
    } else {
      setCode(defaultStarterQuery)
    }
    setShowSolution(false)
  }, [exKey, schemas, defaultStarterQuery]) // eslint-disable-line react-hooks/exhaustive-deps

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
    (sqlText: string, rowCount: number) => {
      const stripped = sqlText.replace(/--.*$/gm, '').trim()
      // 1) = NULL or <> NULL or != NULL
      if (/(?:=|<>|!=)\s*null\b/i.test(stripped)) {
        triggerBuddy({
          mood: 'failed',
          pose: 'oops',
          text: 'Bẫy 3VL! Đừng viết `= NULL` hay `<> NULL`, dùng `IS NULL` nha anh!',
          durationMs: 7500,
        })
        return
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
        return
      }
      // 3) CASE WHEN without ELSE
      if (/\bCASE\b/i.test(stripped) && !/\bELSE\b/i.test(stripped)) {
        triggerBuddy({
          mood: 'thinking',
          pose: 'think',
          text: '`CASE WHEN` đang thiếu `ELSE` kìa anh — dòng lọt lưới sẽ thành `NULL` đó!',
          durationMs: 7000,
        })
        return
      }
      // 4) LIMIT without ORDER BY (excluding quick table peek SELECT * FROM x LIMIT n)
      if (/\bLIMIT\b/i.test(stripped) && !/\bORDER\s+BY\b/i.test(stripped) && /\bWHERE\b/i.test(stripped)) {
        triggerBuddy({
          mood: 'thinking',
          pose: 'think',
          text: 'Dùng `LIMIT` mà quên `ORDER BY` là thứ tự dòng nhảy hên xui nha anh!',
          durationMs: 7000,
        })
        return
      }

      triggerBuddy({
        mood: rowCount > 0 ? 'review' : 'thinking',
        pose: rowCount > 0 ? 'proud' : 'think',
        text:
          rowCount > 0
            ? `Ra ${rowCount} dòng mượt mà! Đúng đề rồi thì bấm "Xong bài này" nhận Xương nhé!`
            : 'Chạy êm nhưng ra 0 dòng — anh soát lại điều kiện `WHERE` và `NULL` xem!',
        durationMs: 5500,
      })
    },
    [triggerBuddy]
  )

  const executeSql = useCallback(
    (sqlToRun?: string) => {
      const target = (sqlToRun ?? code).trim()
      if (!target || !dbRef.current) return
      const t0 = performance.now()
      try {
        const res = dbRef.current.exec(target)
        const elapsed = Math.round((performance.now() - t0) * 10) / 10
        setQueryResults(res)
        setQueryError(null)
        setExecMs(elapsed)
        inspectSchemas(dbRef.current)
        const rows = res.length ? res[0].values.length : 0
        sniffSqlPitfalls(target, rows)
      } catch (err) {
        const msg = err instanceof Error ? err.message : String(err)
        setQueryResults(null)
        setQueryError(msg)
        setExecMs(null)
        triggerBuddy({
          mood: 'failed',
          pose: 'oops',
          text: `Lỗi cú pháp rồi (${msg}). Anh soi lại dấu phẩy hoặc tên cột nhé!`,
          durationMs: 7500,
        })
      }
    },
    [code, inspectSchemas, sniffSqlPitfalls, triggerBuddy]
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
            className={`px-2.5 py-1 rounded-md text-xs font-medium flex items-center gap-1.5 cursor-pointer transition-colors ${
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
            className={`px-2.5 py-1 rounded-md text-xs font-medium flex items-center gap-1.5 cursor-pointer transition-colors ${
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
            className={`px-2.5 py-1 rounded-md text-xs font-medium cursor-pointer transition-colors ${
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
            <span className={`w-1.5 h-1.5 rounded-full ${dbReady ? 'bg-emerald-500' : 'bg-amber-500'}`} />
            {dbReady ? 'SQLite WASM Ready' : dbError ? 'DB Error' : 'Loading...'}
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
                    setTimeout(() => executeSql(q), 30)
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
                    const active = idx === selectedTaskIdx
                    return (
                      <button
                        key={idx}
                        type="button"
                        onClick={() => setSelectedTaskIdx(idx)}
                        className={`px-2.5 py-1 rounded-lg text-xs font-medium flex items-center gap-1 transition-colors cursor-pointer border ${
                          active
                            ? 'bg-blue-600 text-white border-blue-600'
                            : solved
                              ? 'bg-emerald-50 text-emerald-700 border-emerald-200 dark:bg-emerald-950/40 dark:text-emerald-300 dark:border-emerald-800'
                              : 'bg-slate-50 text-slate-700 border-slate-200 dark:bg-slate-800/70 dark:text-slate-300 dark:border-slate-700 hover:bg-slate-100'
                        }`}
                      >
                        {solved ? <CheckCircle2 className="w-3 h-3" /> : <Circle className="w-3 h-3 opacity-60" />}
                        <span>Bài {idx + 1}</span>
                      </button>
                    )
                  })}
                </div>

                <button
                  type="button"
                  onClick={() => toggleExerciseSolved(exKey)}
                  className={`px-3 py-1 rounded-lg text-xs font-bold flex items-center gap-1.5 cursor-pointer border transition-colors shrink-0 ${
                    isSolved
                      ? 'bg-emerald-600 text-white border-emerald-600'
                      : 'bg-white dark:bg-slate-800 text-slate-700 dark:text-slate-200 border-slate-300 dark:border-slate-700 hover:border-emerald-500'
                  }`}
                >
                  <CheckCircle2 className="w-3.5 h-3.5" />
                  <span>{isSolved ? 'Đã giải' : 'Xong bài này'}</span>
                </button>
              </div>

              {currentTask && (
                <div className="p-2.5 rounded-lg bg-slate-50 dark:bg-slate-900/90 border border-slate-200/80 dark:border-slate-800 text-xs text-slate-700 dark:text-slate-300 whitespace-pre-wrap max-h-32 overflow-y-auto leading-relaxed">
                  {currentTask.prompt}
                </div>
              )}
            </div>
          )}

          {/* CodeMirror SQL Editor */}
          <div className="border-b border-slate-200 dark:border-slate-800">
            <CodeMirror
              value={code}
              height="185px"
              theme={theme === 'dark' ? oneDark : 'light'}
              extensions={[sqlLang({ schema: sqlCompletionSchema }), runKeymap]}
              onChange={handleCodeChange}
              basicSetup={{
                lineNumbers: true,
                foldGutter: false,
                highlightActiveLine: true,
                autocompletion: true,
              }}
              className="text-[13px]"
            />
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
                      executeSql(currentSolution.codeOnly)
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
                <pre className="m-0 p-2.5 rounded-lg bg-slate-900 text-slate-100 text-xs overflow-x-auto whitespace-pre-wrap">
                  {currentSolution.fullText}
                </pre>
              </div>
            )}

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
