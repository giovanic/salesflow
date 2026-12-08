import { screen, waitFor, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { buildMe, mockFetch, renderWithApp } from '@/test/utils'
import type { Conversation, Message } from '@/lib/types'
import { UnsubscribePage } from '@/features/public/UnsubscribePage'
import { InboxPage } from './InboxPage'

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
const me = buildMe({}, ['inbox.read', 'inbox.reply', 'leads.manage'])
const routes = [
  { path: '/caixa-de-entrada', element: <InboxPage /> },
  { path: '/caixa-de-entrada/:id', element: <InboxPage /> },
]

describe('Caixa de entrada', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('a lista destaca as conversas com mensagens não lidas', async () => {
    mockFetch({
      [LIST]: page([
        conversation({ id: 'cv1', unread_count: 3, contact: { id: 'ct1', name: 'Ana Souza' } }),
        conversation({ id: 'cv2', unread_count: 0, contact: { id: 'ct2', name: 'Bruno Lima' }, preview: 'Obrigado!' }),
      ]),
    })
    renderWithApp(routes, { me, path: '/caixa-de-entrada' })

    const unread = await screen.findByRole('link', { name: /Ana Souza/ })
    expect(within(unread).getByText('3 não lidas')).toBeInTheDocument()
    const read = screen.getByRole('link', { name: /Bruno Lima/ })
    expect(within(read).queryByText(/não lidas/)).not.toBeInTheDocument()
    expect(screen.getByText('Escolha uma conversa para ler.')).toBeInTheDocument()
  })

  it('no WhatsApp fora da janela de 24 h, a resposta é por modelo aprovado', async () => {
    const whatsapp = conversation({ channel: 'whatsapp', whatsapp_window_open: false, subject: null })
    const { calls } = mockFetch({
      [LIST]: page([whatsapp]),
      'GET /api/v1/conversations/cv1': { status: 200, body: { data: { ...whatsapp, messages: [message({ channel: 'whatsapp', subject: null })] } } },
      'GET /api/v1/whatsapp_templates': { status: 200, body: { data: [{ name: 'retomar_contato', language: 'pt_BR', body: 'Olá {{1}}, podemos falar?', params_count: 1 }] } },
      'POST /api/v1/conversations/cv1/reply': { status: 201, body: { data: message({ id: 'm2', direction: 'outbound', status: 'queued' }) } },
    })
    renderWithApp(routes, { me, path: '/caixa-de-entrada/cv1' })
    const user = userEvent.setup()

    expect(await screen.findByText(/Passaram 24 horas/)).toBeInTheDocument()
    expect(screen.queryByLabelText('Mensagem')).not.toBeInTheDocument()
    await screen.findByRole('option', { name: 'retomar_contato' })
    await user.selectOptions(screen.getByLabelText('Modelo aprovado'), 'retomar_contato')
    await user.type(screen.getByLabelText('Parâmetro {{1}}'), 'Ana')
    await user.click(screen.getByRole('button', { name: 'Enviar' }))

    await waitFor(() => expect(calls.find((call) => call.method === 'POST')?.body)
      .toEqual({ template_name: 'retomar_contato', template_language: 'pt_BR', template_params: ['Ana'] }))
  })

  it('em conta sandbox, "Simular resposta" grava uma resposta do contato', async () => {
    const sandbox = conversation({ channel_account: { id: 'acc1', name: 'Sandbox', sandbox: true } })
    const { calls } = mockFetch({
      [LIST]: page([sandbox]),
      'GET /api/v1/conversations/cv1': { status: 200, body: { data: { ...sandbox, messages: [message()] } } },
      'POST /api/v1/conversations/cv1/simulate': { status: 200, body: { data: sandbox } },
    })
    renderWithApp(routes, { me, path: '/caixa-de-entrada/cv1' })
    const user = userEvent.setup()

    await user.click(await screen.findByRole('button', { name: 'Simular resposta' }))
    await waitFor(() => expect(calls.find((call) => call.url.endsWith('/simulate'))?.body).toMatchObject({ event: 'reply' }))
  })

  it('a resposta de e-mail usa a caixa de texto', async () => {
    const { calls } = mockFetch({
      [LIST]: page([conversation()]),
      'GET /api/v1/conversations/cv1': { status: 200, body: { data: { ...conversation(), messages: [message()] } } },
      'POST /api/v1/conversations/cv1/reply': { status: 201, body: { data: message({ id: 'm2', direction: 'outbound', status: 'queued' }) } },
    })
    renderWithApp(routes, { me, path: '/caixa-de-entrada/cv1' })
    const user = userEvent.setup()

    await user.type(await screen.findByLabelText('Mensagem'), 'Segue em anexo.')
    await user.click(screen.getByRole('button', { name: 'Enviar' }))
    await waitFor(() => expect(calls.find((call) => call.method === 'POST')?.body).toEqual({ body: 'Segue em anexo.' }))
  })
})

describe('Descadastro', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('mostra o endereço mascarado e só descadastra depois do clique', async () => {
    const { calls } = mockFetch({
      'GET /api/v1/unsubscribe/tok123': { status: 200, body: { data: { organization_name: 'Acme', channel: 'email', masked_address: 'an***@acme.com', already: false } } },
      'POST /api/v1/unsubscribe/tok123': { status: 200, body: { data: { unsubscribed: true } } },
    })
    renderWithApp([{ path: '/descadastro/:token', element: <UnsubscribePage /> }], { path: '/descadastro/tok123' })
    const user = userEvent.setup()

    expect(await screen.findByText(/an\*\*\*@acme\.com/)).toBeInTheDocument()
    expect(calls.some((call) => call.method === 'POST')).toBe(false)
    await user.click(screen.getByRole('button', { name: 'Confirmar descadastro' }))
    expect(await screen.findByText(/não vai mais receber/)).toBeInTheDocument()
    expect(calls.filter((call) => call.method === 'POST')).toHaveLength(1)
  })

  it('link inválido mostra aviso', async () => {
    mockFetch({})
    renderWithApp([{ path: '/descadastro/:token', element: <UnsubscribePage /> }], { path: '/descadastro/ruim' })
    expect(await screen.findByText(/Link inválido/)).toBeInTheDocument()
  })
})
