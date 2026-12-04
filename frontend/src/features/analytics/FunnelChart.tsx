import { Link } from 'react-router'
import { formatCurrency } from '@/lib/format'
import type { AnalyticsSummary } from '@/lib/types'

type Row = AnalyticsSummary['funnel'][number]

/**
 * Leads por etapa agora, na ordem do pipeline: barras horizontais de uma cor só (uma série), valor na ponta.
 * Cada etapa abre a lista de leads correspondente quando `linkFor` devolve um endereço.
 */
export function FunnelChart({ funnel, linkFor }: { funnel: Row[]; linkFor: (stageId: string) => string | null }) {
  const max = Math.max(1, ...funnel.map((row) => row.count))
  return (
    <ul className="space-y-1 px-3 py-3">
      {funnel.map((row) => {
        const width = (row.count / max) * 100
        const description = `${row.stage.name}: ${row.count} ${row.count === 1 ? 'lead' : 'leads'} · ${formatCurrency(row.value)}`
        const content = (
          <>
            <span className="w-36 shrink-0 truncate text-sm text-slate-700">{row.stage.name}</span>
            <span className="flex-1 pr-12">
              <span className="relative block h-5">
                <span className="block h-5 rounded-r bg-brand-500" style={{ width: `${width}%` }} />
                <span className="absolute top-0 text-sm leading-5 font-medium text-slate-900 tabular-nums" style={{ left: `calc(${width}% + 0.5rem)` }}>
                  {row.count}
                </span>
              </span>
            </span>
            <span className="w-24 shrink-0 text-right text-xs text-slate-500 tabular-nums">{formatCurrency(row.value)}</span>
          </>
        )
        const href = linkFor(row.stage.id)
        return (
          <li key={row.stage.id}>
            {href ? (
              <Link to={href} title={description} className="flex items-center gap-3 rounded-md px-2 py-1.5 hover:bg-slate-50">{content}</Link>
            ) : (
              <div title={description} className="flex items-center gap-3 px-2 py-1.5">{content}</div>
            )}
          </li>
        )
      })}
    </ul>
  )
}
