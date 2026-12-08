import { screen } from '@testing-library/react'
import { buildMe, mockFetch, renderWithApp } from '@/test/utils'
import { CopilotPage } from './CopilotPage'
import type { AiUsage } from './types'

const me = (permissions: string[], aiEnabled = true) => {
  const base = buildMe({}, permissions)
  return { ...base, current_organization: { ...base.current_organization!, ai_enabled: aiEnabled } }
}

const usage: AiUsage = {
  month: '2026-12', credits_used: 1250, credits_reserved: 12, credit_limit: 3000,
  by_feature: [{ feature: 'lead_summary', requests: 40, credits: 900, rated: 10, useful_rate: 0.8, applied_rate: 0.5 }],
  by_user: [{ user: { id: 'u2', name: 'Bruna Lima' }, requests: 40, credits: 900 }],
  me: { requests_today: 3, daily_limit: 100 },
}

const renderCopilot = (permissions: string[], aiEnabled = true) =>
  renderWithApp([{ path: '/copilot', element: <CopilotPage /> }], { me: me(permissions, aiEnabled), path: '/copilot' })

describe('CopilotPage', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('sem ai.insights não há aba de insights; o consumo mostra os créditos do mês', async () => {
    mockFetch({ 'GET /api/v1/ai_usage': { status: 200, body: { data: usage } } })
    renderCopilot(['ai.use'])

    expect(await screen.findByText('1.250 de 3.000 créditos')).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'Insights' })).not.toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Consumo', pressed: true })).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Histórico' })).toBeInTheDocument()
    expect(screen.getByText('Bruna Lima')).toBeInTheDocument()
  })

  it('com ai.insights e analytics.read_team, abre em Insights', async () => {
    mockFetch({
      'GET /api/v1/ai_requests?feature=team_insights&latest=1': { status: 200, body: { data: [] } },
      'GET /api/v1/teams': { status: 200, body: { data: [] } },
      'GET /api/v1/memberships?status=active&per_page=100': { status: 200, body: { data: [], meta: { pagination: { page: 1, per_page: 100, total: 0, total_pages: 1 } } } },
    })
    renderCopilot(['ai.use', 'ai.insights', 'analytics.read_team'])

    expect(await screen.findByRole('button', { name: 'Gerar insights' })).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Insights', pressed: true })).toBeInTheDocument()
  })

  it('com a IA desligada mostra o aviso e, para quem configura, o link para ligar', async () => {
    mockFetch({})
    const { unmount } = renderCopilot(['ai.use', 'organization.manage'], false)

    expect(await screen.findByText(/A IA está desligada nesta organização/)).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Ligar a IA' })).toHaveAttribute('href', '/configuracoes/ia')
    unmount()

    renderCopilot(['ai.use'], false)
    expect(await screen.findByText(/A IA está desligada nesta organização/)).toBeInTheDocument()
    expect(screen.queryByRole('link', { name: 'Ligar a IA' })).not.toBeInTheDocument()
  })
})
