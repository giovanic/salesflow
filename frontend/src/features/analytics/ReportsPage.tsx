import { Link } from 'react-router'
import { Alert, Card, CardHeader, PageHeader, PageLoader } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { useUrlFilters } from '@/features/crm/useUrlFilters'
import { meetingStatusLabels } from '@/features/meetings/labels'
import { useMetrics } from '@/features/teams/api'
import { presetRange, type PeriodPreset } from '@/features/teams/periods'
import { toQuery } from '@/lib/api'
import type { MeetingStatus } from '@/lib/types'
import { useAnalyticsSummary, useProductivity, type ReportQuery } from './api'
import { FunnelChart } from './FunnelChart'
import { ProductivityTable } from './ProductivityTable'
import { ReportFilters, type ReportFilterKey } from './ReportFilters'

const FILTER_KEYS: readonly ReportFilterKey[] = ['preset', 'from', 'to', 'team_id', 'user_id']
const MEETING_STATUSES: MeetingStatus[] = ['scheduled', 'held', 'no_show', 'canceled']

export function ReportsPage() {
  const { can, canAny, user } = useSession()
  const seesTeam = can('analytics.read_team')
  const [filters, , update] = useUrlFilters(FILTER_KEYS)
  const preset = (filters.preset || 'month') as PeriodPreset
  const range = preset === 'custom' && filters.from && filters.to ? { from: filters.from, to: filters.to } : presetRange(preset === 'custom' ? 'month' : preset)
  const query: ReportQuery = {
    ...range,
    team_id: seesTeam ? filters.team_id || undefined : undefined,
    user_id: seesTeam ? filters.user_id || undefined : undefined,
  }
  const summary = useAnalyticsSummary(query)
  const productivity = useProductivity(query)
  const metrics = useMetrics()

  // Só vira link o número que uma lista existente reproduz: /leads e /reunioes não filtram por equipe.
  const linkable = !query.team_id || Boolean(query.user_id)
  const person = seesTeam ? query.user_id : user?.id
  const stageLink = (stageId: string) =>
    linkable && canAny(['leads.read', 'leads.read_all'])
      // O funil de quem não vê a equipe conta só os leads de que é dono; /leads também traz os leads
      // vistos pela reunião, então o link fixa o responsável.
      ? `/leads${toQuery({ view: 'lista', pipeline_stage_id: stageId, owner_id: seesTeam ? query.user_id : 'me' })}`
      : null
  const meetingLink = (status: MeetingStatus) =>
    linkable && can('meetings.read') ? `/reunioes${toQuery({ status, from: range.from, to: range.to, booked_by_id: person })}` : null

  return (
    <div>
      <PageHeader title="Relatórios"
        description={seesTeam ? 'Funil, reuniões e produtividade da equipe.' : 'Seus números: funil, reuniões e atividades.'} />
      <ReportFilters filters={filters} range={range} seesTeam={seesTeam} onChange={update} />

      {summary.isPending ? (
        <PageLoader />
      ) : summary.isError ? (
        <Alert tone="error">{summary.error.message}</Alert>
      ) : (
        <div className="space-y-6">
          <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
            {(metrics.data ?? []).map((metric) => (
              <div key={metric.key} className="rounded-xl bg-white p-4 shadow-sm ring-1 ring-slate-200">
                <p className="text-sm text-slate-500">{metric.label}</p>
                <p className="mt-1 text-2xl font-semibold text-slate-900 tabular-nums">{summary.data.totals[metric.key]}</p>
              </div>
            ))}
          </div>

          <div className="grid gap-6 lg:grid-cols-[3fr_2fr]">
            <Card>
              <CardHeader title="Funil" description="Leads em cada etapa agora." />
              <FunnelChart funnel={summary.data.funnel} linkFor={stageLink} />
            </Card>
            <div className="space-y-6">
              <Card>
                <CardHeader title="Reuniões no período"
                  description={summary.data.meetings.attendance_rate === null
                    ? 'Sem reuniões concluídas no período.'
                    : `Comparecimento: ${Math.round(summary.data.meetings.attendance_rate * 100)}% das reuniões concluídas.`} />
                <dl className="grid grid-cols-2 gap-px bg-slate-100">
                  {MEETING_STATUSES.map((status) => {
                    const href = meetingLink(status)
                    const body = (
                      <>
                        <dt className="text-sm text-slate-500">{meetingStatusPlural[status]}</dt>
                        <dd className="text-2xl font-semibold text-slate-900 tabular-nums">{summary.data.meetings[status]}</dd>
                      </>
                    )
                    return href ? (
                      <Link key={status} to={href} className="block bg-white px-5 py-3 hover:bg-slate-50">{body}</Link>
                    ) : (
                      <div key={status} className="bg-white px-5 py-3">{body}</div>
                    )
                  })}
                </dl>
              </Card>
              <Card>
                <CardHeader title="Resultado no período"
                  description={`${summary.data.converted} ${summary.data.converted === 1 ? 'lead convertido' : 'leads convertidos'} · ${summary.data.lost} ${summary.data.lost === 1 ? 'descartado' : 'descartados'}`} />
                {summary.data.lost_reasons.length === 0 ? (
                  <p className="px-5 py-4 text-sm text-slate-500">Nenhum lead descartado no período.</p>
                ) : (
                  <ul className="divide-y divide-slate-100 text-sm">
                    {summary.data.lost_reasons.map((item) => (
                      <li key={item.reason} className="flex justify-between gap-3 px-5 py-2.5">
                        <span className="text-slate-700">{item.reason}</span>
                        <span className="font-medium text-slate-900 tabular-nums">{item.count}</span>
                      </li>
                    ))}
                  </ul>
                )}
              </Card>
            </div>
          </div>

          <Card>
            <CardHeader title="Produtividade por pessoa"
              description="Indicadores no período e carteira de hoje. Com o período de uma semana ou um mês exatos, as metas aparecem nas colunas." />
            {productivity.isPending ? (
              <PageLoader />
            ) : productivity.isError ? (
              <div className="p-5"><Alert tone="error">{productivity.error.message}</Alert></div>
            ) : productivity.data.length === 0 ? (
              <p className="px-5 py-4 text-sm text-slate-500">Ninguém com números neste período.</p>
            ) : (
              <ProductivityTable rows={productivity.data} metrics={metrics.data ?? []} />
            )}
          </Card>
        </div>
      )}
    </div>
  )
}

const meetingStatusPlural: Record<MeetingStatus, string> = {
  scheduled: 'Agendadas',
  held: 'Realizadas',
  no_show: meetingStatusLabels.no_show,
  canceled: 'Canceladas',
}
