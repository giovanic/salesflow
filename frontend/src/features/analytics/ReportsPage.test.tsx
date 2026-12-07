import { screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { buildMe, mockFetch, renderWithApp } from '@/test/utils'
import type { AnalyticsSummary } from '@/lib/types'
import { ReportsPage } from './ReportsPage'

const summary: AnalyticsSummary = {
  period: { from: '2026-12-01', to: '2026-12-31' },
  totals: { activities: 40, calls: 22, meetings_booked: 9, meetings_held: 7, leads_converted: 2, meetings_received: 0, meetings_attended: 0 },
  funnel: [
    { stage: { id: 's1', name: 'Novo', kind: 'open', color: 'slate' }, count: 30, value: 1000 },
    { stage: { id: 's2', name: 'Qualificado', kind: 'open', color: 'violet' }, count: 12, value: 5000 },
  ],
  converted: 2, lost: 3, lost_reasons: [{ reason: 'Sem orçamento', count: 2 }],
  meetings: { scheduled: 4, held: 7, no_show: 2, canceled: 1, attendance_rate: 0.78 },
}

const query = '?from=2026-12-01&to=2026-12-31'
const responses = {
  [`GET /api/v1/analytics/summary${query}`]: { status: 200, body: { data: summary, meta: { ignored_filters: false } } },
  [`GET /api/v1/analytics/productivity${query}`]: { status: 200, body: { data: [], meta: { ignored_filters: false } } },
  'GET /api/v1/analytics/metrics': { status: 200, body: { data: [{ key: 'meetings_held', label: 'Reuniões realizadas' }] } },
  'GET /api/v1/teams': { status: 200, body: { data: [] } },
  'GET /api/v1/memberships?status=active&per_page=100': { status: 200, body: { data: [], meta: { pagination: { page: 1, per_page: 100, total: 0, total_pages: 1 } } } },
}

const renderReports = (permissions: string[]) =>
  renderWithApp([
    { path: '/relatorios', element: <ReportsPage /> },
    { path: '/reunioes', element: <p>Lista de reuniões</p> },
    { path: '/leads', element: <p>Lista de leads</p> },
  ], { me: buildMe({}, permissions), path: '/relatorios' })

describe('ReportsPage', () => {
  beforeEach(() => {
    vi.useFakeTimers({ toFake: ['Date'] })
    vi.setSystemTime(new Date('2026-12-04T13:00:00Z'))
  })
  afterEach(() => {
    vi.useRealTimers()
    vi.unstubAllGlobals()
  })

  it('SDR não escolhe equipe nem pessoa', async () => {
    mockFetch(responses)
    renderReports(['analytics.read', 'meetings.read'])
    expect(await screen.findByText('Qualificado')).toBeInTheDocument()
    expect(screen.queryByLabelText('Equipe')).not.toBeInTheDocument()
    expect(screen.queryByLabelText('Pessoa')).not.toBeInTheDocument()
  })

  it('gestor filtra por equipe e pessoa', async () => {
    mockFetch(responses)
    renderReports(['analytics.read', 'analytics.read_team', 'meetings.read', 'leads.read_all'])
    expect(await screen.findByLabelText('Equipe')).toBeInTheDocument()
    expect(screen.getByLabelText('Pessoa')).toBeInTheDocument()
  })

  it('o total de realizadas leva à lista de reuniões do mesmo período', async () => {
    mockFetch(responses)
    const { router } = renderReports(['analytics.read', 'analytics.read_team', 'meetings.read', 'leads.read_all'])
    await userEvent.setup().click(await screen.findByRole('link', { name: /Realizadas/ }))

    expect(await screen.findByText('Lista de reuniões')).toBeInTheDocument()
    expect(router.state.location.pathname + router.state.location.search).toBe('/reunioes?status=held&from=2026-12-01&to=2026-12-31')
  })

  it('para quem vê só os próprios números, a etapa leva aos próprios leads', async () => {
    mockFetch(responses)
    renderReports(['analytics.read', 'leads.read', 'meetings.read'])
    expect(await screen.findByRole('link', { name: /Qualificado/ })).toHaveAttribute('href', '/leads?view=lista&pipeline_stage_id=s2&owner_id=me')
  })

  it('a etapa do funil leva à lista de leads da etapa', async () => {
    mockFetch(responses)
    renderReports(['analytics.read', 'analytics.read_team', 'meetings.read', 'leads.read_all'])
    expect(await screen.findByRole('link', { name: /Qualificado/ })).toHaveAttribute('href', '/leads?view=lista&pipeline_stage_id=s2')
  })
})
