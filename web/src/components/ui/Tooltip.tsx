import * as RTooltip from '@radix-ui/react-tooltip'
import React from 'react'

export const TooltipProvider = ({ children }: { children: React.ReactNode }) => (
  <RTooltip.Provider delayDuration={300} skipDelayDuration={150}>
    {children}
  </RTooltip.Provider>
)

interface TooltipProps {
  label: React.ReactNode
  children: React.ReactElement
  side?: 'top' | 'right' | 'bottom' | 'left'
  /** When false the tooltip is not rendered (e.g. the label is already visible). */
  enabled?: boolean
}

export function Tooltip({ label, children, side = 'right', enabled = true }: TooltipProps) {
  if (!enabled) return children
  return (
    <RTooltip.Root>
      <RTooltip.Trigger asChild>{children}</RTooltip.Trigger>
      <RTooltip.Portal>
        <RTooltip.Content
          side={side}
          sideOffset={10}
          className="vk-tooltip z-[110] px-2.5 py-1.5 rounded-lg text-xs font-bold bg-[#0b2240] text-white dark:bg-slate-100 dark:text-slate-900 shadow-lg select-none"
        >
          {label}
        </RTooltip.Content>
      </RTooltip.Portal>
    </RTooltip.Root>
  )
}
