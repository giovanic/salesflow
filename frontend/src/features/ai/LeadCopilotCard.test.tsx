import { screen, waitFor, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { buildAiRequest, buildLead } from '@/test/ai'
import { buildMe, mockFetch, renderPage } from '@/test/utils'
import { LeadCopilotCard } from './LeadCopilotCard'

const me = (permissions = ['ai.use', 'leads.manage'], aiEnabled = true) => {
  const base = buildMe({}, permissions)
  return { ...base, current_organization: { ...base.current_organization!, ai_enabled: aiEnabled } }
}

const latest = (feature: string) => `GET /api/v1/ai_requests?feature=${feature}&lead_id=l1&latest=1`
const summary = { resumo: 'Rita está na etapa Novo e respondeu ontem.', pontos: ['Cargo: Diretora'], temperatura: 'quente', lacunas: ['Orçamento'] }

describe('LeadCopilotCard', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('sem pedido anterior, "Gerar resumo" cria o pedido e mostra "Gerando…" até o resultado chegar', async () => {
    const { calls } = mockFetch({
      [latest('lead_summary')]: { status: 200, body: { data: [] } },
      'POST /api/v1/ai_requests': { status: 202, body: { data: buildAiRequest({ status: 'pending' }) } },
      'GET /api/v1/ai_requests/r1': { status: 200, body: { data: buildAiRequest({ status: 'running' }) } },
    })
    renderPage(<LeadCopilotCard lead={buildLead()} />, { me: me() })
    const user = userEvent.setup()

    await user.click(await screen.findByRole('button', { name: 'Gerar resumo' }))

    expect(await screen.findByText('Gerando…')).toBeInTheDocument()
    expect(calls.find((call) => call.method === 'POST')?.body).toEqual({ feature: 'lead_summary', lead_id: 'l1', force: false })

    mockFetch({ 'GET /api/v1/ai_requests/r1': { status: 200, body: { data: buildAiRequest({ result: summary }) } } })
    expect(await screen.findByText(summary.resumo, {}, { timeout: 3000 })).toBeInTheDocument()
    expect(screen.queryByText('Gerando…')).not.toBeInTheDocument()
    expect(screen.getByText(/Sugestão da IA — confira antes de usar/)).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Gerar de novo' })).toBeInTheDocument()
  })

  it('limite estourado mostra a mensagem com a data de renovação', async () => {
    mockFetch({
      [latest('lead_summary')]: { status: 200, body: { data: [] } },
      'POST /api/v1/ai_requests': {
        status: 422,
        body: { error: { code: 'ai_limit_reached', message: 'x', details: { limit: 'monthly', resets_at: '2027-01-01T00:00:00-03:00' } } },
      },
    })
    renderPage(<LeadCopilotCard lead={buildLead()} />, { me: me() })

    await userEvent.setup().click(await screen.findByRole('button', { name: 'Gerar resumo' }))

    expect(await screen.findByRole('alert')).toHaveTextContent('O limite de IA da organização neste mês acabou — renova em 1 de jan. de 2027.')
  })

  it('👎 com comentário envia o feedback', async () => {
    const { calls } = mockFetch({
      [latest('lead_summary')]: { status: 200, body: { data: [buildAiRequest({ result: summary })] } },
      'GET /api/v1/ai_requests/r1': { status: 200, body: { data: buildAiRequest({ result: summary }) } },
      'POST /api/v1/ai_requests/r1/feedback': {
        status: 200, body: { data: buildAiRequest({ result: summary, feedback: 'not_useful', feedback_comment: 'Errou a etapa' }) },
      },
    })
    renderPage(<LeadCopilotCard lead={buildLead()} />, { me: me() })
    const user = userEvent.setup()

    await user.click(await screen.findByRole('button', { name: 'Não útil' }))
    await user.type(screen.getByLabelText('O que faltou? (opcional)'), 'Errou a etapa')
    await user.click(screen.getByRole('button', { name: 'Enviar' }))

    await waitFor(() => expect(calls.find((call) => call.url.endsWith('/feedback'))?.body)
      .toEqual({ rating: 'not_useful', comment: 'Errou a etapa' }))
  })

  it('próxima ação "tarefa" abre o formulário preenchido e só cria a atividade ao salvar', async () => {
    const action = buildAiRequest({
      id: 'r2', feature: 'next_action',
      result: { acao: 'task', titulo: 'Enviar proposta', motivo: 'Pediu os valores na ligação.', quando: 'amanha', rascunho: null, etapa_sugerida: null },
    })
    const { calls } = mockFetch({
      [latest('lead_summary')]: { status: 200, body: { data: [] } },
      [latest('next_action')]: { status: 200, body: { data: [action] } },
      'GET /api/v1/ai_requests/r2': { status: 200, body: { data: action } },
      'POST /api/v1/ai_requests/r2/applied': { status: 200, body: { data: { ...action, applied_action: 'task' } } },
      'POST /api/v1/activities': { status: 201, body: { data: { id: 'a1' } } },
    })
    renderPage(<LeadCopilotCard lead={buildLead()} />, { me: me() })
    const user = userEvent.setup()

    await user.click(await screen.findByRole('button', { name: 'Próxima ação' }))
    await user.click(await screen.findByRole('button', { name: 'Criar tarefa' }))

    const dialog = await screen.findByRole('dialog')
    expect(within(dialog).getByLabelText<HTMLInputElement>('Assunto').value).toBe('Enviar proposta')
    expect(within(dialog).getByLabelText<HTMLTextAreaElement>('Descrição').value).toBe('Pediu os valores na ligação.')
    expect(within(dialog).getByLabelText<HTMLInputElement>('Prazo').value).not.toBe('')
    expect(calls.some((call) => call.url === '/api/v1/activities')).toBe(false)
    expect(calls.find((call) => call.url.endsWith('/applied'))?.body).toEqual({ applied_action: 'task' })

    await user.click(within(dialog).getByRole('button', { name: 'Criar tarefa' }))
    await waitFor(() => expect(calls.find((call) => call.url === '/api/v1/activities')?.body)
      .toMatchObject({ lead_id: 'l1', kind: 'task', subject: 'Enviar proposta' }))
  })

  it('não aparece sem ai.use nem com a IA desligada', () => {
    mockFetch({})
    const { container, unmount } = renderPage(<LeadCopilotCard lead={buildLead()} />, { me: me(['leads.manage']) })
    expect(container).toBeEmptyDOMElement()
    unmount()

    const off = renderPage(<LeadCopilotCard lead={buildLead()} />, { me: me(['ai.use'], false) })
    expect(off.container).toBeEmptyDOMElement()
  })
})
