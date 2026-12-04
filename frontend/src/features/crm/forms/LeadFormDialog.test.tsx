import { screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { buildMe, mockFetch, renderPage } from '@/test/utils'
import { useToastStore } from '@/stores/toast'
import { LeadFormDialog } from './LeadFormDialog'

const emptyPage = { data: [], meta: { pagination: { page: 1, per_page: 100, total: 0, total_pages: 1 } } }

function setup(owner: { id: string; name: string } | null) {
  const mocks = mockFetch({
    'GET /api/v1/pipeline_stages': { status: 200, body: { data: [] } },
    'GET /api/v1/memberships?status=active&per_page=100': { status: 200, body: emptyPage },
    'GET /api/v1/tags': { status: 200, body: { data: [] } },
    'POST /api/v1/leads': { status: 201, body: { data: { id: 'l1', owner } } },
  })
  const me = buildMe({}, ['leads.create', 'leads.assign', 'contacts.manage'])
  me.current_organization!.auto_assign_available = true
  const onSaved = vi.fn()
  renderPage(<LeadFormDialog onClose={() => {}} onSaved={onSaved} />, { me })
  return { ...mocks, onSaved }
}

async function createWithAutoAssign() {
  const user = userEvent.setup()
  await user.type(screen.getByLabelText('Nome do contato'), 'Rita')
  await user.selectOptions(screen.getByLabelText('Responsável'), 'auto')
  await user.click(screen.getByRole('button', { name: 'Criar lead' }))
}

describe('LeadFormDialog', () => {
  afterEach(() => {
    vi.unstubAllGlobals()
    useToastStore.setState({ toasts: [] })
  })

  it('pede a distribuição automática sem mandar responsável', async () => {
    const { calls, onSaved } = setup({ id: 'u9', name: 'Bruno SDR' })
    await createWithAutoAssign()

    await waitFor(() => expect(onSaved).toHaveBeenCalled())
    const body = calls.find((call) => call.method === 'POST')?.body as Record<string, unknown>
    expect(body.auto_assign).toBe(true)
    expect(body).not.toHaveProperty('owner_id')
    expect(useToastStore.getState().toasts.at(-1)?.message).toBe('Lead criado e distribuído para Bruno SDR')
  })

  it('avisa quando ninguém da equipe padrão está recebendo leads', async () => {
    const { onSaved } = setup(null)
    await createWithAutoAssign()

    await waitFor(() => expect(onSaved).toHaveBeenCalled())
    expect(useToastStore.getState().toasts.at(-1)).toMatchObject({
      tone: 'error', message: 'Lead criado sem responsável: ninguém da equipe padrão está recebendo leads.',
    })
  })
})
