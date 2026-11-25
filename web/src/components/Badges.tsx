import React from 'react'
import type { Confidence, Domain, NoteStatus, NoteType } from '../types'
import { domainInfo, typeInfo } from '../lib/taxonomy'

export function StatusBadge({ status }: { status: NoteStatus }) {
  const styles: Record<NoteStatus, string> = {
    seed: 'bg-amber-50 text-amber-700 border-amber-200 dark:bg-amber-950/50 dark:text-amber-300 dark:border-amber-800/70',
    growing: 'bg-blue-50 text-blue-700 border-blue-200 dark:bg-blue-950/50 dark:text-blue-300 dark:border-blue-800/70',
    evergreen: 'bg-emerald-50 text-emerald-700 border-emerald-200 dark:bg-emerald-950/50 dark:text-emerald-300 dark:border-emerald-800/70',
  }
  const dots: Record<NoteStatus, string> = {
    seed: 'bg-amber-500',
    growing: 'bg-blue-500',
    evergreen: 'bg-emerald-500',
  }
  return (
    <span className={`inline-flex items-center h-6 px-2.5 rounded-full text-xs border whitespace-nowrap gap-1.5 font-semibold ${styles[status] || styles.seed}`}>
      <span className={`w-2 h-2 rounded-full ${dots[status] || dots.seed}`} />
      {status}
    </span>
  )
}

export function ConfidenceBadge({ confidence }: { confidence: Confidence }) {
  const styles: Record<Confidence, string> = {
    low: 'bg-slate-100 text-slate-600 border-slate-200 dark:bg-slate-800/70 dark:text-slate-300 dark:border-slate-700',
    medium: 'bg-indigo-50 text-indigo-700 border-indigo-200 dark:bg-indigo-950/50 dark:text-indigo-300 dark:border-indigo-800/70',
    high: 'bg-teal-50 text-teal-700 border-teal-200 dark:bg-teal-950/50 dark:text-teal-300 dark:border-teal-800/70',
  }
  return (
    <span className={`inline-flex items-center h-6 px-2.5 rounded-full text-xs border whitespace-nowrap font-semibold ${styles[confidence] || styles.low}`}>
      độ chắc: {confidence}
    </span>
  )
}

export function DomainBadge({ domain }: { domain: Domain }) {
  return (
    <span className="inline-flex items-center h-6 px-2.5 rounded-full text-xs border whitespace-nowrap gap-1.5 font-semibold bg-[var(--bg-subtle)] text-[var(--text-secondary)] border-[var(--border-subtle)]">
      <span className="w-2 h-2 rounded-full shrink-0" style={{ backgroundColor: domainInfo(domain).color }} />
      {domainInfo(domain).label}
    </span>
  )
}

export function TypeBadge({ type }: { type: NoteType }) {
  return (
    <span className="inline-flex items-center h-6 px-2.5 rounded-full text-xs border whitespace-nowrap font-bold bg-[var(--bg-subtle)] text-[var(--text-secondary)] border-transparent">
      {typeInfo(type).label}
    </span>
  )
}

export function domainLabel(domain: Domain): string {
  return domainInfo(domain).label
}

export function typeLabel(type: NoteType): string {
  return typeInfo(type).label
}
