import { screen, waitFor, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { StepDialog } from '@/features/cadences/StepDialog'
import { InboxPage } from '@/features/inbox/InboxPage'
import { LeadMeetingsCard } from '@/features/meetings/LeadMeetingsCard'
import type { Conversation, Message } from '@/lib/types'
import { buildAiRequest } from '@/test/ai'
import { buildMeeting } from '@/test/meetings'
import { buildMe, mockFetch, renderPage, renderWithApp } from '@/test/utils'

const me = (permissions: string[]) => {
  const base = buildMe({}, ['ai.use', ...permissions])
  return { ...base, current_organization: { ...base.current_organization!, ai_enabled: true } }
}

const conversation = (overrides: Partial<Conversation> = {}): Conversation => ({
  id: 'cv1', channel: 'email', status: 'open', subject: 'Proposta', unread_count: 0, last_message_at: '2026-12-07T10:00:00Z',
  last_inbound_at: '2026-12-07T10:00:00Z', whatsapp_window_open: null, contact: { id: 'ct1', name: 'Ana Souza' },
  lead: { id: 'l1', name: 'Ana Souza', owner_id: 'u1' }, channel_account: { id: 'acc1', name: 'Comercial', sandbox: false },
  preview: 'Pode me mandar a proposta?', can_reply: true, ...overrides,
})

const message = (overrides: Partial<Message> = {}): Message => ({
  id: 'm1', direction: 'inbound', channel: 'email', status: 'received', subject: 'Re: Proposta', body: 'Pode me mandar a proposta?',
  template_name: null, template_params: [], from_address: 'ana@acme.com', to_address: 'vendas@empresa.com', sent_by: null,
  error_code: null, error_message: null, step_run_id: null, created_at: '2026-12-07T10:00:00Z', sent_at: null,
  delivered_at: null, read_at: null, received_at: '2026-12-07T10:00:00Z', ...overrides,
})

const page = <T,>(data: T[]) => ({ status: 200, body: { data, meta: { pagination: { page: 1, per_page: 25, total: data.length, total_pages: 1 } } } })
const LIST = 'GET /api/v1/conversations?status=open&page=1&per_page=25'
const routes = [{ path: '/caixa-de-entrada/:id', element: <InboxPage /> }]
const inbox = (c: Conversation, extra: Record<string, { status: number; body?: unknown }> = {}) => mockFetch({
  [LIST]: page([c]),
  'GET /api/v1/conversations/cv1': { status: 200, body: { data: { ...c, messages: [message({ channel: c.channel })] } } },
  'GET /api/v1/whatsapp_templates': { status: 200, body: { data: [] } },
  'GET /api/v1/ai_requests?feature=reply_draft&conversation_id=cv1&latest=1': { status: 200, body: { data: [] } },
  ...extra,
})

describe('IA na caixa de entrada, nas reuniões e na cadência', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('"Sugerir resposta" manda o tom e "Usar" preenche a mensagem sem enviar', async () => {
    const draft = buildAiRequest({ id: 'r1', feature: 'reply_draft', lead_id: null, conversation_id: 'cv1',
      params: { tom: 'formal' }, result: { assunto: 'Re: Proposta', corpo: 'Prezada Ana, segue a proposta.' } })
    const { calls } = inbox(conversation(), {
      'POST /api/v1/ai_requests': { status: 202, body: { data: draft } },
      'GET /api/v1/ai_requests/r1': { status: 200, body: { data: draft } },
      'POST /api/v1/ai_requests/r1/applied': { status: 200, body: { data: { ...draft, applied_action: 'reply' } } },
    })
    renderWithApp(routes, { me: me(['inbox.read', 'inbox.reply']), path: '/caixa-de-entrada/cv1' })
    const user = userEvent.setup()

    await user.selectOptions(await screen.findByLabelText('Tom'), 'formal')
    await user.click(screen.getByRole('button', { name: 'Sugerir resposta' }))
    expect(calls.find((call) => call.method === 'POST')?.body).toEqual({ feature: 'reply_draft', conversation_id: 'cv1', params: { tom: 'formal' }, force: false })

    await user.click(await screen.findByRole('button', { name: 'Usar' }))
    await waitFor(() => expect(screen.getByLabelText<HTMLTextAreaElement>('Mensagem').value).toBe('Prezada Ana, segue a proposta.'))
    expect(calls.find((call) => call.url.endsWith('/applied'))?.body).toEqual({ applied_action: 'reply' })
    expect(calls.some((call) => call.url.endsWith('/reply'))).toBe(false)
  })

  it('no WhatsApp fora da janela não há sugestão de resposta', async () => {
    inbox(conversation({ channel: 'whatsapp', whatsapp_window_open: false, subject: null }))
    renderWithApp(routes, { me: me(['inbox.read', 'inbox.reply']), path: '/caixa-de-entrada/cv1' })

    expect(await screen.findByText(/Passaram 24 horas/)).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'Sugerir resposta' })).not.toBeInTheDocument()
  })

  it('a análise que percebe o pedido de saída mostra o alerta com o link do consentimento', async () => {
    const analysis = buildAiRequest({ id: 'r2', feature: 'conversation_analysis', lead_id: null, conversation_id: 'cv1',
      result: { intencao: 'pediu_para_sair', sentimento: 'negativo', objecoes: [], resumo: 'Pediu para não receber mais.', proximo_passo: 'Registrar o descadastro.' } })
    inbox(conversation(), {
      'GET /api/v1/ai_requests?feature=conversation_analysis&conversation_id=cv1&latest=1': { status: 200, body: { data: [analysis] } },
      'GET /api/v1/ai_requests/r2': { status: 200, body: { data: analysis } },
    })
    renderWithApp(routes, { me: me(['inbox.read', 'inbox.reply']), path: '/caixa-de-entrada/cv1' })
    const user = userEvent.setup()

    await user.click(await screen.findByRole('button', { name: 'Analisar' }))

    const alert = await screen.findByText(/pediu para não receber mais mensagens/)
    expect(within(alert.closest('[role="status"]') as HTMLElement).getByRole('link', { name: 'Abrir consentimento do contato' }))
      .toHaveAttribute('href', '/contatos/ct1')
  })

  it('"Preparar reunião" abre o diálogo com as perguntas', async () => {
    const prep = buildAiRequest({ id: 'r3', feature: 'meeting_prep', lead_id: null, meeting_id: 'm1',
      result: { contexto: 'Reunião com Rita.', dores: ['Prospecção manual'], historico: [], perguntas: ['Quem decide a compra?'], riscos: [], objetivo_sugerido: 'Confirmar a dor.' } })
    mockFetch({
      'GET /api/v1/meetings?lead_id=l1&per_page=20': page([buildMeeting({ scheduled_at: '2099-01-01T13:00:00Z' })]),
      'GET /api/v1/ai_requests?feature=meeting_prep&meeting_id=m1&latest=1': { status: 200, body: { data: [prep] } },
      'GET /api/v1/ai_requests/r3': { status: 200, body: { data: prep } },
    })
    renderPage(<LeadMeetingsCard lead={{ id: 'l1', name: 'Rita Alfa' }} />, { me: me(['meetings.read']) })
    const user = userEvent.setup()

    await user.click(await screen.findByRole('button', { name: 'Preparar reunião' }))

    const dialog = await screen.findByRole('dialog')
    expect(await within(dialog).findByText('Quem decide a compra?')).toBeInTheDocument()
  })

  it('"Escrever com IA" no passo de e-mail preenche assunto e corpo', async () => {
    const draft = buildAiRequest({ id: 'r4', feature: 'cadence_step_draft', lead_id: null, cadence_id: 'cd1', params: { posicao: 2 },
      result: { assunto: '{{empresa.nome}}: uma ideia', corpo: 'Olá, {{contato.primeiro_nome}}!' } })
    mockFetch({
      'GET /api/v1/ai_requests?feature=cadence_step_draft&cadence_id=cd1&latest=1': { status: 200, body: { data: [] } },
      'POST /api/v1/ai_requests': { status: 202, body: { data: draft } },
      'GET /api/v1/ai_requests/r4': { status: 200, body: { data: draft } },
      'POST /api/v1/ai_requests/r4/applied': { status: 200, body: { data: draft } },
    })
    renderPage(<StepDialog step={null} number={2} cadenceId="cd1" onSave={() => {}} onClose={() => {}} />, { me: me(['campaigns.manage']) })
    const user = userEvent.setup()

    await user.click(await screen.findByRole('button', { name: 'Escrever com IA' }))
    await user.click(await screen.findByRole('button', { name: 'Escrever o e-mail' }))
    await user.click(await screen.findByRole('button', { name: 'Usar' }))

    await waitFor(() => expect(screen.getByLabelText<HTMLInputElement>('Assunto').value).toBe('{{empresa.nome}}: uma ideia'))
    expect(screen.getByLabelText<HTMLTextAreaElement>('Mensagem').value).toBe('Olá, {{contato.primeiro_nome}}!')
  })

  it('sem campaigns.manage o passo não oferece a IA', () => {
    mockFetch({})
    renderPage(<StepDialog step={null} number={1} cadenceId="cd1" onSave={() => {}} onClose={() => {}} />, { me: me(['campaigns.read']) })
    expect(screen.queryByRole('button', { name: 'Escrever com IA' })).not.toBeInTheDocument()
  })
})
