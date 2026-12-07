import { cn } from '@/lib/cn'

/** Progresso de uma meta: número atingido, alvo e percentual (a barra para em 100%, o texto não). */
export function GoalBar({ progress, target, compact = false }: { progress: number; target: number; compact?: boolean }) {
  const percent = target > 0 ? Math.floor((progress * 100) / target) : 0
  const done = percent >= 100
  return (
    <div className={cn('min-w-24', compact ? 'space-y-0.5' : 'space-y-1')}>
      <div className="flex items-baseline justify-between gap-2 text-xs tabular-nums">
        <span className="text-slate-700">{progress} <span className="text-slate-400">de {target}</span></span>
        <span className={done ? 'font-medium text-emerald-700' : 'text-slate-500'}>{percent}%</span>
      </div>
      <div className="h-1.5 rounded-full bg-slate-100" role="progressbar" aria-valuemin={0} aria-valuemax={100}
        aria-valuenow={Math.min(percent, 100)} aria-label={`${progress} de ${target}`}>
        <div className={cn('h-full rounded-full', done ? 'bg-emerald-500' : 'bg-brand-600')} style={{ width: `${Math.min(percent, 100)}%` }} />
      </div>
    </div>
  )
}
