import { screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { buildMe, mockFetch, renderPage } from '@/test/utils'
import type { Team } from '@/lib/types'
import { AssignLeadsDialog } from './AssignLeadsDialog'

const team = (id: string, name: string, eligible: number, others = 0): Team => ({
  id, name, description: null, manager: null, auto_assign: false, default: false, created_at: '', updated_at: '',
  members: [
    ...Array.from({ length: eligible }, (_, i) => ({ user_id: `${id}-u${i}`, name: `P${i}`, receives_leads: true, status: 'active' as const })),
    ...Array.from({ length: others }, (_, i) => ({ user_id: `${id}-x${i}`, name: `X${i}`, receives_leads: false, status: 'active' as const })),
  ],
})

function setup(leadIds: string[]) {
  const mocks = mockFetch({
    'GET /api/v1/teams': { status: 200, body: { data: [team('t1', 'SDR Sul', 4, 1), team('t2', 'Vazia', 0, 2)] } },
    'GET /api/v1/memberships?status=active&per_page=100': { status: 200, body: { data: [], meta: { pagination: { page: 1, per_page: 100, total: 0, total_pages: 1 } } } },
    'POST /api/v1/leads/assignments': { status: 200, body: { data: { assigned: leadIds.length, by_owner: [] } } },
  })
  const onDone = vi.fn()
  renderPage(<AssignLeadsDialog leadIds={leadIds} onClose={() => {}} onDone={onDone} />, {
    me: buildMe({}, ['leads.read_all', 'leads.assign', 'teams.read']),
  })
  return { ...mocks, onDone }
}

const ids = (count: number) => Array.from({ length: count }, (_, i) => `l${i}`)

describe('AssignLeadsDialog', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('mostra a prévia da repartição e envia a equipe', async () => {
    const { calls, onDone } = setup(ids(38))
    const user = userEvent.setup()

    await user.click(screen.getByLabelText('Repartir entre a equipe'))
    await user.selectOptions(await screen.findByLabelText('Equipe'), 't1')
    expect(screen.getByText('38 leads → 4 pessoas, 9 a 10 cada')).toBeInTheDocument()

    await user.click(screen.getByRole('button', { name: 'Distribuir' }))
    await waitFor(() => expect(onDone).toHaveBeenCalled())
    expect(calls.find((call) => call.method === 'POST')?.body).toEqual({ lead_ids: ids(38), team_id: 't1' })
  })

  it('não deixa distribuir para equipe sem ninguém recebendo leads', async () => {
    setup(ids(5))
    const user = userEvent.setup()

    await user.click(screen.getByLabelText('Repartir entre a equipe'))
    await user.selectOptions(await screen.findByLabelText('Equipe'), 't2')
    expect(screen.getByText('Ninguém desta equipe está recebendo leads.')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Distribuir' })).toBeDisabled()
  })
})
