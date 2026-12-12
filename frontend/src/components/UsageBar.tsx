import { cn } from '@/lib/cn'

const number = new Intl.NumberFormat('pt-BR', { maximumFractionDigits: 1 })

/** "X de Y unidade", com a porcentagem e a barra; vermelha quando o limite acabou. */
export function UsageBar({ used, limit, unit }: { used: number; limit: number; unit: string }) {
  const share = limit > 0 ? Math.floor((used * 100) / limit) : 0
  const full = share >= 100
  const label = `${number.format(used)} de ${number.format(limit)} ${unit}`
  return (
    <div className="space-y-1">
      <div className="flex items-baseline justify-between gap-2 text-sm tabular-nums">
        <span className="text-slate-700">{label}</span>
        <span className={full ? 'font-medium text-red-700' : 'text-slate-500'}>{share}%</span>
      </div>
      <div className="h-2 rounded-full bg-slate-100" role="progressbar" aria-valuemin={0} aria-valuemax={100}
        aria-valuenow={Math.min(share, 100)} aria-label={label}>
        <div className={cn('h-full rounded-full', full ? 'bg-red-500' : 'bg-brand-600')} style={{ width: `${Math.min(share, 100)}%` }} />
      </div>
    </div>
  )
}
