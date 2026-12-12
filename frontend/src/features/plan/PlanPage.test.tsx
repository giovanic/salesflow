import { screen } from '@testing-library/react'
import { buildMe, mockFetch, renderPage } from '@/test/utils'
import { PlanPage } from './PlanPage'

const starter = { key: 'starter', label: 'Starter', price: 197, members: 3, leads: 2000, campaigns: 3, messages: 2000, integrations: 2, ai_credits: 500 }
const enterprise = { key: 'enterprise', label: 'Enterprise', price: null, members: null, leads: null, campaigns: null, messages: null, integrations: null, ai_credits: null }
const usage = { members: 3, leads: 1250, campaigns: 1, messages: 80, integrations: 1, ai_credits: 12.5 }
const options = { me: buildMe({}, ['billing.manage']), path: '/configuracoes/plano' }
const respond = (current: typeof starter | typeof enterprise) =>
  mockFetch({ 'GET /api/v1/plan': { status: 200, body: { data: { current, usage, plans: [starter, enterprise] } } } })

describe('PlanPage', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('mostra o uso de cada limite, os preços e o plano atual', async () => {
    respond(starter)
    renderPage(<PlanPage />, options)
    expect(await screen.findByRole('progressbar', { name: '3 de 3 pessoas' })).toHaveAttribute('aria-valuenow', '100')
    expect(screen.getByRole('progressbar', { name: '1.250 de 2.000 leads' })).toHaveAttribute('aria-valuenow', '62')
    expect(screen.getAllByRole('progressbar')).toHaveLength(6)
    expect(screen.getByRole('columnheader', { name: 'Starter Seu plano' })).toBeInTheDocument()
    expect(screen.getByRole('row', { name: 'Preço R$ 197/mês Sob consulta' })).toBeInTheDocument()
    expect(screen.getByRole('row', { name: 'Leads 2.000 Sem limite' })).toBeInTheDocument()
  })

  it('plano sem limite não mostra barra', async () => {
    respond(enterprise)
    renderPage(<PlanPage />, options)
    expect(await screen.findByText('1.250 leads, sem limite no plano')).toBeInTheDocument()
    expect(screen.queryByRole('progressbar')).not.toBeInTheDocument()
  })
})
