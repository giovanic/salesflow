import { cn } from '@/lib/cn'

/** Abas simples (botões com aria-pressed); o conteúdo é renderizado por quem usa. */
export function Tabs<T extends string>({ value, onChange, items, label }: {
  value: T
  onChange: (value: T) => void
  items: Array<{ value: T; label: string; count?: number }>
  label: string
}) {
  return (
    <div role="group" aria-label={label} className="flex gap-1 overflow-x-auto overflow-y-hidden border-b border-slate-200 px-3 whitespace-nowrap">
      {items.map((item) => (
        <button
          key={item.value}
          type="button"
          aria-pressed={value === item.value}
          onClick={() => onChange(item.value)}
          className={cn(
            '-mb-px border-b-2 px-3 py-2.5 text-sm font-medium',
            value === item.value ? 'border-brand-600 text-brand-700' : 'border-transparent text-slate-500 hover:text-slate-700',
          )}
        >
          {item.label}
          {item.count !== undefined && <span className="ml-1.5 text-xs text-slate-400">{item.count}</span>}
        </button>
      ))}
    </div>
  )
}
