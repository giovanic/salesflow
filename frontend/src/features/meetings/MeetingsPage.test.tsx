import { screen, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { buildMeeting } from '@/test/meetings'
import { buildMe, mockFetch, renderWithApp } from '@/test/utils'
import { MeetingsPage } from './MeetingsPage'

const page = <T,>(data: T[]) => ({ data, meta: { pagination: { page: 1, per_page: 50, total: data.length, total_pages: 1 } } })
const emptyMembers = { status: 200, body: page([]) }

const renderMeetings = (path: string) =>
  renderWithApp([{ path: '/reunioes', element: <MeetingsPage /> }], {
    me: buildMe({}, ['meetings.read', 'meetings.manage', 'leads.read_all']), path,
  })

describe('MeetingsPage', () => {
  beforeEach(() => {
    vi.useFakeTimers({ toFake: ['Date'] })
    // 04/12/2026 10:00 em São Paulo.
    vi.setSystemTime(new Date('2026-12-04T13:00:00Z'))
  })
  afterEach(() => {
    vi.useRealTimers()
    vi.unstubAllGlobals()
  })

  it('agrupa as próximas reuniões por dia no fuso da organização', async () => {
    mockFetch({
      'GET /api/v1/meetings?upcoming=1&per_page=100': {
        status: 200,
        body: page([
          buildMeeting({ id: 'a', lead: { id: 'l1', name: 'Rita Alfa' }, scheduled_at: '2026-12-04T14:00:00Z' }),
          // 23:30 de hoje em São Paulo (já é dia 05 em UTC).
          buildMeeting({ id: 'b', lead: { id: 'l2', name: 'Caio Beta' }, scheduled_at: '2026-12-05T02:30:00Z' }),
          buildMeeting({ id: 'c', lead: { id: 'l3', name: 'Dora Gama' }, scheduled_at: '2026-12-05T15:00:00Z' }),
        ]),
      },
      'GET /api/v1/memberships?status=active&per_page=100': emptyMembers,
    })
    renderMeetings('/reunioes')

    const today = await screen.findByRole('region', { name: 'Hoje' })
    expect(within(today).getByText('Rita Alfa')).toBeInTheDocument()
    expect(within(today).getByText('Caio Beta')).toBeInTheDocument()
    expect(within(today).getByText('23:30')).toBeInTheDocument()
    const tomorrow = screen.getByRole('region', { name: 'Amanhã' })
    expect(within(tomorrow).getByText('Dora Gama')).toBeInTheDocument()
  })

  it('abre em Todas com o filtro de situação que veio na URL', async () => {
    const { calls } = mockFetch({
      'GET /api/v1/meetings?status=held&page=1&per_page=50': { status: 200, body: page([buildMeeting({ status: 'held' })]) },
      'GET /api/v1/memberships?status=active&per_page=100': emptyMembers,
    })
    renderMeetings('/reunioes?status=held')

    expect(await screen.findByText('Rita Alfa')).toBeInTheDocument()
    expect(screen.getByLabelText<HTMLSelectElement>('Situação').value).toBe('held')
    expect(screen.getByRole('button', { name: 'Todas', pressed: true })).toBeInTheDocument()
    expect(calls.some((call) => call.url === '/api/v1/meetings?status=held&page=1&per_page=50')).toBe(true)
  })

  it('continua em Todas ao limpar o último filtro', async () => {
    mockFetch({
      'GET /api/v1/meetings?status=held&page=1&per_page=50': { status: 200, body: page([buildMeeting({ status: 'held' })]) },
      'GET /api/v1/meetings?page=1&per_page=50': { status: 200, body: page([buildMeeting({ id: 'z', lead: { id: 'l9', name: 'Zeca Delta' } })]) },
      'GET /api/v1/memberships?status=active&per_page=100': emptyMembers,
    })
    const { router } = renderMeetings('/reunioes?status=held')
    const user = userEvent.setup()

    await user.selectOptions(await screen.findByLabelText('Situação'), '')
    expect(await screen.findByText('Zeca Delta')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Todas', pressed: true })).toBeInTheDocument()
    expect(router.state.location.search).toBe('?aba=todas')

    await user.click(screen.getByRole('button', { name: 'Próximas' }))
    expect(router.state.location.search).toBe('')
  })
})
