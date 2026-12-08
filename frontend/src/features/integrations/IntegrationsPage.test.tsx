import { screen, waitFor, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { buildMe, mockFetch, renderPage } from '@/test/utils'
import type { ChannelAccount } from '@/lib/types'
import { IntegrationsPage } from './IntegrationsPage'

const base = {
  user: null, default: true, status: 'active', status_message: null, daily_limit: 200, has_credentials: true,
  webhook_url: null, verify_token: null, last_checked_at: null, created_at: '2026-12-07T10:00:00Z', updated_at: '2026-12-07T10:00:00Z',
} as const

const emailAccount: ChannelAccount = {
  ...base, id: 'a1', channel: 'email', provider: 'smtp_imap', name: 'Caixa de vendas',
  settings: { from_address: 'vendas@acme.com.br', from_name: 'Vendas', smtp_host: 'smtp.acme.com.br', smtp_port: 587,
    smtp_username: 'vendas@acme.com.br', imap_host: 'imap.acme.com.br', imap_port: 993, imap_username: 'vendas@acme.com.br', templates_count: 0 },
}

const brokenAccount: ChannelAccount = {
  ...base, id: 'a2', channel: 'email', provider: 'smtp_imap', name: 'Caixa antiga', default: false, status: 'error',
  status_message: 'Usuário ou senha inválidos', settings: { from_address: 'antiga@acme.com.br', templates_count: 0 },
}

function setup(extra: Record<string, { status: number; body?: unknown }> = {}) {
  const mock = mockFetch({
    'GET /api/v1/channel_accounts': { status: 200, body: { data: [emailAccount, brokenAccount] } },
    ...extra,
  })
  renderPage(<IntegrationsPage />, { me: buildMe({}, ['integrations.manage']), path: '/integracoes' })
  return mock
}

describe('IntegrationsPage', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('lista as contas com a situação e testa a conexão', async () => {
    const { calls } = setup({ 'POST /api/v1/channel_accounts/a1/test': { status: 200, body: { data: { ...emailAccount, last_checked_at: '2026-12-08T09:00:00Z' } } } })
    const user = userEvent.setup()

    expect(await screen.findByText('Caixa de vendas')).toBeInTheDocument()
    expect(screen.getByText('Usuário ou senha inválidos')).toBeInTheDocument()
    expect(screen.getByText('Com erro')).toBeInTheDocument()

    await user.click(screen.getByRole('button', { name: 'Testar conexão de Caixa de vendas' }))

    await waitFor(() => expect(calls.some((call) => call.method === 'POST' && call.url === '/api/v1/channel_accounts/a1/test')).toBe(true))
  })

  it('ao editar a caixa de e-mail não reenvia a senha vazia', async () => {
    const { calls } = setup({ 'PATCH /api/v1/channel_accounts/a1': { status: 200, body: { data: emailAccount } } })
    const user = userEvent.setup()

    await user.click(await screen.findByRole('button', { name: 'Editar Caixa de vendas' }))
    const dialog = await screen.findByRole('dialog')
    const name = within(dialog).getByLabelText('Nome')
    await user.clear(name)
    await user.type(name, 'Vendas')
    await user.click(within(dialog).getByRole('button', { name: 'Salvar' }))

    await waitFor(() => expect(calls.find((call) => call.method === 'PATCH')).toBeDefined())
    const body = calls.find((call) => call.method === 'PATCH')!.body as Record<string, unknown>
    expect(body).toMatchObject({ name: 'Vendas' })
    expect(body).not.toHaveProperty('smtp_password')
    expect(body).not.toHaveProperty('imap_password')
  })

  it('o WhatsApp mostra a URL do webhook e o token de verificação depois de salvar', async () => {
    setup({
      'POST /api/v1/channel_accounts': {
        status: 201,
        body: { data: { ...base, id: 'w1', channel: 'whatsapp', provider: 'whatsapp_cloud', name: 'WhatsApp Vendas',
          settings: { phone_number_id: '1098', waba_id: '2098', display_phone: '+55 11 4000-0000', templates_count: 0 },
          webhook_url: 'https://api.salesflow.com.br/webhooks/whatsapp/tok123', verify_token: 'verifica-abc' } },
      },
    })
    const user = userEvent.setup()

    await user.click(await screen.findByRole('button', { name: 'Conectar WhatsApp' }))
    const dialog = await screen.findByRole('dialog')
    await user.selectOptions(within(dialog).getByLabelText('Provedor'), 'whatsapp_cloud')
    await user.type(within(dialog).getByLabelText('Nome'), 'WhatsApp Vendas')
    await user.type(within(dialog).getByLabelText('Phone number ID'), '1098')
    await user.type(within(dialog).getByLabelText('WhatsApp Business Account ID'), '2098')
    await user.type(within(dialog).getByLabelText('Token de acesso'), 'EAAG')
    await user.type(within(dialog).getByLabelText('App secret'), 'segredo')
    await user.click(within(dialog).getByRole('button', { name: 'Salvar' }))

    expect(await within(dialog).findByDisplayValue('https://api.salesflow.com.br/webhooks/whatsapp/tok123')).toBeInTheDocument()
    expect(within(dialog).getByDisplayValue('verifica-abc')).toBeInTheDocument()
  })
})
