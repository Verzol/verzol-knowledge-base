// Auto-grading for SQL labs: run the learner's query and the reference solution
// on two fresh copies of the lab database and compare the last result set.
import type { Database, QueryExecResult, SqlJsStatic } from 'sql.js'

export type GradeVerdict =
  | { status: 'pass'; rows: number; ordered: boolean; columnNamesDiffer: boolean }
  | { status: 'fail'; reason: string; detail?: string }
  /** Grading could not run (no solution, or the query needs state from the working DB). */
  | { status: 'skip'; reason: string }

type Cell = string | number | Uint8Array | null

function stripComments(sql: string): string {
  return sql.replace(/--.*$/gm, '').replace(/\/\*[\s\S]*?\*\//g, '')
}

/** Remove everything inside parentheses, so ORDER BY inside OVER(...) or subqueries is ignored. */
function topLevelOnly(sql: string): string {
  let depth = 0
  let out = ''
  for (const ch of sql) {
    if (ch === '(') depth++
    if (depth === 0) out += ch
    if (ch === ')') depth = Math.max(0, depth - 1)
  }
  return out
}

/** True when the reference query fixes row order, so the learner's order must match too. */
export function solutionIsOrdered(solutionSql: string): boolean {
  return /\bORDER\s+BY\b/i.test(topLevelOnly(stripComments(solutionSql)))
}

function normCell(v: Cell): string {
  if (v === null) return '∅'
  if (typeof v === 'number') {
    // 2 vs 2.0 and float noise (0.1 + 0.2) should compare equal.
    return `n:${Math.round(v * 1e6) / 1e6}`
  }
  if (v instanceof Uint8Array) return `b:${Array.from(v).join(',')}`
  return `s:${v}`
}

function rowKey(row: Cell[]): string {
  return row.map(normCell).join('␟')
}

function lastResult(res: QueryExecResult[]): QueryExecResult | null {
  return res.length ? res[res.length - 1] : null
}

function runOnFresh(SQL: SqlJsStatic, setupSql: string, query: string): QueryExecResult | null {
  let db: Database | null = null
  try {
    db = new SQL.Database()
    if (setupSql) db.run(setupSql)
    return lastResult(db.exec(query))
  } finally {
    db?.close()
  }
}

const expectedCache = new Map<string, QueryExecResult | null>()

function expectedFor(SQL: SqlJsStatic, setupSql: string, cacheKey: string, solutionSql: string) {
  let expected = expectedCache.get(cacheKey)
  if (expected === undefined) {
    try {
      expected = runOnFresh(SQL, setupSql, solutionSql)
    } catch {
      expected = null
    }
    expectedCache.set(cacheKey, expected)
  }
  return expected
}

/** Column names and row count of the reference result, shown to the learner as the target shape. */
export function expectedShape(opts: {
  SQL: SqlJsStatic
  setupSql: string
  cacheKey: string
  solutionSql: string | undefined
}): { columns: string[]; rows: number } | null {
  const { SQL, setupSql, cacheKey, solutionSql } = opts
  if (!solutionSql || !solutionSql.trim()) return null
  const expected = expectedFor(SQL, setupSql, cacheKey, solutionSql)
  return expected ? { columns: expected.columns, rows: expected.values.length } : null
}

export function gradeQuery(opts: {
  SQL: SqlJsStatic
  setupSql: string
  cacheKey: string
  userSql: string
  solutionSql: string | undefined
}): GradeVerdict {
  const { SQL, setupSql, cacheKey, userSql, solutionSql } = opts
  if (!solutionSql || !solutionSql.trim()) return { status: 'skip', reason: 'Bài này chưa có đáp án để chấm.' }

  const expected = expectedFor(SQL, setupSql, cacheKey, solutionSql)
  if (!expected) return { status: 'skip', reason: 'Đáp án không trả về bảng kết quả nên không chấm tự động.' }

  let actual: QueryExecResult | null
  try {
    actual = runOnFresh(SQL, setupSql, userSql)
  } catch {
    return { status: 'skip', reason: 'Câu lệnh cần dữ liệu đã sửa trong DB đang dùng, nên không chấm trên DB gốc.' }
  }
  if (!actual) return { status: 'fail', reason: 'Câu lệnh không trả về bảng kết quả nào.' }

  const expCols = expected.columns.length
  const actCols = actual.columns.length
  if (expCols !== actCols) {
    return {
      status: 'fail',
      reason: `Số cột chưa khớp: anh ra ${actCols} cột, đề cần ${expCols} cột.`,
      detail: `Cột mong đợi: ${expected.columns.join(', ')}`,
    }
  }

  const expRows = expected.values.length
  const actRows = actual.values.length
  if (expRows !== actRows) {
    return { status: 'fail', reason: `Số dòng chưa khớp: anh ra ${actRows} dòng, đề cần ${expRows} dòng.` }
  }

  const ordered = solutionIsOrdered(solutionSql)
  const expKeys = expected.values.map((r) => rowKey(r as Cell[]))
  const actKeys = actual.values.map((r) => rowKey(r as Cell[]))

  const sameMultiset = [...expKeys].sort().join('\n') === [...actKeys].sort().join('\n')
  if (!sameMultiset) {
    const firstBad = actKeys.findIndex((k) => !expKeys.includes(k))
    return {
      status: 'fail',
      reason: 'Đủ số dòng và số cột, nhưng giá trị chưa đúng.',
      detail: firstBad >= 0 ? `Dòng ${firstBad + 1} của anh không có trong kết quả đáp án.` : undefined,
    }
  }
  if (ordered && expKeys.join('\n') !== actKeys.join('\n')) {
    const firstBad = actKeys.findIndex((k, i) => k !== expKeys[i])
    return {
      status: 'fail',
      reason: 'Đúng dữ liệu nhưng sai thứ tự dòng.',
      detail: `Lệch từ dòng ${firstBad + 1}. Soát lại ORDER BY và cột phá hoà (tie-breaker).`,
    }
  }

  const columnNamesDiffer = expected.columns.some((c, i) => c.toLowerCase() !== actual!.columns[i].toLowerCase())
  return { status: 'pass', rows: actRows, ordered, columnNamesDiffer }
}
