import { screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { buildMe, mockFetch, renderPage } from '@/test/utils'
import { buildMeeting } from '@/test/meetings'
import { MeetingActions, MeetingStatusDialog } from './MeetingStatusDialog'

const me = () => buildMe({}, ['meetings.read', 'meetings.manage'])

describe('MeetingStatusDialog', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('não cancela sem motivo', async () => {
    const { calls } = mockFetch({})
    renderPage(<MeetingStatusDialog meeting={buildMeeting()} status="canceled" onClose={() => {}} />, { me: me() })
    const user = userEvent.setup()

    await user.click(screen.getByRole('button', { name: 'Cancelar reunião' }))
    expect(screen.getByText('Informe o motivo do cancelamento.')).toBeInTheDocument()
    expect(calls.filter((call) => call.method === 'POST')).toHaveLength(0)
  })

  it('envia o resultado da reunião realizada', async () => {
    const { calls } = mockFetch({
      'POST /api/v1/meetings/m1/status': { status: 200, body: { data: buildMeeting({ status: 'held' }) } },
    })
    const onClose = vi.fn()
    renderPage(<MeetingStatusDialog meeting={buildMeeting()} status="held" onClose={onClose} />, { me: me() })
    const user = userEvent.setup()

    await user.type(screen.getByLabelText('Resultado'), 'Pediu proposta')
    await user.click(screen.getByRole('button', { name: 'Marcar como realizada' }))
    await vi.waitFor(() => expect(onClose).toHaveBeenCalled())
    expect(calls.find((call) => call.method === 'POST')?.body).toEqual({ status: 'held', outcome: 'Pediu proposta' })
  })
})

describe('MeetingActions', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('só deixa marcar realizada ou não compareceu depois do horário', () => {
    mockFetch({})
    const future = new Date(Date.now() + 3_600_000).toISOString()
    renderPage(<MeetingActions meeting={buildMeeting({ scheduled_at: future })} />, { me: me() })

    expect(screen.getByRole('button', { name: 'Realizada' })).toBeDisabled()
    expect(screen.getByRole('button', { name: 'Não compareceu' })).toBeDisabled()
    expect(screen.getByRole('button', { name: 'Cancelar' })).toBeEnabled()
    expect(screen.getByRole('button', { name: 'Reagendar' })).toBeEnabled()
  })

  it('não mostra ações para quem não pode alterar a reunião', () => {
    mockFetch({})
    renderPage(<MeetingActions meeting={buildMeeting({ can_edit: false })} />, { me: me() })
    expect(screen.queryByRole('button', { name: 'Realizada' })).not.toBeInTheDocument()
  })
})
