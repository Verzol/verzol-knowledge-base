import React, { useEffect, useRef, useState } from 'react'
import type { QueryExecResult } from 'sql.js'
import { ChevronDown, Table2 } from 'lucide-react'
import type { LabTableDoc } from '../types'

// Large lab tables (the capstone has ~10k transactions) only render a preview; queries still see every row.
const PREVIEW_ROWS = 200

export interface LabTableSchema {
  name: string
  rowCount: number
  columns: Array<{ name: string; type: string; notnull: boolean; pk: boolean }>
}

// The "Dữ liệu" tab: what the lab is about, what each table and column means,
// and the actual rows, so a learner knows the data before writing a query.
export function LabDataPanel({
  intro,
  schemas,
  docs,
  focusTable,
  focusAt,
  runQuery,
}: {
  intro: string
  schemas: LabTableSchema[]
  docs: LabTableDoc[]
  focusTable: string | null
  /** Changes on every request, so clicking the same table again scrolls to it again. */
  focusAt: number
  runQuery: (sql: string) => QueryExecResult | null
}) {
  const [open, setOpen] = useState<Record<string, boolean>>({})
  const refs = useRef<Record<string, HTMLDivElement | null>>({})

  useEffect(() => {
    if (!focusTable) return
    setOpen((o) => ({ ...o, [focusTable]: true }))
    requestAnimationFrame(() => refs.current[focusTable]?.scrollIntoView({ behavior: 'smooth', block: 'start' }))
  }, [focusTable, focusAt])

  const docFor = (name: string) => docs.find((d) => d.name.toLowerCase() === name.toLowerCase())

  return (
    <div className="flex-1 overflow-y-auto p-4 space-y-4">
      {intro && (
        <div className="rounded-xl border border-[#cde3fa] dark:border-blue-900/60 bg-[#eaf5ff]/70 dark:bg-blue-950/25 px-4 py-3.5 space-y-1.5">
          <div className="text-xs font-extrabold uppercase tracking-wider text-[var(--vk-cobalt)] dark:text-blue-300">
            Bối cảnh
          </div>
          <p className="text-[14px] leading-relaxed text-slate-700 dark:text-slate-300">{intro}</p>
        </div>
      )}

      {schemas.map((tbl) => {
        const doc = docFor(tbl.name)
        const isOpen = Boolean(open[tbl.name])
        const rows = isOpen ? runQuery(`SELECT * FROM ${tbl.name} LIMIT ${PREVIEW_ROWS};`) : null
        return (
          <div
            key={tbl.name}
            ref={(el) => {
              refs.current[tbl.name] = el
            }}
            className={`scroll-mt-3 rounded-xl border bg-[var(--bg-surface)] overflow-hidden ${
              focusTable === tbl.name ? 'border-[var(--vk-cobalt)]' : 'border-slate-200 dark:border-slate-800'
            }`}
          >
            <div className="px-4 py-3 bg-slate-50 dark:bg-slate-900/70 border-b border-slate-200 dark:border-slate-800 space-y-1">
              <div className="flex items-center gap-2">
                <Table2 className="w-4 h-4 text-[var(--vk-cobalt)] dark:text-blue-300" />
                <span className="font-mono text-sm font-bold text-slate-900 dark:text-slate-100">{tbl.name}</span>
                <span className="text-xs text-slate-500 dark:text-slate-400">{tbl.rowCount} dòng</span>
              </div>
              {doc?.description && (
                <p className="text-[13px] text-slate-600 dark:text-slate-400">
                  {doc.description.charAt(0).toUpperCase() + doc.description.slice(1)}
                </p>
              )}
            </div>

            <div className="divide-y divide-slate-100 dark:divide-slate-800/70">
              {tbl.columns.map((c) => {
                const meaning = doc?.columns[c.name]
                return (
                  <div key={c.name} className="px-4 py-2 grid grid-cols-[minmax(7.5rem,auto)_1fr] gap-x-4 gap-y-0.5 items-baseline">
                    <div className="flex items-center gap-1.5 min-w-0">
                      <span className="font-mono text-[13px] font-semibold text-slate-900 dark:text-slate-100">{c.name}</span>
                      {c.pk && (
                        <span className="px-1 rounded text-[10px] font-bold bg-amber-100 text-amber-800 dark:bg-amber-950 dark:text-amber-300">
                          PK
                        </span>
                      )}
                    </div>
                    <div className="text-[13px] text-slate-600 dark:text-slate-400 leading-snug">
                      {meaning || <span className="italic text-slate-400">Chưa có mô tả</span>}
                      <span className="ml-2 font-mono text-[11px] text-slate-400 dark:text-slate-500 whitespace-nowrap">
                        {c.type || 'ANY'}
                        {!c.notnull && !c.pk ? ' · có thể NULL' : ''}
                      </span>
                    </div>
                  </div>
                )
              })}
            </div>

            <button
              type="button"
              onClick={() => setOpen((o) => ({ ...o, [tbl.name]: !isOpen }))}
              aria-expanded={isOpen}
              className="w-full px-4 py-2.5 border-t border-slate-200 dark:border-slate-800 flex items-center justify-between text-[13px] font-semibold text-[var(--vk-cobalt)] dark:text-blue-300 hover:bg-slate-50 dark:hover:bg-slate-900 cursor-pointer"
            >
              <span>
                {isOpen
                  ? 'Ẩn dữ liệu'
                  : tbl.rowCount > PREVIEW_ROWS
                    ? `Xem ${PREVIEW_ROWS} dòng đầu (trên tổng ${tbl.rowCount} dòng)`
                    : `Xem toàn bộ ${tbl.rowCount} dòng dữ liệu`}
              </span>
              <ChevronDown className={`w-4 h-4 transition-transform ${isOpen ? 'rotate-180' : ''}`} />
            </button>

            {isOpen && rows && (
              <div className="overflow-x-auto border-t border-slate-200 dark:border-slate-800">
                <table className="w-full text-left border-collapse text-xs">
                  <thead>
                    <tr className="bg-slate-100 dark:bg-slate-800/80">
                      {rows.columns.map((col) => (
                        <th key={col} className="px-2.5 py-2 font-mono font-semibold text-slate-700 dark:text-slate-200 whitespace-nowrap">
                          {col}
                        </th>
                      ))}
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-slate-100 dark:divide-slate-800/70 font-mono">
                    {rows.values.map((row, rIdx) => (
                      <tr key={rIdx}>
                        {row.map((val, vIdx) => (
                          <td key={vIdx} className="px-2.5 py-1.5 whitespace-nowrap text-slate-800 dark:text-slate-200">
                            {val === null ? (
                              <span className="px-1.5 rounded text-[10px] italic bg-slate-100 dark:bg-slate-800 text-slate-400">NULL</span>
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
            )}
          </div>
        )
      })}
    </div>
  )
}
