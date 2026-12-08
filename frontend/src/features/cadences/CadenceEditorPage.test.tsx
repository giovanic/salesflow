import { screen, waitFor, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { buildMe, mockFetch, renderWithApp } from '@/test/utils'
import type { Cadence } from '@/lib/types'
import { CadenceEditorPage } from './CadenceEditorPage'

const step = (id: string, position: number, wait_minutes: number, subject: string) => ({
  id, position, kind: 'email' as const, wait_minutes, subject, body: 'Oi {{contato.primeiro_nome}}', template_name: null,
  template_language: null, template_params: [], reply_in_thread: false,
})

const cadence: Cadence = {
  id: 'cad1', name: 'Outbound', description: null, status: 'active', send_days: [1, 2, 3, 4, 5], send_start_minute: 540,
  send_end_minute: 1080, stop_on_meeting: true, locked: false, campaigns_count: 0,
  steps: [step('s1', 1, 0, 'Primeiro contato'), step('s2', 2, 2880, 'Retomando')],
  created_at: '2026-12-07T10:00:00Z', updated_at: '2026-12-07T10:00:00Z',
}

function setup(data: Cadence, extra: Record<string, { status: number; body?: unknown }> = {}) {
  const mock = mockFetch({
    'GET /api/v1/cadences/cad1': { status: 200, body: { data } },
    'GET /api/v1/whatsapp_templates': { status: 200, body: { data: [] } },
    ...extra,
  })
  renderWithApp([{ path: '/cadencias/:id', element: <CadenceEditorPage /> }],
    { me: buildMe({}, ['campaigns.read', 'campaigns.manage']), path: '/cadencias/cad1' })
  return mock
}

describe('CadenceEditorPage', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('mostra o dia de cada passo somando as esperas', async () => {
    setup(cadence)
    const steps = await screen.findAllByRole('listitem', { name: /Passo/ })
    expect(within(steps[0]).getByText('Dia 1')).toBeInTheDocument()
    expect(within(steps[1]).getByText('Dia 3')).toBeInTheDocument()
    expect(within(steps[1]).getByText('Retomando')).toBeInTheDocument()
  })

  it('mover para cima troca a ordem enviada ao salvar', async () => {
    const { calls } = setup(cadence, { 'PATCH /api/v1/cadences/cad1': { status: 200, body: { data: cadence } } })
    const user = userEvent.setup()

    await user.click(await screen.findByRole('button', { name: 'Mover o passo 2 para cima' }))
    await user.click(screen.getByRole('button', { name: 'Salvar' }))

    await waitFor(() => expect(calls.find((call) => call.method === 'PATCH')).toBeDefined())
    const body = calls.find((call) => call.method === 'PATCH')!.body as { steps: Array<{ id: string }> }
    expect(body.steps.map((item) => item.id)).toEqual(['s2', 's1'])
  })

  it('cadência em uso por campanha iniciada não muda os passos e oferece duplicar', async () => {
    setup({ ...cadence, locked: true, campaigns_count: 2 })

    expect(await screen.findByText(/em uso por campanha iniciada/)).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Duplicar' })).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'Mover o passo 2 para cima' })).not.toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'Editar o passo 1' })).not.toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'Adicionar passo' })).not.toBeInTheDocument()
  })

  it('variável desconhecida devolvida pela API aparece no passo', async () => {
    setup(cadence, {
      'PATCH /api/v1/cadences/cad1': {
        status: 422,
        body: { error: { code: 'validation_failed', message: 'Passo 2: variável desconhecida {{contato.apelido}}',
          details: { base: ['Passo 2: variável desconhecida {{contato.apelido}}'] } } },
      },
    })
    const user = userEvent.setup()

    await user.click(await screen.findByRole('button', { name: 'Salvar' }))

    const steps = await screen.findAllByRole('listitem', { name: /Passo/ })
    expect(await within(steps[1]).findByText('variável desconhecida {{contato.apelido}}')).toBeInTheDocument()
  })
})
