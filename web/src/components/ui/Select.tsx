import * as RSelect from '@radix-ui/react-select'
import { Check, ChevronDown } from 'lucide-react'

export interface SelectOption<V extends string> {
  value: V
  label: string
  /** Colour dot shown before the label. */
  dot?: string
  /** Number shown on the right, e.g. how many notes match. */
  count?: number
  disabled?: boolean
}

interface SelectProps<V extends string> {
  value: V
  onChange: (value: V) => void
  options: SelectOption<V>[]
  ariaLabel: string
  size?: 'sm' | 'md'
  className?: string
}

/**
 * Themed replacement for native <select>: keyboard (arrows, Enter, Esc, type-ahead),
 * dark mode, colour dots, counts and a check on the selected option.
 */
export function Select<V extends string>({
  value,
  onChange,
  options,
  ariaLabel,
  size = 'md',
  className = '',
}: SelectProps<V>) {
  const current = options.find((o) => o.value === value)
  const pad = size === 'sm' ? 'pl-3 pr-2 py-1.5' : 'pl-3.5 pr-2.5 py-2.5'

  return (
    <RSelect.Root value={value} onValueChange={(v) => onChange(v as V)}>
      <RSelect.Trigger
        aria-label={ariaLabel}
        className={`vk-select-trigger group inline-flex items-center justify-between gap-2 ${pad} rounded-xl border-2 border-[var(--border-subtle)] bg-[var(--bg-subtle)] text-sm font-semibold text-[var(--text-primary)] cursor-pointer hover:border-[var(--vk-cobalt)] focus:outline-none focus-visible:border-[var(--vk-cobalt)] data-[state=open]:border-[var(--vk-cobalt)] ${className}`}
      >
        <span className="flex items-center gap-2 min-w-0">
          {current?.dot && <span className="w-2.5 h-2.5 rounded-full shrink-0" style={{ backgroundColor: current.dot }} />}
          <RSelect.Value>
            <span className="truncate">{current?.label ?? ''}</span>
          </RSelect.Value>
        </span>
        <RSelect.Icon asChild>
          <ChevronDown className="w-4 h-4 shrink-0 text-[var(--text-muted)] transition-transform group-data-[state=open]:rotate-180" />
        </RSelect.Icon>
      </RSelect.Trigger>

      <RSelect.Portal>
        <RSelect.Content
          position="popper"
          sideOffset={6}
          collisionPadding={12}
          className="vk-popover z-[100] min-w-[var(--radix-select-trigger-width)] max-h-[var(--radix-select-content-available-height)] overflow-hidden"
        >
          <RSelect.Viewport className="p-1.5">
            {options.map((o) => (
              <RSelect.Item
                key={o.value}
                value={o.value}
                disabled={o.disabled}
                className="vk-menu-item relative flex items-center gap-2.5 pl-2.5 pr-8 py-2 rounded-lg text-sm font-medium select-none outline-none cursor-pointer"
              >
                {o.dot && <span className="w-2.5 h-2.5 rounded-full shrink-0" style={{ backgroundColor: o.dot }} />}
                <RSelect.ItemText>{o.label}</RSelect.ItemText>
                {o.count !== undefined && (
                  <span className="ml-auto pl-4 text-xs font-bold tabular-nums text-[var(--text-muted)]">{o.count}</span>
                )}
                <RSelect.ItemIndicator className="absolute right-2.5 inline-flex">
                  <Check className="w-4 h-4 text-[var(--vk-cobalt)]" />
                </RSelect.ItemIndicator>
              </RSelect.Item>
            ))}
          </RSelect.Viewport>
        </RSelect.Content>
      </RSelect.Portal>
    </RSelect.Root>
  )
}
