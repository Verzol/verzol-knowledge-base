// Single source of truth for domains, note types and statuses.
// Sidebar, filters, badges and the knowledge graph all read from here,
// so labels and colours never drift between pages.
import type { Domain, NoteStatus, NoteType } from '../types'

export interface TaxonomyEntry<T extends string> {
  id: T
  label: string
  /** Solid colour used for dots, graph nodes and legend swatches. */
  color: string
}

export const DOMAINS: TaxonomyEntry<Domain>[] = [
  { id: 'data-engineering', label: 'Data Engineering', color: '#2563eb' },
  { id: 'banking', label: 'Banking', color: '#10b981' },
  { id: 'project-management', label: 'Project Mgmt', color: '#f59e0b' },
  { id: 'english-teaching', label: 'English Teaching', color: '#a855f7' },
  { id: 'general', label: 'General', color: '#64748b' },
]

// Graph colours: each type has a clearly different hue (lesson teal vs glossary rose).
export const NOTE_TYPES: TaxonomyEntry<NoteType>[] = [
  { id: 'knowledge', label: 'Tri thức', color: '#1e4db7' },
  { id: 'lesson', label: 'Bài học', color: '#0d9488' },
  { id: 'finding', label: 'Phát hiện (TIL)', color: '#d97706' },
  { id: 'experience', label: 'Kinh nghiệm', color: '#9333ea' },
  { id: 'resource', label: 'Tài liệu', color: '#64748b' },
  { id: 'glossary', label: 'Thuật ngữ', color: '#e11d48' },
]

export const STATUSES: TaxonomyEntry<NoteStatus>[] = [
  { id: 'seed', label: 'seed', color: '#f59e0b' },
  { id: 'growing', label: 'growing', color: '#3b82f6' },
  { id: 'evergreen', label: 'evergreen', color: '#10b981' },
]

function lookup<T extends string>(list: TaxonomyEntry<T>[]) {
  const map = new Map(list.map((e) => [e.id, e]))
  return (id: T): TaxonomyEntry<T> => map.get(id) ?? { id, label: id, color: '#64748b' }
}

export const domainInfo = lookup(DOMAINS)
export const typeInfo = lookup(NOTE_TYPES)
export const statusInfo = lookup(STATUSES)

/** Count items per key, for option badges in filters. */
export function countBy<T, K extends string>(items: T[], key: (item: T) => K): Record<string, number> {
  const out: Record<string, number> = {}
  for (const it of items) {
    const k = key(it)
    out[k] = (out[k] || 0) + 1
  }
  return out
}
