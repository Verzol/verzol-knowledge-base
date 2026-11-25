import React from 'react'
import { Link, useLocation, useNavigate } from 'react-router-dom'
import { ChevronsLeft, ChevronsRight, X } from 'lucide-react'
import { useApp } from '../context/AppContext'
import { DOMAINS } from '../lib/taxonomy'
import { Tooltip } from './ui/Tooltip'
import { Menu, MenuContent, MenuItem, MenuLabel, MenuTrigger } from './ui/Menu'
import {
  VerzolBackupIcon,
  VerzolBookmarkIcon,
  VerzolBoneIcon,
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
  type VerzolIconProps,
} from './VerzolIcons'

interface SideRailProps {
  collapsed: boolean
  /** Hidden in the mobile drawer, where the rail is always expanded. */
  onToggleCollapsed?: () => void
  /** Called after any navigation, used to close the mobile drawer. */
  onNavigate?: () => void
  onClose?: () => void
  onOpenBackup: () => void
}

/** Four domain-colour dots, the collapsed icon for "Chuyên ngành". */
function DomainDotsIcon() {
  return (
    <span className="grid grid-cols-2 gap-[3px] w-5 h-5 p-[1px]">
      {DOMAINS.slice(0, 4).map((d) => (
        <span key={d.id} className="rounded-full border border-[#0b2240]/70" style={{ backgroundColor: d.color }} />
      ))}
    </span>
  )
}

const ROW =
  'relative h-10 rounded-xl flex items-center overflow-hidden whitespace-nowrap transition-colors cursor-pointer select-none'
const ROW_IDLE = 'text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)] hover:text-[var(--text-primary)]'
const ROW_ACTIVE = 'vk-rail-active text-[var(--vk-cobalt)] font-bold'
const ICON_BOX = 'w-10 h-10 grid place-items-center shrink-0'

export function SideRail({ collapsed, onToggleCollapsed, onNavigate, onClose, onOpenBackup }: SideRailProps) {
  const { data, notesByPath, progress, theme, toggleTheme, setSearchOpen } = useApp()
  const { pathname } = useLocation()
  const navigate = useNavigate()
  const go = (to: string) => {
    navigate(to)
    onNavigate?.()
  }
  // Plain Link + computed active state: Radix Slot cannot merge NavLink's function className.
  const isActive = (to: string, end?: boolean) => (end ? pathname === to : pathname === to || pathname.startsWith(`${to}/`))

  const navItems: { to: string; label: string; icon: React.ComponentType<VerzolIconProps>; end?: boolean; badge?: number }[] = [
    { to: '/', label: 'Tổng quan', icon: VerzolCompassIcon, end: true },
    { to: '/courses', label: 'Khóa học', icon: VerzolGradCapIcon, badge: data?.courses.length },
    { to: '/section/knowledge', label: 'Tri thức', icon: VerzolNotebookPawIcon },
    { to: '/section/finding', label: 'Phát hiện (TIL)', icon: VerzolFlaskIcon },
    { to: '/section/experience', label: 'Kinh nghiệm', icon: VerzolBriefcaseTieIcon },
    { to: '/section/resource', label: 'Tài liệu', icon: VerzolResourceMouseIcon },
    { to: '/section/glossary', label: 'Thuật ngữ', icon: VerzolGlossaryTagIcon },
    { to: '/graph', label: 'Bản đồ', icon: VerzolGraphPawIcon },
  ]

  const domainCounts: Record<string, number> = {}
  for (const n of data?.notes ?? []) {
    if (n.type === 'knowledge' && n.lang === 'vi') domainCounts[n.domain] = (domainCounts[n.domain] || 0) + 1
  }
  const domains = DOMAINS.filter((d) => d.id !== 'general' || domainCounts[d.id])

  const bookmarkedNotes = Object.keys(progress.bookmarks)
    .filter((p) => progress.bookmarks[p] && notesByPath[p])
    .map((p) => notesByPath[p])

  const label = (text: React.ReactNode) => (
    <span className={`min-w-0 truncate transition-opacity duration-150 ${collapsed ? 'opacity-0' : 'opacity-100'}`}>
      {text}
    </span>
  )

  return (
    <div className="flex flex-col h-full">
      {/* Brand + collapse toggle */}
      <div
        className={`border-b border-[var(--border-subtle)] flex shrink-0 ${
          collapsed ? 'flex-col items-center gap-1.5 py-2.5' : 'h-14 px-3 items-center justify-between'
        }`}
      >
        <Link
          to="/"
          onClick={onNavigate}
          aria-label="Verzol Studio"
          className="flex items-center gap-2.5 font-extrabold text-base text-[var(--text-primary)] vk-heading min-w-0"
        >
          <img
            src={`${import.meta.env.BASE_URL}verzol/avatars/Verzol-avatar-cam-chuot.png`}
            alt=""
            className="w-9 h-9 rounded-xl border-2 border-[#0b2240] object-cover shadow-xs shrink-0"
          />
          {!collapsed && <span className="truncate">Verzol Studio</span>}
        </Link>

        {onToggleCollapsed && (
          <Tooltip label={collapsed ? 'Mở rộng (Ctrl B)' : 'Thu gọn (Ctrl B)'} side="right">
            <button
              type="button"
              onClick={onToggleCollapsed}
              aria-label={collapsed ? 'Mở rộng thanh bên' : 'Thu gọn thanh bên'}
              aria-expanded={!collapsed}
              className="w-8 h-8 grid place-items-center rounded-lg text-[var(--text-muted)] hover:bg-[var(--bg-subtle)] hover:text-[var(--text-primary)] cursor-pointer"
            >
              {collapsed ? <ChevronsRight className="w-4.5 h-4.5" /> : <ChevronsLeft className="w-4.5 h-4.5" />}
            </button>
          </Tooltip>
        )}
        {onClose && (
          <button
            type="button"
            onClick={onClose}
            aria-label="Đóng menu"
            className="p-1.5 text-[var(--text-muted)] hover:text-[var(--text-primary)] cursor-pointer"
          >
            <X className="w-5 h-5" />
          </button>
        )}
      </div>

      {/* Streak & bones (expanded only; collapsed shows it at the bottom) */}
      {!collapsed && (
        <div className="px-3 pt-3 pb-1">
          <div className="px-3 py-2 rounded-xl bg-[var(--vk-ice-soft)] border-2 border-[#cde3fa] dark:border-blue-900/70 flex items-center justify-between text-[13px] font-extrabold vk-heading">
            <span className="inline-flex items-center gap-1.5 text-[#b83b24] dark:text-[#ffb2a0]">
              <VerzolFlameIcon className="w-4.5 h-4.5" />
              <span>{progress.streakDays} ngày</span>
            </span>
            <span className="inline-flex items-center gap-1.5 text-[#1e4db7] dark:text-blue-300">
              <VerzolBoneIcon className="w-4.5 h-4.5" />
              <span>{progress.bones} Xương</span>
            </span>
          </div>
        </div>
      )}

      {/* Search */}
      <div className="px-3 py-2">
        <Tooltip label="Tìm kiếm (Ctrl K)" enabled={collapsed}>
          <button
            type="button"
            aria-label="Tìm kiếm"
            onClick={() => {
              onNavigate?.()
              setSearchOpen(true)
            }}
            className={`${ROW} w-full border-2 border-[var(--border-subtle)] bg-[var(--bg-subtle)] hover:border-[var(--vk-cobalt)] text-sm font-medium text-[var(--text-muted)]`}
          >
            <span className="w-9 h-9 grid place-items-center shrink-0">
              <VerzolSearchIcon className="w-4.5 h-4.5" />
            </span>
            {label('Tìm kiếm...')}
            {!collapsed && (
              <kbd className="ml-auto mr-2 px-1.5 py-0.5 text-[11px] rounded-md bg-[var(--bg-surface)] border border-[var(--border-subtle)] font-mono">
                Ctrl K
              </kbd>
            )}
          </button>
        </Tooltip>
      </div>

      {/* Main navigation */}
      <nav aria-label="Điều hướng chính" className="flex-1 overflow-y-auto overflow-x-hidden px-3 py-1 space-y-1">
        {navItems.map((item) => {
          const Icon = item.icon
          return (
            <Tooltip key={item.to} label={item.label} enabled={collapsed}>
              <Link
                to={item.to}
                onClick={onNavigate}
                aria-label={collapsed ? item.label : undefined}
                aria-current={isActive(item.to, item.end) ? 'page' : undefined}
                className={`${ROW} text-[14.5px] ${isActive(item.to, item.end) ? ROW_ACTIVE : `font-semibold ${ROW_IDLE}`}`}
              >
                <span className={`${ICON_BOX} relative`}>
                  <Icon className="w-5.5 h-5.5" />
                  {collapsed && item.badge !== undefined && item.badge > 0 && (
                    <span className="absolute top-1.5 right-1.5 w-2 h-2 rounded-full bg-[var(--vk-peach)] ring-2 ring-[var(--bg-surface)]" />
                  )}
                </span>
                {label(item.label)}
                {!collapsed && item.badge !== undefined && (
                  <span className="ml-auto mr-2 px-2 py-0.5 rounded-full text-xs font-bold bg-[var(--bg-subtle)] text-[var(--text-muted)]">
                    {item.badge}
                  </span>
                )}
              </Link>
            </Tooltip>
          )
        })}

        <div className="my-2 mx-1 h-px bg-[var(--border-subtle)]" />

        {/* Domains */}
        {collapsed ? (
          <Menu>
            <Tooltip label="Chuyên ngành">
              <MenuTrigger asChild>
                <button type="button" aria-label="Chuyên ngành" className={`${ROW} w-10 ${ROW_IDLE}`}>
                  <span className={ICON_BOX}>
                    <DomainDotsIcon />
                  </span>
                </button>
              </MenuTrigger>
            </Tooltip>
            <MenuContent side="right" align="start">
              <MenuLabel>Chuyên ngành</MenuLabel>
              {domains.map((d) => (
                <MenuItem
                  key={d.id}
                  onSelect={() => go(`/section/knowledge?domain=${d.id}`)}
                  icon={<span className="w-2.5 h-2.5 rounded-full" style={{ backgroundColor: d.color }} />}
                  trailing={domainCounts[d.id] || 0}
                >
                  {d.label}
                </MenuItem>
              ))}
            </MenuContent>
          </Menu>
        ) : (
          <div>
            <div className="pt-1 pb-1 px-3 text-[11px] font-extrabold uppercase tracking-wider text-[var(--text-muted)]">
              Chuyên ngành
            </div>
            {domains.map((d) => (
              <Link
                key={d.id}
                to={`/section/knowledge?domain=${d.id}`}
                onClick={onNavigate}
                className="flex items-center gap-2.5 px-3 py-1.5 rounded-xl text-[13.5px] font-medium text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)] hover:text-[var(--text-primary)] transition-colors"
              >
                <span className="w-2.5 h-2.5 rounded-full shrink-0" style={{ backgroundColor: d.color }} />
                <span className="truncate">{d.label}</span>
                <span className="ml-auto text-xs font-bold tabular-nums text-[var(--text-muted)]">
                  {domainCounts[d.id] || 0}
                </span>
              </Link>
            ))}
          </div>
        )}

        {/* Bookmarks */}
        {bookmarkedNotes.length > 0 &&
          (collapsed ? (
            <Menu>
              <Tooltip label="Đã ghim">
                <MenuTrigger asChild>
                  <button type="button" aria-label="Đã ghim" className={`${ROW} w-10 ${ROW_IDLE}`}>
                    <span className={ICON_BOX}>
                      <VerzolBookmarkIcon active className="w-5 h-5" />
                    </span>
                  </button>
                </MenuTrigger>
              </Tooltip>
              <MenuContent side="right" align="start" className="max-w-[320px]">
                <MenuLabel>Đã ghim</MenuLabel>
                {bookmarkedNotes.map((bn) => (
                  <MenuItem key={bn.path} onSelect={() => go(bn.routePath)}>
                    <span className="block truncate">{bn.title}</span>
                  </MenuItem>
                ))}
              </MenuContent>
            </Menu>
          ) : (
            <div>
              <div className="pt-3 pb-1 px-3 text-[11px] font-extrabold uppercase tracking-wider text-[var(--text-muted)] flex items-center gap-1.5">
                <VerzolBookmarkIcon active className="w-4 h-4" /> Đã ghim
              </div>
              {bookmarkedNotes.map((bn) => (
                <Link
                  key={bn.path}
                  to={bn.routePath}
                  onClick={onNavigate}
                  className="block px-3 py-1.5 rounded-xl text-[13.5px] font-medium text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)] truncate"
                >
                  {bn.title}
                </Link>
              ))}
            </div>
          ))}
      </nav>

      {/* Bottom controls */}
      <div
        className={`border-t border-[var(--border-subtle)] p-3 flex gap-1.5 ${
          collapsed ? 'flex-col items-center' : 'items-center justify-between'
        }`}
      >
        {collapsed && (
          <Tooltip label={`${progress.streakDays} ngày liên tiếp · ${progress.bones} Xương`}>
            <div
              tabIndex={0}
              aria-label={`Chuỗi ${progress.streakDays} ngày, ${progress.bones} Xương`}
              className="w-10 py-1 rounded-xl flex flex-col items-center text-[11px] font-extrabold text-[#b83b24] dark:text-[#ffb2a0]"
            >
              <VerzolFlameIcon className="w-5 h-5" />
              <span>{progress.streakDays}</span>
            </div>
          </Tooltip>
        )}

        <Tooltip label="Sao lưu tiến độ" enabled={collapsed}>
          <button
            type="button"
            onClick={onOpenBackup}
            aria-label="Sao lưu tiến độ"
            className={`${collapsed ? 'w-10 h-10 grid place-items-center' : 'px-3 py-1.5 flex items-center gap-2'} rounded-xl text-sm font-semibold text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)] cursor-pointer`}
          >
            <VerzolBackupIcon className="w-5 h-5" />
            {!collapsed && <span>Sao lưu</span>}
          </button>
        </Tooltip>

        <Tooltip label={theme === 'dark' ? 'Giao diện sáng' : 'Giao diện tối'} side={collapsed ? 'right' : 'top'}>
          <button
            type="button"
            onClick={toggleTheme}
            aria-label="Đổi giao diện Sáng / Tối"
            className="w-9 h-9 grid place-items-center rounded-xl border-2 border-[var(--border-subtle)] text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)] cursor-pointer"
          >
            {theme === 'dark' ? <VerzolSunIcon className="w-5 h-5" /> : <VerzolMoonIcon className="w-5 h-5" />}
          </button>
        </Tooltip>
      </div>
    </div>
  )
}
