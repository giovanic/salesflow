import { useState } from 'react'
import { ArrowDown, ArrowUp } from 'lucide-react'
import { Table, Td, Th } from '@/components/ui'
import type { Metric, MetricKey, PortfolioKey, ProductivityRow } from '@/lib/types'
import { GoalBar } from './GoalBar'

type SortKey = 'name' | 'team' | MetricKey | PortfolioKey
type Column = { key: MetricKey | PortfolioKey; label: string }

// Carteira de hoje (não depende do período).
const portfolio: Column[] = [
  { key: 'leads_received', label: 'Leads recebidos' },
  { key: 'open_leads', label: 'Leads em aberto' },
  { key: 'stale_leads', label: 'Leads parados' },
]

/**
 * Uma linha por pessoa, ordenável por qualquer coluna; cabeçalho fixo para listas longas (sem paginação).
 * Metas só chegam quando o período é exatamente uma semana ou um mês.
 */
export function ProductivityTable({ rows, metrics }: { rows: ProductivityRow[]; metrics: Metric[] }) {
  const [sort, setSort] = useState<{ key: SortKey; desc: boolean } | null>(null)
  const columns: Column[] = [...metrics, ...portfolio]

  const value = (row: ProductivityRow, key: SortKey) =>
    key === 'name' ? row.user.name : key === 'team' ? (row.team?.name ?? '') : row.metrics[key]
  const sorted = sort
    ? [...rows].sort((a, b) => {
        const x = value(a, sort.key)
        const y = value(b, sort.key)
        const order = typeof x === 'number' && typeof y === 'number' ? x - y : String(x).localeCompare(String(y), 'pt-BR')
        return sort.desc ? -order : order
      })
    : rows

  // Números começam do maior; textos, de A a Z. Clicar de novo inverte.
  const toggle = (key: SortKey) =>
    setSort((current) => (current?.key === key ? { key, desc: !current.desc } : { key, desc: key !== 'name' && key !== 'team' }))

  const header = (key: SortKey, label: string, numeric: boolean) => (
    <Th key={key} className={numeric ? 'text-right' : undefined}
      aria-sort={sort?.key === key ? (sort.desc ? 'descending' : 'ascending') : undefined}>
      <button type="button" onClick={() => toggle(key)} className="inline-flex items-center gap-1 text-left uppercase hover:text-slate-900">
        {label}
        {sort?.key === key && (sort.desc ? <ArrowDown className="size-3" aria-hidden="true" /> : <ArrowUp className="size-3" aria-hidden="true" />)}
      </button>
    </Th>
  )

  return (
    <div className="max-h-[36rem] overflow-auto">
      <Table>
        <thead className="sticky top-0 z-10 bg-slate-50">
          <tr>
            {header('name', 'Pessoa', false)}
            {header('team', 'Equipe', false)}
            {columns.map((column) => header(column.key, column.label, true))}
          </tr>
        </thead>
        <tbody className="divide-y divide-slate-100">
          {sorted.map((row) => (
            <tr key={row.user.id} className="hover:bg-slate-50">
              <Td className="font-medium whitespace-nowrap text-slate-900">{row.user.name}</Td>
              <Td className="whitespace-nowrap text-slate-600">{row.team?.name ?? '—'}</Td>
              {columns.map((column) => {
                // Com meta no período, a célula mostra o progresso contra a meta no lugar do número solto.
                const goal = row.goals.find((item) => item.metric === column.key)
                return (
                  <Td key={column.key} className="text-right tabular-nums">
                    {goal ? <GoalBar compact progress={goal.progress} target={goal.target} /> : row.metrics[column.key]}
                  </Td>
                )
              })}
            </tr>
          ))}
        </tbody>
      </Table>
    </div>
  )
}
