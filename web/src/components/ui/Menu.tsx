import * as RMenu from '@radix-ui/react-dropdown-menu'
import React from 'react'

/**
 * Thin, themed wrappers around Radix DropdownMenu. Used for action menus,
 * the lesson picker and the sidebar flyouts.
 */
export const Menu = RMenu.Root
export const MenuTrigger = RMenu.Trigger

export function MenuContent({
  children,
  side = 'bottom',
  align = 'start',
  className = '',
  ...rest
}: RMenu.DropdownMenuContentProps) {
  return (
    <RMenu.Portal>
      <RMenu.Content
        side={side}
        align={align}
        sideOffset={8}
        collisionPadding={12}
        className={`vk-popover z-[100] min-w-[220px] max-h-[var(--radix-dropdown-menu-content-available-height)] overflow-y-auto p-1.5 ${className}`}
        {...rest}
      >
        {children}
      </RMenu.Content>
    </RMenu.Portal>
  )
}

export function MenuLabel({ children }: { children: React.ReactNode }) {
  return (
    <RMenu.Label className="px-2.5 pt-1.5 pb-1 text-[11px] font-extrabold uppercase tracking-wider text-[var(--text-muted)]">
      {children}
    </RMenu.Label>
  )
}

export function MenuSeparator() {
  return <RMenu.Separator className="my-1.5 h-px bg-[var(--border-subtle)]" />
}

interface MenuItemProps extends RMenu.DropdownMenuItemProps {
  icon?: React.ReactNode
  /** Right-aligned hint: a count, a shortcut or a status. */
  trailing?: React.ReactNode
  active?: boolean
}

export function MenuItem({ icon, trailing, active, children, className = '', ...rest }: MenuItemProps) {
  return (
    <RMenu.Item
      data-active={active ? '' : undefined}
      className={`vk-menu-item flex items-center gap-2.5 px-2.5 py-2 rounded-lg text-sm font-medium select-none outline-none cursor-pointer ${className}`}
      {...rest}
    >
      {icon && <span className="shrink-0 inline-flex">{icon}</span>}
      <span className="flex-1 min-w-0">{children}</span>
      {trailing !== undefined && <span className="ml-3 shrink-0 text-xs font-bold text-[var(--text-muted)]">{trailing}</span>}
    </RMenu.Item>
  )
}
