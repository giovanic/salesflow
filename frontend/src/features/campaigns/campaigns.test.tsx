import { screen, waitFor, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { buildMe, mockFetch, renderPage, renderWithApp } from '@/test/utils'
import type { Campaign, CadenceEnrollment, CampaignStats } from '@/lib/types'
import { AddToCampaignDialog } from './AddToCampaignDialog'
import { CampaignDetailPage } from './CampaignDetailPage'
import { LeadCadenceCard } from './LeadCadenceCard'
import { LogCallDialog } from './LogCallDialog'
import { DueTasksCard } from '@/features/dashboard/MyDayCards'
import { LeadDetailPage } from '@/features/crm/pages/LeadDetailPage'
import { LeadsPage } from '@/features/crm/pages/LeadsPage'

const campaign: Campaign = {
  id: 'c1', name: 'Evento de março', description: null, status: 'running',
  cadence: { id: 'cad1', name: 'Outbound', status: 'active', steps_count: 3 }, owner: { id: 'u1', name: 'Ana' },
  started_at: '2026-12-01T10:00:00Z', finished_at: null, created_at: '2026-12-01T10:00:00Z', updated_at: '2026-12-01T10:00:00Z',
  summary: { enrolled: 3, active: 1, contacted: 3, replied: 1, reply_rate: 33.3 },
}

const stats: CampaignStats = {
  enrolled: 3, by_status: { active: 1, stopped: 2 }, stop_reasons: { replied: 1, opted_out: 1 },
  messages: { email: { sent: 3, delivered: 2, failed: 0, bounced: 0 }, whatsapp: { sent: 0, delivered: 0, failed: 0, bounced: 0 } },
  contacted: 3, replied: 1, reply_rate: 33.3, meetings_booked: 1, converted: 0, opted_out: 1,
}

const enrollment = (overrides: Partial<CadenceEnrollment> = {}): CadenceEnrollment => ({
  id: 'e1', status: 'active', stop_reason: null, current_position: 1, next_run_at: '2026-12-10T12:00:00Z', stopped_at: null,
  completed_at: null, campaign: { id: 'c1', name: 'Evento de março', status: 'running' },
  cadence: { id: 'cad1', name: 'Outbound', steps_count: 3 }, lead: { id: 'l1', name: 'Ana Souza' },
  next_step: { position: 2, kind: 'email', subject: 'Retomando', wait_minutes: 2880 }, created_at: '2026-12-01T10:00:00Z',
  can_change: true, ...overrides,
})

const page = <T,>(data: T[]) => ({ status: 200, body: { data, meta: { pagination: { page: 1, per_page: 50, total: data.length, total_pages: 1 } } } })

describe('Campanhas', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('a prévia mostra quantos entram e agrupa os ignorados por motivo, recolhidos', async () => {
    const leads = Array.from({ length: 53 }, (_, index) => ({ id: `l${index}`, name: `Lead ${index}` }))
    mockFetch({
      'GET /api/v1/campaigns?per_page=100': page([campaign]),
      'POST /api/v1/campaigns/c1/preview_leads': {
        status: 200,
        body: { data: { added: 38, skipped: { already_enrolled: leads.slice(38, 50).map((lead) => lead.id), lead_closed: leads.slice(50).map((lead) => lead.id) } } },
      },
    })
    renderPage(<AddToCampaignDialog leads={leads} onClose={() => {}} />, { me: buildMe({}, ['campaigns.manage']) })
    const user = userEvent.setup()

    await screen.findByRole('option', { name: /Evento de março/ })
    await user.selectOptions(screen.getByLabelText('Campanha'), 'c1')

    expect(await screen.findByText('38 entram')).toBeInTheDocument()
    const busy = screen.getByText('12 já estão em outra cadência').closest('details')!
    expect(busy).not.toHaveAttribute('open')
    expect(within(busy).getByText('Lead 38')).not.toBeVisible()
    expect(screen.getByText('3 ganhos ou perdidos')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Adicionar 38 leads' })).toBeEnabled()
  })

  it('a página da campanha mostra a taxa de resposta e filtra as inscrições por situação', async () => {
    const { calls } = mockFetch({
      'GET /api/v1/campaigns/c1': { status: 200, body: { data: campaign } },
      'GET /api/v1/campaigns/c1/stats': { status: 200, body: { data: stats } },
      'GET /api/v1/cadence_enrollments?campaign_id=c1&page=1&per_page=50': page([enrollment()]),
      'GET /api/v1/cadence_enrollments?campaign_id=c1&status=stopped&page=1&per_page=50': page([
        enrollment({ id: 'e2', status: 'stopped', stop_reason: 'replied', next_step: null, lead: { id: 'l2', name: 'Bia Lima' } }),
      ]),
    })
    renderWithApp([{ path: '/campanhas/:id', element: <CampaignDetailPage /> }],
      { me: buildMe({}, ['campaigns.read', 'campaigns.manage']), path: '/campanhas/c1' })
    const user = userEvent.setup()

    expect(await screen.findByText('33,3%')).toBeInTheDocument()
    expect(await screen.findByText('Ana Souza')).toBeInTheDocument()

    await user.selectOptions(screen.getByLabelText('Situação'), 'stopped')

    expect(await screen.findByText('Bia Lima')).toBeInTheDocument()
    expect(screen.getByText('Respondeu')).toBeInTheDocument()
    expect(calls.some((call) => call.url.includes('status=stopped'))).toBe(true)
  })

  it('o cartão do lead mostra o próximo passo e permite encerrar', async () => {
    const { calls } = mockFetch({
      'GET /api/v1/cadence_enrollments?lead_id=l1&per_page=20': page([enrollment()]),
      'POST /api/v1/cadence_enrollments/e1/status': { status: 200, body: { data: enrollment({ status: 'stopped', stop_reason: 'manual' }) } },
    })
    renderPage(<LeadCadenceCard lead={{ id: 'l1', name: 'Ana Souza' }} />, { me: buildMe({}, ['campaigns.read', 'leads.manage']) })
    const user = userEvent.setup()

    expect(await screen.findByText(/Passo 2 de 3 · E-mail/)).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Evento de março' })).toBeInTheDocument()

    await user.click(screen.getByRole('button', { name: 'Encerrar' }))
    await user.click(within(await screen.findByRole('dialog')).getByRole('button', { name: 'Encerrar cadência' }))

    await waitFor(() => expect(calls.find((call) => call.method === 'POST')?.body).toEqual({ status: 'stopped' }))
  })

  it('registrar ligação com "Pediu para não ligar" avisa que o telefone será bloqueado', async () => {
    const { calls } = mockFetch({
      'POST /api/v1/leads/l1/calls': { status: 201, body: { data: { id: 'a1', kind: 'call' } } },
    })
    renderPage(<LogCallDialog lead={{ id: 'l1', name: 'Ana Souza', phone: '(11) 98888-7777' }} taskId="t1" onClose={() => {}} />,
      { me: buildMe({}, ['leads.manage']) })
    const user = userEvent.setup()

    await user.click(screen.getByLabelText('Pediu para não ligar'))
    expect(screen.getByText(/\(11\) 98888-7777 será bloqueado/)).toBeInTheDocument()

    await user.type(screen.getByLabelText('Anotações'), 'Pediu para tirar da lista')
    await user.click(screen.getByRole('button', { name: 'Registrar' }))

    await waitFor(() => expect(calls.find((call) => call.method === 'POST')?.body)
      .toEqual({ outcome: 'do_not_call', notes: 'Pediu para tirar da lista', task_id: 't1' }))
  })

  it('na lista de leads, quem gerencia campanhas seleciona leads e abre "Adicionar à campanha"', async () => {
    const lead = {
      id: 'l1', name: 'Ana Souza', status: 'open', contact: { id: 'ct1', name: 'Ana Souza' }, company: null,
      stage: { id: 's1', name: 'Novo', color: 'slate', kind: 'open' }, owner: null, source: null, estimated_value: null,
      lost_reason: null, notes: null, tags: [], stage_changed_at: '2026-12-01T10:00:00Z', last_activity_at: null,
      created_at: '2026-12-01T10:00:00Z', updated_at: '2026-12-01T10:00:00Z',
    }
    mockFetch({
      'GET /api/v1/pipeline_stages': { status: 200, body: { data: [] } },
      'GET /api/v1/leads?page=1&per_page=50&sort=recent': page([lead]),
      'GET /api/v1/campaigns?per_page=100': page([campaign]),
    })
    renderWithApp([{ path: '/leads', element: <LeadsPage /> }],
      { me: buildMe({}, ['leads.read', 'campaigns.manage']), path: '/leads?view=lista' })
    const user = userEvent.setup()

    await user.click(await screen.findByRole('checkbox', { name: 'Selecionar Ana Souza' }))
    expect(screen.queryByRole('button', { name: 'Distribuir' })).not.toBeInTheDocument()
    await user.click(screen.getByRole('button', { name: 'Adicionar à campanha' }))

    expect(await screen.findByRole('dialog', { name: /campanha/i })).toBeInTheDocument()
  })


  it('a ficha do lead mostra cadência, conversas e "Registrar ligação" com o telefone do contato', async () => {
    const lead = {
      id: 'l1', name: 'Ana Souza', status: 'open', company: null, can_edit: true,
      contact: { id: 'ct1', name: 'Ana Souza', email: 'ana@acme.com', phone: '+5511999990000', job_title: null },
      stage: { id: 's1', name: 'Novo', color: 'slate', kind: 'open' }, owner: null, source: null, estimated_value: null,
      lost_reason: null, notes: null, tags: [], stage_changed_at: '2026-12-01T10:00:00Z', last_activity_at: null,
      created_at: '2026-12-01T10:00:00Z', updated_at: '2026-12-01T10:00:00Z',
    }
    mockFetch({
      'GET /api/v1/leads/l1': { status: 200, body: { data: lead } },
      'GET /api/v1/pipeline_stages': { status: 200, body: { data: [] } },
      'GET /api/v1/cadence_enrollments?lead_id=l1&per_page=20': page([enrollment()]),
      'GET /api/v1/conversations?contact_id=ct1&per_page=10': page([{
        id: 'cv1', channel: 'whatsapp', status: 'open', unread_count: 2, last_message_at: '2026-12-07T10:00:00Z',
        preview: 'Pode me ligar amanhã?', contact: { id: 'ct1', name: 'Ana Souza' }, lead: { id: 'l1', name: 'Ana Souza' },
      }]),
    })
    renderWithApp([{ path: '/leads/:id', element: <LeadDetailPage /> }],
      { me: buildMe({}, ['leads.read', 'leads.manage', 'campaigns.read', 'inbox.read']), path: '/leads/l1' })
    const user = userEvent.setup()

    expect(await screen.findByText('Pode me ligar amanhã?')).toBeInTheDocument()
    expect(await screen.findByRole('link', { name: 'Evento de março' })).toBeInTheDocument()
    await user.click(screen.getByRole('button', { name: 'Registrar ligação' }))
    expect(within(await screen.findByRole('dialog')).getByText(/\+5511999990000/)).toBeInTheDocument()
  })


  it('a tarefa de ligação da cadência no painel liga pelo telefone e registra a ligação', async () => {
    const task = {
      id: 't1', kind: 'task', subject: 'Ligar para Ana Souza', body: null, outcome: null, occurred_at: '2026-12-08T10:00:00Z',
      due_at: '2026-12-08T12:00:00Z', completed_at: null, lead_id: 'l1', contact_id: 'ct1', company_id: null, user: null, mine: true,
      cadence_step_run_id: 'r1', call_phone: '+5511999990000', created_at: '2026-12-08T10:00:00Z',
    }
    const { calls } = mockFetch({
      'GET /api/v1/activities?mine=true&per_page=6': page([task]),
      'POST /api/v1/leads/l1/calls': { status: 201, body: { data: { id: 'a1', kind: 'call' } } },
    })
    renderPage(<DueTasksCard />, { me: buildMe({}, ['leads.manage']) })
    const user = userEvent.setup()

    expect(await screen.findByRole('link', { name: '+5511999990000' })).toHaveAttribute('href', 'tel:+5511999990000')
    await user.click(screen.getByRole('button', { name: 'Registrar ligação' }))
    const dialog = await screen.findByRole('dialog')
    await user.click(within(dialog).getByRole('radio', { name: 'Atendeu' }))
    await user.click(within(dialog).getByRole('button', { name: 'Registrar' }))
    await waitFor(() => expect(calls.find((call) => call.method === 'POST')?.body).toMatchObject({ task_id: 't1' }))
  })

})
