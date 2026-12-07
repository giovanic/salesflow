import { screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { buildMe, mockFetch, renderWithApp } from '@/test/utils'
import type { DataImport } from '@/lib/types'
import { ImportPage } from './ImportPage'

const pending: DataImport = {
  id: 'i1', kind: 'contacts', status: 'pending', filename: 'base.csv', headers: ['Nome', 'E-mail', 'Cidade'],
  mapping: ['name', 'email', null], options: { duplicate_strategy: 'skip' }, total_rows: 0, processed_rows: 0,
  created_count: 0, updated_count: 0, skipped_count: 0, failed_count: 0, row_errors: [], error_message: null,
  sample: [['Ana', 'ana@x.com', 'Recife']],
  fields: [{ key: 'name', label: 'Nome do contato' }, { key: 'email', label: 'E-mail' }, { key: 'phone', label: 'Telefone' }],
  user: null, started_at: null, finished_at: null, created_at: '2026-12-04T10:00:00Z',
}

const renderImport = () =>
  renderWithApp([{ path: '/dados/importacoes/:id', element: <ImportPage /> }], {
    me: buildMe({}, ['leads.import', 'contacts.manage', 'companies.manage']), path: '/dados/importacoes/i1',
  })

describe('ImportPage', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('envia o mapeamento e as opções, mostra a pré-visualização e inicia a importação', async () => {
    const { calls } = mockFetch({
      'GET /api/v1/data_imports/i1': { status: 200, body: { data: pending } },
      'GET /api/v1/tags': { status: 200, body: { data: [] } },
      'GET /api/v1/pipeline_stages': { status: 200, body: { data: [] } },
      'PATCH /api/v1/data_imports/i1': {
        status: 200,
        body: { data: { ...pending, preview: [
          { line: 2, outcome: 'created', values: { name: 'Ana', email: 'ana@x.com' } },
          { line: 3, outcome: 'failed', values: { name: 'Bia' }, messages: ['E-mail não é válido'] },
        ] } },
      },
      'POST /api/v1/data_imports/i1/start': { status: 202, body: { data: { ...pending, status: 'queued' } } },
    })
    const user = userEvent.setup()
    renderImport()

    // Escolher "Nome do contato" para a 3ª coluna tira o campo da 1ª (um campo por coluna).
    await user.selectOptions(await screen.findByLabelText('Campo para a coluna Cidade'), 'name')
    expect(screen.getByLabelText<HTMLSelectElement>('Campo para a coluna Nome').value).toBe('')
    await user.selectOptions(screen.getByLabelText('Campo para a coluna Nome'), 'name')
    await user.selectOptions(screen.getByLabelText('Base legal dos contatos (LGPD)'), 'consent')
    await user.click(screen.getByRole('button', { name: 'Pré-visualizar' }))

    const patch = calls.find((call) => call.method === 'PATCH')
    expect(patch?.body).toEqual({ mapping: ['name', 'email', null], options: { duplicate_strategy: 'skip', legal_basis: 'consent' } })
    expect(await screen.findByText('3. Pré-visualização')).toBeInTheDocument()
    expect(screen.getByText('Novo')).toBeInTheDocument()
    expect(screen.getByText('E-mail não é válido')).toBeInTheDocument()

    await user.click(screen.getByRole('button', { name: 'Importar planilha' }))
    await waitFor(() => expect(calls.some((call) => call.method === 'POST' && call.url.endsWith('/start'))).toBe(true))
  })

  it('pede distribuição automática sem responsável padrão', async () => {
    const leads: DataImport = { ...pending, kind: 'leads', headers: ['Nome'], mapping: ['name'], sample: [['Ana']] }
    const { calls } = mockFetch({
      'GET /api/v1/data_imports/i1': { status: 200, body: { data: leads } },
      'GET /api/v1/tags': { status: 200, body: { data: [] } },
      'GET /api/v1/pipeline_stages': { status: 200, body: { data: [] } },
      'GET /api/v1/memberships?status=active&per_page=100': { status: 200, body: { data: [], meta: { pagination: { page: 1, per_page: 100, total: 0, total_pages: 1 } } } },
      'PATCH /api/v1/data_imports/i1': { status: 200, body: { data: { ...leads, preview: [] } } },
    })
    const me = buildMe({}, ['leads.import', 'leads.assign', 'contacts.manage', 'companies.manage'])
    me.current_organization!.auto_assign_available = true
    const user = userEvent.setup()
    renderWithApp([{ path: '/dados/importacoes/:id', element: <ImportPage /> }], { me, path: '/dados/importacoes/i1' })

    await user.selectOptions(await screen.findByLabelText('Base legal dos contatos (LGPD)'), 'consent')
    await user.selectOptions(screen.getByLabelText('Responsável padrão'), 'auto')
    await user.click(screen.getByRole('button', { name: 'Pré-visualizar' }))

    await waitFor(() => expect(calls.some((call) => call.method === 'PATCH')).toBe(true))
    const patch = calls.find((call) => call.method === 'PATCH')!
    const options = (patch.body as { options: Record<string, unknown> }).options
    expect(options.auto_assign).toBe(true)
    expect(options).not.toHaveProperty('owner_id')
  })

  it('mostra o resultado e as linhas com erro de uma importação concluída', async () => {
    mockFetch({
      'GET /api/v1/data_imports/i1': {
        status: 200,
        body: { data: { ...pending, status: 'completed', total_rows: 3, processed_rows: 3, created_count: 2, failed_count: 1,
          row_errors: [{ line: 4, messages: ['Nome não pode ficar em branco'] }] } },
      },
    })
    renderImport()

    expect(await screen.findByText('3 linhas processadas.')).toBeInTheDocument()
    expect(screen.getByText('Nome não pode ficar em branco')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Ver contatos' })).toHaveAttribute('href', '/contatos')
  })
})
