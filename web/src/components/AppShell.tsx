import React, { useCallback, useEffect, useState } from 'react'
import { Link, useLocation } from 'react-router-dom'
import { Download, Menu, Upload, X } from 'lucide-react'
import { useApp } from '../context/AppContext'
import { SideRail } from './SideRail'
import { VerzolSearchIcon } from './VerzolIcons'

const RAIL_KEY = 'vk-rail-collapsed'

function readRailPref(): boolean {
  try {
    return window.localStorage.getItem(RAIL_KEY) === '1'
  } catch {
    return false
  }
}

export function AppShell({ children }: { children: React.ReactNode }) {
  const { setSearchOpen, exportProgressJson, importProgressJson } = useApp()
  const location = useLocation()
  const isCourseStudio = /^\/courses\/[^/]+\/[^/]+/.test(location.pathname)

  const [mobileMenuOpen, setMobileMenuOpen] = useState(false)
  const [backupModalOpen, setBackupModalOpen] = useState(false)
  const [importText, setImportText] = useState('')
  const [importMsg, setImportMsg] = useState<string | null>(null)

  // Expanded by default; the owner collapses it. Course Studio starts collapsed
  // to leave room for the split pane, without touching the saved preference.
  const [railCollapsed, setRailCollapsed] = useState<boolean>(readRailPref)
  const [studioRailCollapsed, setStudioRailCollapsed] = useState(true)
  const collapsed = isCourseStudio ? studioRailCollapsed : railCollapsed

  const toggleRail = useCallback(() => {
    if (isCourseStudio) {
      setStudioRailCollapsed((c) => !c)
      return
    }
    setRailCollapsed((c) => {
      const next = !c
      try {
        window.localStorage.setItem(RAIL_KEY, next ? '1' : '0')
      } catch {
        /* storage unavailable: keep the in-memory state */
      }
      return next
    })
  }, [isCourseStudio])

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && !e.shiftKey && !e.altKey && e.key.toLowerCase() === 'b') {
        e.preventDefault()
        toggleRail()
      }
    }
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  }, [toggleRail])

  const handleDownloadBackup = () => {
    const blob = new Blob([exportProgressJson()], { type: 'application/json' })
    const url = URL.createObjectURL(blob)
    const a = document.createElement('a')
    a.href = url
    a.download = `verzol-kb-progress-${new Date().toISOString().slice(0, 10)}.json`
    a.click()
    URL.revokeObjectURL(url)
  }

  return (
    <div className="h-full flex bg-[var(--bg-app)] text-[var(--text-primary)]">
      <aside
        aria-label="Thanh bên"
        className={`hidden lg:block shrink-0 border-r border-[var(--border-subtle)] bg-[var(--bg-surface)] transition-[width] duration-200 ease-out motion-reduce:transition-none overflow-hidden ${
          collapsed ? 'w-16' : 'w-60'
        }`}
      >
        <SideRail
          collapsed={collapsed}
          onToggleCollapsed={toggleRail}
          onOpenBackup={() => setBackupModalOpen(true)}
        />
      </aside>

      {mobileMenuOpen && (
        <div
          onClick={() => setMobileMenuOpen(false)}
          className="lg:hidden fixed inset-0 z-70 bg-slate-950/60 backdrop-blur-xs flex"
        >
          <aside
            onClick={(e) => e.stopPropagation()}
            className="w-72 h-full bg-[var(--bg-surface)] border-r border-[var(--border-subtle)] shadow-2xl"
          >
            <SideRail
              collapsed={false}
              onNavigate={() => setMobileMenuOpen(false)}
              onClose={() => setMobileMenuOpen(false)}
              onOpenBackup={() => {
                setMobileMenuOpen(false)
                setBackupModalOpen(true)
              }}
            />
          </aside>
        </div>
      )}

      <div className="flex-1 flex flex-col min-w-0 h-full overflow-hidden">
        {!isCourseStudio && (
          <header className="lg:hidden h-14 px-4 border-b border-[var(--border-subtle)] bg-[var(--bg-surface)] flex items-center justify-between shrink-0">
            <button
              type="button"
              onClick={() => setMobileMenuOpen(true)}
              className="p-2 rounded-xl text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)]"
            >
              <Menu className="w-5 h-5" />
            </button>
            <Link to="/" className="font-extrabold text-base vk-heading">
              Verzol Studio
            </Link>
            <button
              type="button"
              onClick={() => setSearchOpen(true)}
              className="p-2 rounded-xl text-[var(--text-secondary)]"
            >
              <VerzolSearchIcon className="w-5.5 h-5.5" />
            </button>
          </header>
        )}

        <main className={`flex-1 min-h-0 ${isCourseStudio ? 'overflow-hidden' : 'overflow-y-auto'}`}>
          {React.isValidElement(children)
            ? React.cloneElement(children as React.ReactElement<{ onOpenSidebar?: () => void }>, {
                onOpenSidebar: () => setMobileMenuOpen(true),
              })
            : children}
        </main>
      </div>

      {/* Clean Progress Backup Modal */}
      {backupModalOpen && (
        <div
          onClick={() => setBackupModalOpen(false)}
          className="fixed inset-0 z-90 bg-slate-950/60 backdrop-blur-xs flex items-center justify-center p-4"
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="w-full max-w-md vk-card p-6 space-y-4 shadow-2xl"
          >
            <div className="flex items-center justify-between">
              <h3 className="font-extrabold text-lg m-0">Sao lưu tiến độ</h3>
              <button
                type="button"
                onClick={() => setBackupModalOpen(false)}
                className="p-1.5 text-slate-400 hover:text-slate-600 cursor-pointer"
              >
                <X className="w-5 h-5" />
              </button>
            </div>
            <p className="text-sm text-[var(--text-secondary)] leading-relaxed m-0">
              Tiến độ được lưu tự động trên trình duyệt. Xuất hoặc nhập file JSON khi đổi máy.
            </p>
            <div>
              <button
                type="button"
                onClick={handleDownloadBackup}
                className="px-4 py-2.5 rounded-xl text-sm vk-btn-primary flex items-center gap-2 cursor-pointer"
              >
                <Download className="w-4 h-4" />
                <span>Xuất file JSON</span>
              </button>
            </div>
            <div className="pt-4 border-t border-[var(--border-subtle)] space-y-2.5">
              <label className="block text-sm font-bold">Nhập từ JSON</label>
              <textarea
                rows={4}
                value={importText}
                onChange={(e) => setImportText(e.target.value)}
                placeholder="Dán nội dung JSON vào đây..."
                className="w-full p-3 rounded-xl border-2 border-[var(--border-subtle)] bg-[var(--bg-subtle)] text-xs font-mono"
              />
              <div className="flex items-center justify-between">
                <button
                  type="button"
                  onClick={() => {
                    const ok = importProgressJson(importText)
                    setImportMsg(ok ? 'Đã khôi phục!' : 'JSON lỗi.')
                  }}
                  className="px-4 py-2 rounded-xl text-sm font-bold bg-slate-800 text-white dark:bg-slate-700 flex items-center gap-2 cursor-pointer"
                >
                  <Upload className="w-4 h-4" />
                  <span>Khôi phục</span>
                </button>
                {importMsg && <span className="text-sm font-semibold text-emerald-600 dark:text-emerald-400">{importMsg}</span>}
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}
