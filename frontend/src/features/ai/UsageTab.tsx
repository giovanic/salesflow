import { useState, type ReactNode } from 'react'
import { ArrowDown, ArrowUp } from 'lucide-react'
import { Alert, Card, CardHeader, InputField, PageLoader, Table, Td, Th } from '@/components/ui'
import { cn } from '@/lib/cn'
import { useAiUsage } from './api'
import { aiFeatureLabels, type AiUsage } from './types'

const number = new Intl.NumberFormat('pt-BR')
const percent = (rate: number | null) => (rate == null ? '—' : `${Math.round(rate * 100)}%`)

/** Consumo do mês: créditos da organização (ou só os seus), por recurso e por pessoa. */
export function UsageTab() {
  const [month, setMonth] = useState('')
  const usage = useAiUsage(month || undefined)

  return (
    <div className="space-y-6">
      <div className="max-w-48">
        <InputField label="Mês" type="month" value={month || usage.data?.month || ''} onChange={(event) => setMonth(event.target.value)} />
      </div>
      {usage.isPending ? (
        <PageLoader />
      ) : usage.isError ? (
        <Alert tone="error">{usage.error.message}</Alert>
      ) : (
        <UsageReport usage={usage.data} />
      )}
    </div>
  )
}

function CreditBar({ used, limit }: { used: number; limit: number }) {
  const share = limit > 0 ? Math.floor((used * 100) / limit) : 0
  const full = share >= 100
  const label = `${number.format(used)} de ${number.format(limit)} créditos`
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

export function UsageReport({ usage }: { usage: AiUsage }) {
  const organization = usage.credit_limit != null
  return (
    <>
      <Card className="space-y-3 p-5">
        {organization ? (
          <>
            <CreditBar used={usage.credits_used} limit={usage.credit_limit!} />
            {Boolean(usage.credits_reserved) && (
              <p className="text-xs text-slate-500">Mais {number.format(usage.credits_reserved!)} créditos reservados por pedidos em andamento.</p>
            )}
          </>
        ) : (
          <p className="text-sm text-slate-700">Você usou {number.format(usage.credits_used)} créditos neste mês.</p>
        )}
        {usage.me && (
          <p className="text-sm text-slate-500">Hoje: {usage.me.requests_today} de {usage.me.daily_limit} pedidos.</p>
        )}
      </Card>

      <Card>
        <CardHeader title="Por recurso" description="Útil: avaliações positivas entre as avaliadas. Usada: sugestões aproveitadas." />
        <SortableTable rows={usage.by_feature} empty="Nenhum pedido no mês." rowKey={(row) => row.feature} columns={[
          { key: 'feature', label: 'Recurso', value: (row) => aiFeatureLabels[row.feature] },
          { key: 'requests', label: 'Pedidos', numeric: true, value: (row) => row.requests },
          { key: 'credits', label: 'Créditos', numeric: true, value: (row) => row.credits, render: (row) => number.format(row.credits) },
          { key: 'useful', label: 'Útil', numeric: true, value: (row) => row.useful_rate ?? -1, render: (row) => percent(row.useful_rate) },
          { key: 'applied', label: 'Usada', numeric: true, value: (row) => row.applied_rate ?? -1, render: (row) => percent(row.applied_rate) },
        ]} />
      </Card>

      {organization && (
        <Card>
          <CardHeader title="Por pessoa" />
          <SortableTable rows={usage.by_user} empty="Nenhum pedido no mês." rowKey={(row) => row.user?.id ?? 'removido'} columns={[
            { key: 'user', label: 'Pessoa', value: (row) => row.user?.name ?? 'Pessoa removida' },
            { key: 'requests', label: 'Pedidos', numeric: true, value: (row) => row.requests },
            { key: 'credits', label: 'Créditos', numeric: true, value: (row) => row.credits, render: (row) => number.format(row.credits) },
          ]} />
        </Card>
      )}
    </>
  )
}

type Column<T> = { key: string; label: string; numeric?: boolean; value: (row: T) => string | number; render?: (row: T) => ReactNode }

/** Tabela ordenável pelo cabeçalho, com cabeçalho fixo (mesmo padrão da tabela de produtividade). */
function SortableTable<T>({ rows, columns, rowKey, empty }: { rows: T[]; columns: Column<T>[]; rowKey: (row: T) => string; empty: string }) {
  const [sort, setSort] = useState<{ key: string; desc: boolean } | null>(null)
  const column = columns.find((item) => item.key === sort?.key)
  const sorted = sort && column
    ? [...rows].sort((a, b) => {
        const x = column.value(a)
        const y = column.value(b)
        const order = typeof x === 'number' && typeof y === 'number' ? x - y : String(x).localeCompare(String(y), 'pt-BR')
        return sort.desc ? -order : order
      })
    : rows
  // Números começam do maior; textos, de A a Z. Clicar de novo inverte.
  const toggle = (item: Column<T>) =>
    setSort((current) => (current?.key === item.key ? { key: item.key, desc: !current.desc } : { key: item.key, desc: Boolean(item.numeric) }))

  if (rows.length === 0) return <p className="px-5 py-4 text-sm text-slate-500">{empty}</p>
  return (
    <div className="max-h-[36rem] overflow-auto">
      <Table>
        <thead className="sticky top-0 z-10 bg-slate-50">
          <tr>
            {columns.map((item) => (
              <Th key={item.key} className={item.numeric ? 'text-right' : undefined}
                aria-sort={sort?.key === item.key ? (sort.desc ? 'descending' : 'ascending') : undefined}>
                <button type="button" onClick={() => toggle(item)} className="inline-flex items-center gap-1 text-left uppercase hover:text-slate-900">
                  {item.label}
                  {sort?.key === item.key && (sort.desc ? <ArrowDown className="size-3" aria-hidden="true" /> : <ArrowUp className="size-3" aria-hidden="true" />)}
                </button>
              </Th>
            ))}
          </tr>
        </thead>
        <tbody className="divide-y divide-slate-100">
          {sorted.map((row) => (
            <tr key={rowKey(row)}>
              {columns.map((item) => (
                <Td key={item.key} className={item.numeric ? 'text-right tabular-nums' : 'font-medium text-slate-900'}>
                  {item.render ? item.render(row) : item.value(row)}
                </Td>
              ))}
            </tr>
          ))}
        </tbody>
      </Table>
    </div>
  )
}
