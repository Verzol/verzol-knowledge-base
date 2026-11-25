import React, { useMemo } from 'react'

// Turns a lab task written as hard-wrapped SQL comments into a readable brief:
// a numbered title with its topic, one row per requirement, nested lists kept,
// and column names, quoted values and SQL keywords shown as code.

const SQL_KEYWORDS = new Set([
  'SELECT', 'FROM', 'WHERE', 'AND', 'OR', 'NOT', 'IN', 'IS', 'NULL', 'LIKE', 'ILIKE', 'BETWEEN',
  'ORDER', 'BY', 'GROUP', 'HAVING', 'LIMIT', 'OFFSET', 'DISTINCT', 'AS', 'ASC', 'DESC',
  'CASE', 'WHEN', 'THEN', 'ELSE', 'END', 'COALESCE', 'NULLIF', 'CAST', 'COUNT', 'SUM', 'AVG',
  'MIN', 'MAX', 'JOIN', 'LEFT', 'RIGHT', 'INNER', 'OUTER', 'ON', 'UNION', 'ALL', 'WITH',
  'TIMESTAMP', 'DATE', 'INTERVAL', 'TRUE', 'FALSE', 'UNKNOWN', 'OVER', 'PARTITION', 'ROUND',
])

type Block =
  | { kind: 'step'; text: string }
  | { kind: 'code'; text: string }
  | { kind: 'situation'; text: string }
  | { kind: 'field'; label: string; note: string; text: string; items: Item[] }
  | Item

type Item = { kind: 'item'; depth: number; text: string; num?: string }

const LIST_MARKER = /^([-+*]|\d+[).])\s+/
// Split after . ! ? when the next sentence starts with a capital letter (Vietnamese included).
const SENTENCE_BREAK = /(?<=[.!?])\s+(?=\p{Lu})/u
// Labelled lines of the lab task format, for example "Bảng: payment_orders".
const FIELD = /^(Tình huống|Bảng|Cột kết quả|Điều kiện|Sắp xếp|Giới hạn|Lưu ý|Yêu cầu|Câu query nháp)\s*(\([^)]*\))?\s*:\s*(.*)$/i

function parsePrompt(prompt: string) {
  const lines = prompt.split('\n').filter((l) => !/^\s*=+\s*$/.test(l))
  let label = ''
  let topic = ''
  const head = lines[0]?.trim() ?? ''
  const hm = head.match(/^(Bài\s*\d+)\s*(?:\((.+)\))?\s*[:.]?\s*(.*)$/i)
  if (hm) {
    label = hm[1]
    topic = hm[2] ?? ''
    lines.shift()
    // Old one-line format: "Bài 1. Lấy full_name ..." keeps its text as the first requirement.
    if (hm[3]) lines.unshift(hm[3])
  }

  const blocks: Block[] = []
  let para: string[] = []
  const flushPara = () => {
    if (!para.length) return
    for (const s of para.join(' ').split(SENTENCE_BREAK)) {
      if (s.trim()) blocks.push({ kind: 'step', text: s.trim() })
    }
    para = []
  }

  let code = null as string[] | null
  const flushCode = () => {
    if (code?.length) blocks.push({ kind: 'code', text: code.join('\n') })
    code = null
  }

  let prevBlank = true
  let inField = false
  for (const raw of lines) {
    if (!raw.trim()) {
      flushPara()
      flushCode()
      prevBlank = true
      inField = false
      continue
    }
    const wasBlank = prevBlank
    prevBlank = false
    // A query quoted inside the brief starts after a blank line with a statement keyword
    // and runs to the next blank line.
    if (code) {
      code.push(raw)
      continue
    }
    if (wasBlank && /^(SELECT|WITH|INSERT|UPDATE|DELETE)\b/.test(raw)) {
      flushPara()
      code = [raw]
      continue
    }
    const indent = raw.length - raw.trimStart().length
    const text = raw.trim()
    const field = indent === 0 ? text.match(FIELD) : null
    const marker = text.match(LIST_MARKER)
    const last = blocks[blocks.length - 1]
    if (field) {
      flushPara()
      const name = field[1]
      if (/^tình huống$/i.test(name)) blocks.push({ kind: 'situation', text: field[3] })
      else blocks.push({ kind: 'field', label: name, note: (field[2] ?? '').replace(/^\(|\)$/g, ''), text: field[3], items: [] })
      inField = true
    } else if (marker) {
      flushPara()
      const num = /^\d/.test(marker[1]) ? marker[1].replace(/[).]$/, '') : undefined
      const item: Item = { kind: 'item', depth: indent >= 5 ? 2 : 1, text: text.slice(marker[0].length), num }
      // Items right after a labelled line belong to it, so they render beside the label.
      if (inField && last?.kind === 'field') last.items.push(item)
      else blocks.push(item)
    } else if (indent > 0 && !para.length && (last?.kind === 'item' || (last?.kind === 'field' && last.items.length))) {
      // Wrapped continuation of the previous list item.
      const target = last.kind === 'field' ? last.items[last.items.length - 1] : last
      target.text += ' ' + text
    } else if (indent === 0 && !para.length && inField && last?.kind === 'situation') {
      last.text += ' ' + text
    } else if (indent === 0 && !para.length && inField && last?.kind === 'field' && !last.items.length) {
      // Wrapped continuation of a labelled line.
      last.text += (last.text ? ' ' : '') + text
    } else {
      inField = false
      para.push(text)
    }
  }
  flushPara()
  flushCode()
  return { label, topic, blocks }
}

const TOKEN =
  /('[^']*')|((?<![\p{L}\d_])[a-z][a-z0-9_]*(?![\p{L}\d_]))|((?<!\p{L})\p{Lu}{2,}(?:\s+\p{Lu}{2,})*(?!\p{L}))/gu

function renderInline(text: string, identifiers: Set<string>): React.ReactNode[] {
  const out: React.ReactNode[] = []
  let last = 0
  let key = 0
  for (const m of text.matchAll(TOKEN)) {
    const [whole, quoted, ident, upper] = m
    const start = m.index ?? 0
    let node: React.ReactNode = null
    if (quoted) {
      node = <code key={key++} className="vk-task-code">{quoted}</code>
    } else if (ident) {
      if (ident.includes('_') || identifiers.has(ident)) {
        node = <code key={key++} className="vk-task-code">{ident}</code>
      }
    } else if (upper) {
      const words = upper.split(/\s+/)
      if (words.every((w) => SQL_KEYWORDS.has(w))) {
        node = <code key={key++} className="vk-task-code vk-task-kw">{upper}</code>
      } else if (/[^\x00-\x7F]/.test(upper)) {
        node = <strong key={key++} className="font-bold text-[var(--text-primary)]">{upper}</strong>
      }
    }
    if (!node) continue
    if (start > last) out.push(text.slice(last, start))
    out.push(node)
    last = start + whole.length
  }
  if (last < text.length) out.push(text.slice(last))
  return out
}

export function LabTaskPrompt({
  prompt,
  identifiers,
  expected,
  onOpenTable,
}: {
  prompt: string
  identifiers: Set<string>
  /** Shape of the reference result: shown so the learner knows what "done" looks like. */
  expected?: { columns: string[]; rows: number } | null
  onOpenTable?: (name: string) => void
}) {
  const { label, topic, blocks } = useMemo(() => parsePrompt(prompt), [prompt])

  const tableChips = (text: string) =>
    text.split(/\s*,\s*/).map((name, i) => {
      const clean = name.replace(/[.;]$/, '')
      return (
        <React.Fragment key={clean}>
          {i > 0 && ', '}
          {onOpenTable ? (
            <button
              type="button"
              onClick={() => onOpenTable(clean)}
              title="Xem cột và dữ liệu của bảng"
              className="vk-task-code vk-task-table cursor-pointer"
            >
              {clean} →
            </button>
          ) : (
            <code className="vk-task-code">{clean}</code>
          )}
        </React.Fragment>
      )
    })

  const renderItem = (it: Item, key: number, inField: boolean) => {
    const pad = inField ? (it.depth === 2 ? 'pl-5' : '') : it.depth === 2 ? 'pl-10' : 'pl-5'
    return (
      <li key={key} className={`flex gap-2 ${pad}`}>
        {it.num ? (
          <span className="shrink-0 min-w-4 font-bold text-[var(--vk-cobalt)] dark:text-blue-300">{it.num}.</span>
        ) : (
          <span className="mt-[0.6em] w-1.5 h-1.5 rounded-sm border border-slate-400 dark:border-slate-500 shrink-0" aria-hidden />
        )}
        <span>{renderInline(it.text, identifiers)}</span>
      </li>
    )
  }

  return (
    <div className="rounded-xl border border-slate-200 dark:border-slate-800 bg-slate-50 dark:bg-slate-900/80">
      {(label || topic) && (
        <div className="px-4 pt-3 pb-2.5 border-b border-slate-200/80 dark:border-slate-800 flex items-start gap-2.5">
          {label && (
            <span className="shrink-0 px-2 py-0.5 rounded-md text-xs font-extrabold bg-[var(--vk-cobalt)] text-white">
              {label}
            </span>
          )}
          {topic && (
            <span className="vk-heading text-[15px] font-bold leading-snug text-[var(--text-primary)]">{topic}</span>
          )}
        </div>
      )}
      <ul className="px-4 py-3 space-y-2 text-[14px] leading-relaxed text-slate-700 dark:text-slate-300">
        {blocks.map((b, i) => {
          if (b.kind === 'code') {
            return (
              <li key={i}>
                <pre className="px-3.5 py-3 rounded-lg bg-[#091324] text-slate-200 text-[13px] leading-relaxed overflow-x-auto">
                  {b.text}
                </pre>
              </li>
            )
          }
          if (b.kind === 'situation') {
            return (
              <li key={i} className="pb-1 text-slate-600 dark:text-slate-400 italic">
                {renderInline(b.text, identifiers)}
              </li>
            )
          }
          if (b.kind === 'field') {
            return (
              <li key={i} className="flex gap-3 pt-0.5">
                <span className="w-[6.75rem] shrink-0 pt-[3px] leading-tight">
                  <span className="block text-[11.5px] font-extrabold uppercase tracking-wide text-slate-500 dark:text-slate-400">
                    {b.label}
                  </span>
                  {b.note && <span className="block text-[11px] text-slate-400 dark:text-slate-500">{b.note}</span>}
                </span>
                <div className="min-w-0 flex-1 space-y-1.5">
                  {b.text && (
                    <div>{/^bảng$/i.test(b.label) ? tableChips(b.text) : renderInline(b.text, identifiers)}</div>
                  )}
                  {b.items.length > 0 && (
                    <ul className="space-y-1.5">{b.items.map((it, j) => renderItem(it, j, true))}</ul>
                  )}
                </div>
              </li>
            )
          }
          if (b.kind === 'step') {
            return (
              <li key={i} className="flex gap-2.5">
                <span className="mt-[0.6em] w-1.5 h-1.5 rounded-full bg-[var(--vk-cobalt)] shrink-0" aria-hidden />
                <span>{renderInline(b.text, identifiers)}</span>
              </li>
            )
          }
          return renderItem(b, i, false)
        })}
      </ul>
      {expected && (
        <div className="mx-4 mb-3 px-3 py-2 rounded-lg border border-emerald-200 dark:border-emerald-900/70 bg-emerald-50/70 dark:bg-emerald-950/30 text-[13px] text-emerald-900 dark:text-emerald-200 flex flex-wrap items-baseline gap-x-2 gap-y-1">
          <span className="font-bold">Kết quả đúng:</span>
          <span>
            {expected.rows} dòng, {expected.columns.length} cột
          </span>
          <span className="font-mono text-[12px] text-emerald-800/80 dark:text-emerald-300/80">
            ({expected.columns.join(', ')})
          </span>
        </div>
      )}
    </div>
  )
}
