import { screen, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { buildMe, mockFetch, renderPage } from '@/test/utils'
import type { Membership, Team } from '@/lib/types'
import { TeamsPage } from './TeamsPage'

const member = (id: string, name: string): Membership => ({
  id: `m-${id}`, status: 'active', created_at: '2026-12-01T10:00:00Z', user: { id, name, email: `${id}@x.com` },
  role: { id: 'r', key: 'sdr', name: 'SDR / BDR' },
})

const teams: Team[] = [
  {
    id: 't1', name: 'SDR Sul', description: 'Região Sul', manager: { id: 'u9', name: 'Gustavo' }, auto_assign: true, default: true,
    members: [{ user_id: 'u1', name: 'Ana', receives_leads: true, status: 'active' }], created_at: '', updated_at: '',
  },
  {
    id: 't2', name: 'SDR Norte', description: null, manager: null, auto_assign: false, default: false,
    members: [{ user_id: 'u2', name: 'Bruno', receives_leads: false, status: 'active' }], created_at: '', updated_at: '',
  },
]

function setup(permissions: string[]) {
  mockFetch({
    'GET /api/v1/teams': { status: 200, body: { data: teams } },
    'GET /api/v1/memberships?status=active&per_page=100': {
      status: 200,
      body: { data: [member('u1', 'Ana'), member('u2', 'Bruno'), member('u3', 'Carla')], meta: { pagination: { page: 1, per_page: 100, total: 3, total_pages: 1 } } },
    },
    'GET /api/v1/analytics/metrics': { status: 200, body: { data: [] } },
  })
  return renderPage(<TeamsPage />, { me: buildMe({}, permissions), path: '/equipe' })
}

describe('TeamsPage', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('lista as equipes com a equipe padrão e quem recebe leads, sem ações para quem só lê', async () => {
    setup(['teams.read'])

    expect(await screen.findByText('SDR Sul')).toBeInTheDocument()
    expect(screen.getByText('SDR Norte')).toBeInTheDocument()
    expect(screen.getByText('Equipe padrão')).toBeInTheDocument()
    expect(screen.getByText('Distribuição automática')).toBeInTheDocument()
    expect(screen.getByText('não recebe leads')).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'Nova equipe' })).not.toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'Editar SDR Sul' })).not.toBeInTheDocument()
  })

  it('no diálogo, quem está em outra equipe aparece desabilitado com o nome dela', async () => {
    setup(['teams.read', 'teams.manage'])
    const user = userEvent.setup()

    await user.click(await screen.findByRole('button', { name: 'Editar SDR Sul' }))
    const dialog = await screen.findByRole('dialog')

    const bruno = await within(dialog).findByRole('checkbox', { name: /Bruno/ })
    expect(bruno).toBeDisabled()
    expect(within(dialog).getByText('em SDR Norte')).toBeInTheDocument()
    expect(within(dialog).getByRole('checkbox', { name: /Ana/ })).toBeChecked()
    expect(within(dialog).getByRole('checkbox', { name: /Carla/ })).not.toBeChecked()
  })
})
