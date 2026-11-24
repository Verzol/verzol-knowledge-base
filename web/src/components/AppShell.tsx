import React, { useState } from 'react'
import { Link, NavLink, useLocation } from 'react-router-dom'
import { Download, Menu, Upload, X } from 'lucide-react'
import { useApp } from '../context/AppContext'
import {
  VerzolBackupIcon,
  VerzolBoneIcon,
  VerzolBookmarkIcon,
  VerzolBriefcaseTieIcon,
  VerzolCompassIcon,
  VerzolFlameIcon,
  VerzolFlaskIcon,
  VerzolGlossaryTagIcon,
  VerzolGradCapIcon,
  VerzolGraphPawIcon,
  VerzolMoonIcon,
  VerzolNotebookPawIcon,
  VerzolResourceMouseIcon,
  VerzolSearchIcon,
  VerzolSunIcon,
} from './VerzolIcons'

export function AppShell({ children }: { children: React.ReactNode }) {
  const {
    data,
    notesByPath,
    theme,
    toggleTheme,
    setSearchOpen,
    progress,
    exportProgressJson,
    importProgressJson,
  } = useApp()
  const location = useLocation()
  const isCourseStudio = /^\/courses\/[^/]+\/[^/]+/.test(location.pathname)

  const [mobileMenuOpen, setMobileMenuOpen] = useState(false)
  const [backupModalOpen, setBackupModalOpen] = useState(false)
  const [importText, setImportText] = useState('')
  const [importMsg, setImportMsg] = useState<string | null>(null)

  const bookmarkedNotes = Object.keys(progress.bookmarks)
    .filter((p) => progress.bookmarks[p] && notesByPath[p])
    .map((p) => notesByPath[p])

  const navItems = [
    { to: '/', label: 'Tổng quan', icon: VerzolCompassIcon, end: true },
    { to: '/courses', label: 'Khóa học', icon: VerzolGradCapIcon, badge: data?.courses.length },
    { to: '/section/knowledge', label: 'Tri thức', icon: VerzolNotebookPawIcon },
    { to: '/section/finding', label: 'Phát hiện (TIL)', icon: VerzolFlaskIcon },
    { to: '/section/experience', label: 'Kinh nghiệm', icon: VerzolBriefcaseTieIcon },
    { to: '/section/resource', label: 'Tài liệu', icon: VerzolResourceMouseIcon },
    { to: '/section/glossary', label: 'Thuật ngữ', icon: VerzolGlossaryTagIcon },
    { to: '/graph', label: 'Bản đồ', icon: VerzolGraphPawIcon },
  ]

  const domains = [
    { id: 'data-engineering', label: 'Data Engineering', dot: 'bg-blue-500' },
    { id: 'banking', label: 'Banking', dot: 'bg-emerald-500' },
    { id: 'project-management', label: 'Project Mgmt', dot: 'bg-amber-500' },
    { id: 'english-teaching', label: 'English Teaching', dot: 'bg-purple-500' },
  ]

  const handleDownloadBackup = () => {
    const blob = new Blob([exportProgressJson()], { type: 'application/json' })
    const url = URL.createObjectURL(blob)
    const a = document.createElement('a')
    a.href = url
    a.download = `verzol-kb-progress-${new Date().toISOString().slice(0, 10)}.json`
    a.click()
    URL.revokeObjectURL(url)
  }

  const sidebarContent = (
    <div className="flex flex-col h-full">
      {/* Bold Clean Brand */}
      <div className="h-14 px-4 flex items-center justify-between border-b border-[var(--border-subtle)]">
        <Link
          to="/"
          onClick={() => setMobileMenuOpen(false)}
          className="flex items-center gap-2.5 font-extrabold text-base text-[var(--text-primary)] vk-heading"
        >
          <img
            src={`${import.meta.env.BASE_URL}verzol/avatars/Verzol-avatar-cam-chuot.png`}
            alt="Verzol"
            className="w-8.5 h-8.5 rounded-xl border-2 border-[#0b2240] object-cover shadow-xs"
          />
          <span>Verzol Studio</span>
        </Link>
        <button
          type="button"
          onClick={() => setMobileMenuOpen(false)}
          className="lg:hidden p-1.5 text-slate-400 hover:text-slate-600"
        >
          <X className="w-5 h-5" />
        </button>
      </div>

      {/* Alive Daily Streak & Bones Widget */}
      <div className="px-3.5 pt-3 pb-1.5">
        <div className="px-3 py-2 rounded-xl bg-[#eaf5ff] dark:bg-[#132544] border-2 border-[#cde3fa] dark:border-blue-900/70 flex items-center justify-between text-[13px] font-extrabold vk-heading">
          <span className="inline-flex items-center gap-1.5 text-[#b83b24] dark:text-[#ffb2a0]">
            <VerzolFlameIcon className="w-4.5 h-4.5" />
            <span>{progress.streakDays} ngày</span>
          </span>
          <span
            key={progress.bones}
            className="inline-flex items-center gap-1.5 text-[#1e4db7] dark:text-blue-300"
          >
            <VerzolBoneIcon className="w-4.5 h-4.5" />
            <span>{progress.bones} Xương</span>
          </span>
        </div>
      </div>

      {/* Quick Search Button */}
      <div className="px-3.5 py-1.5">
        <button
          type="button"
          onClick={() => {
            setMobileMenuOpen(false)
            setSearchOpen(true)
          }}
          className="w-full px-3 py-2 rounded-xl border-2 border-[var(--border-subtle)] bg-[var(--bg-subtle)] hover:border-[var(--vk-cobalt)] text-sm font-medium text-[var(--text-muted)] flex items-center justify-between cursor-pointer transition-colors"
        >
          <span className="flex items-center gap-2">
            <VerzolSearchIcon className="w-4.5 h-4.5" />
            <span>Tìm kiếm...</span>
          </span>
          <kbd className="px-1.5 py-0.5 text-[11px] rounded-md bg-[var(--bg-surface)] border border-[var(--border-subtle)] font-mono">
            Ctrl K
          </kbd>
        </button>
      </div>

      {/* Main Nav (15px bold, well-proportioned) */}
      <nav className="flex-1 overflow-y-auto px-3 py-1.5 space-y-0.5">
        {navItems.map((item) => {
          const Icon = item.icon
          return (
            <NavLink
              key={item.to}
              to={item.to}
              end={item.end}
              onClick={() => setMobileMenuOpen(false)}
              className={({ isActive }) =>
                `px-3 py-2 rounded-xl text-[14.5px] flex items-center justify-between transition-colors ${
                  isActive
                    ? 'bg-[#eaf5ff] text-[#1e4db7] font-bold border border-[#cde3fa] dark:bg-blue-950/60 dark:text-blue-300 dark:border-blue-800/70'
                    : 'font-semibold text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)] hover:text-[var(--text-primary)]'
                }`
              }
            >
              <span className="flex items-center gap-2.5">
                <Icon className="w-5.5 h-5.5 shrink-0" />
                <span>{item.label}</span>
              </span>
              {item.badge !== undefined && (
                <span className="px-2 py-0.5 rounded-full text-xs font-bold bg-[var(--bg-subtle)] text-[var(--text-muted)]">
                  {item.badge}
                </span>
              )}
            </NavLink>
          )
        })}

        {/* Domains with Colored Visual Dots */}
        <div className="pt-4 pb-1 px-3 text-[11px] font-extrabold uppercase tracking-wider text-[var(--text-muted)]">
          Chuyên ngành
        </div>
        {domains.map((d) => (
          <Link
            key={d.id}
            to={`/section/knowledge?domain=${d.id}`}
            onClick={() => setMobileMenuOpen(false)}
            className="flex items-center gap-2.5 px-3 py-1.5 rounded-xl text-[13.5px] font-medium text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)] hover:text-[var(--text-primary)] transition-colors"
          >
            <span className={`w-2.5 h-2.5 rounded-full ${d.dot} shrink-0`} />
            <span>{d.label}</span>
          </Link>
        ))}

        {/* Bookmarks */}
        {bookmarkedNotes.length > 0 && (
          <>
            <div className="pt-5 pb-1.5 px-3.5 text-xs font-extrabold uppercase tracking-wider text-[var(--text-muted)] flex items-center gap-1.5">
              <VerzolBookmarkIcon active className="w-4 h-4" /> Đã ghim
            </div>
            {bookmarkedNotes.map((bn) => (
              <Link
                key={bn.path}
                to={bn.routePath}
                onClick={() => setMobileMenuOpen(false)}
                className="block px-3.5 py-2 rounded-xl text-sm font-medium text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)] truncate"
              >
                {bn.title}
              </Link>
            ))}
          </>
        )}
      </nav>

      {/* Bottom Controls */}
      <div className="p-3 border-t border-[var(--border-subtle)] flex items-center justify-between gap-2">
        <button
          type="button"
          onClick={() => setBackupModalOpen(true)}
          className="px-3 py-1.5 rounded-xl text-sm font-semibold text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)] flex items-center gap-2 cursor-pointer"
        >
          <VerzolBackupIcon className="w-5 h-5" />
          <span>Sao lưu</span>
        </button>

        <button
          type="button"
          onClick={toggleTheme}
          title="Đổi giao diện Sáng / Tối"
          className="p-1.5 rounded-xl border-2 border-[var(--border-subtle)] text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)] cursor-pointer"
        >
          {theme === 'dark' ? <VerzolSunIcon className="w-5 h-5" /> : <VerzolMoonIcon className="w-5 h-5" />}
        </button>
      </div>
    </div>
  )

  return (
    <div className="h-full flex bg-[var(--bg-app)] text-[var(--text-primary)]">
      {!isCourseStudio && (
        <aside className="hidden lg:block w-60 shrink-0 border-r border-[var(--border-subtle)] bg-[var(--bg-surface)]">
          {sidebarContent}
        </aside>
      )}

      {mobileMenuOpen && (
        <div
          onClick={() => setMobileMenuOpen(false)}
          className="fixed inset-0 z-70 bg-slate-950/60 backdrop-blur-xs flex"
        >
          <aside
            onClick={(e) => e.stopPropagation()}
            className="w-72 h-full bg-[var(--bg-surface)] border-r border-[var(--border-subtle)] shadow-2xl"
          >
            {sidebarContent}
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
