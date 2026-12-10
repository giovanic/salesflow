import { Badge } from '@/components/ui'
import type { LeadSummary } from '../types'

const temperatures = { quente: { label: 'Quente', tone: 'danger' }, morno: { label: 'Morno', tone: 'warning' }, frio: { label: 'Frio', tone: 'neutral' } } as const

export function LeadSummaryResult({ result }: { result: LeadSummary }) {
  const temperature = temperatures[result.temperatura]
  return (
    <div className="space-y-3 text-sm">
      <div className="flex items-start justify-between gap-3">
        <p className="text-slate-700">{result.resumo}</p>
        {temperature && <Badge tone={temperature.tone}>{temperature.label}</Badge>}
      </div>
      <List title="Pontos para a conversa" items={result.pontos} />
      <List title="O que ainda falta saber" items={result.lacunas} />
    </div>
  )
}

export function List({ title, items }: { title: string; items: string[] }) {
  if (items.length === 0) return null
  return (
    <div>
      <p className="text-xs font-medium text-slate-500">{title}</p>
      <ul className="mt-1 list-disc space-y-0.5 pl-5 text-slate-700">
        {items.map((item) => <li key={item}>{item}</li>)}
      </ul>
    </div>
  )
}
