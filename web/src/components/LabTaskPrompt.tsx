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
  | { kind: 'item'; depth: number; text: string; num?: string }

const LIST_MARKER = /^([-+*]|\d+[).])\s+/
// Split after . ; ! ? when the next sentence starts with a capital letter (Vietnamese included).
const SENTENCE_BREAK = /(?<=[.!?])\s+(?=\p{Lu})/u

function parsePrompt(prompt: string) {
  const lines = prompt.split('\n').filter((l) => !/^\s*=+\s*$/.test(l))
  let label = ''
  let topic = ''
  const head = lines[0]?.trim() ?? ''
  const hm = head.match(/^(Bài\s*\d+)\s*(?:\((.+)\))?\s*:?\s*$/i)
  if (hm) {
    label = hm[1]
    topic = hm[2] ?? ''
    lines.shift()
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

  for (const raw of lines) {
    if (!raw.trim()) {
      flushPara()
      flushCode()
      continue
    }
    // A query quoted inside the brief starts with a statement keyword and runs to the next blank line.
    if (code) {
      code.push(raw)
      continue
    }
    if (/^(SELECT|WITH|INSERT|UPDATE|DELETE)\b/.test(raw)) {
      flushPara()
      code = [raw]
      continue
    }
    const indent = raw.length - raw.trimStart().length
    const text = raw.trim()
    const marker = text.match(LIST_MARKER)
    if (marker) {
      flushPara()
      const num = /^\d/.test(marker[1]) ? marker[1].replace(/[).]$/, '') : undefined
      blocks.push({ kind: 'item', depth: indent >= 5 ? 2 : 1, text: text.slice(marker[0].length), num })
    } else if (indent > 0 && blocks.length && blocks[blocks.length - 1].kind === 'item' && !para.length) {
      // Wrapped continuation of the previous list item.
      const last = blocks[blocks.length - 1]
      last.text += ' ' + text
    } else {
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

export function LabTaskPrompt({ prompt, identifiers }: { prompt: string; identifiers: Set<string> }) {
  const { label, topic, blocks } = useMemo(() => parsePrompt(prompt), [prompt])

  return (
    <div className="rounded-xl border border-slate-200 dark:border-slate-800 bg-slate-50 dark:bg-slate-900/80 max-h-72 overflow-y-auto">
      {(label || topic) && (
        <div className="sticky top-0 z-[1] px-4 pt-3 pb-2.5 bg-slate-50/95 dark:bg-slate-900/95 backdrop-blur border-b border-slate-200/80 dark:border-slate-800 flex items-start gap-2.5">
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
        {blocks.map((b, i) =>
          b.kind === 'code' ? (
            <li key={i}>
              <pre className="m-0 px-3.5 py-3 rounded-lg bg-[#091324] text-slate-200 text-[13px] leading-relaxed overflow-x-auto">
                {b.text}
              </pre>
            </li>
          ) : b.kind === 'step' ? (
            <li key={i} className="flex gap-2.5">
              <span className="mt-[0.6em] w-1.5 h-1.5 rounded-full bg-[var(--vk-cobalt)] shrink-0" aria-hidden />
              <span>{renderInline(b.text, identifiers)}</span>
            </li>
          ) : (
            <li
              key={i}
              className={`flex gap-2 ${b.depth === 2 ? 'pl-10' : 'pl-5'}`}
            >
              {b.num ? (
                <span className="shrink-0 min-w-4 font-bold text-[var(--vk-cobalt)] dark:text-blue-300">{b.num}.</span>
              ) : (
                <span className="mt-[0.55em] w-1.5 h-1.5 rounded-sm border border-slate-400 dark:border-slate-500 shrink-0" aria-hidden />
              )}
              <span>{renderInline(b.text, identifiers)}</span>
            </li>
          ),
        )}
      </ul>
    </div>
  )
}
