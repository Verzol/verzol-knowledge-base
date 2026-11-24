declare module 'sql.js' {
  export interface QueryExecResult {
    columns: string[]
    values: Array<Array<number | string | Uint8Array | null>>
  }

  export class Database {
    constructor(data?: ArrayLike<number> | Buffer | null)
    run(sql: string, params?: unknown[] | Record<string, unknown>): this
    exec(sql: string, params?: unknown[] | Record<string, unknown>): QueryExecResult[]
    close(): void
  }

  export interface SqlJsStatic {
    Database: typeof Database
  }

  export interface SqlJsConfig {
    locateFile?: (file: string) => string
  }

  export default function initSqlJs(config?: SqlJsConfig): Promise<SqlJsStatic>
}
