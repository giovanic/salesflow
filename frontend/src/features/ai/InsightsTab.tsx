import { useState } from 'react'
import { Link } from 'react-router'
import { Card } from '@/components/ui'
import { ReportFilters, type ReportFilterValues } from '@/features/analytics/ReportFilters'
import { presetRange, type PeriodPreset } from '@/features/teams/periods'
import { toQuery } from '@/lib/api'
import { AiPanel } from './AiPanel'
import type { AiRequest, TeamInsightItem, TeamInsights } from './types'

const SECTIONS: Array<{ key: keyof TeamInsights; title: string }> = [
  { key: 'destaques', title: 'Destaques' },
  { key: 'atencao', title: 'Pontos de atenção' },
  { key: 'recomendacoes', title: 'Recomendações' },
]

/** Insights sobre os números da equipe no período; cada item leva ao relatório do período que gerou. */
export function InsightsTab() {
  const [filters, setFilters] = useState<ReportFilterValues>({ preset: '', from: '', to: '', team_id: '', user_id: '' })
  const preset = (filters.preset || 'month') as PeriodPreset
  const range = preset === 'custom' && filters.from && filters.to ? { from: filters.from, to: filters.to } : presetRange(preset === 'custom' ? 'month' : preset)
  const params = { ...range, ...(filters.team_id ? { team_id: filters.team_id } : {}) }

  return (
    <div>
      <ReportFilters filters={filters} range={range} seesTeam showPerson={false}
        onChange={(values) => setFilters((current) => ({ ...current, ...values }))} />
      <Card className="p-5">
        <AiPanel<TeamInsights> feature="team_insights" subject={{}} params={params} generateLabel="Gerar insights">
          {(result, request) => <InsightsResult result={result} request={request} />}
        </AiPanel>
      </Card>
    </div>
  )
}

function InsightsResult({ result, request }: { result: TeamInsights; request: AiRequest<TeamInsights> }) {
  // O link usa o período e a equipe do pedido mostrado, não os filtros atuais da tela.
  const report = `/relatorios${toQuery({ preset: 'custom', from: request.params.from as string, to: request.params.to as string, team_id: request.params.team_id as string | undefined })}`
  return (
    <div className="space-y-4">
      {SECTIONS.map(({ key, title }) => (
        <section key={key}>
          <h3 className="text-sm font-semibold text-slate-900">{title}</h3>
          {result[key].length === 0 ? (
            <p className="mt-1 text-sm text-slate-500">Nada a apontar.</p>
          ) : (
            <ul className="mt-1 space-y-1.5 text-sm text-slate-700">
              {result[key].map((item: TeamInsightItem, index) => (
                <li key={index}>
                  {item.texto} <Link to={report} className="text-xs font-medium text-brand-700 hover:underline">Ver no relatório</Link>
                </li>
              ))}
            </ul>
          )}
        </section>
      ))}
    </div>
  )
}
