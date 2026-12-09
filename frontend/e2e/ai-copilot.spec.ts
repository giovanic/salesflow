import { expect, test, type Page } from '@playwright/test'
import { waitForLink } from './mailpit'

// Roda com AI_PROVIDER=sandbox (padrão do docker compose): as respostas da IA são determinísticas e saem do
// contexto do registro; os pedidos passam pela fila `ai` do Sidekiq, como em produção.
// Uma pessoa só (a gestora, com todas as permissões): a suíte inteira precisa caber no limite de 10 cadastros por
// hora por IP. O que cada papel pode pedir está nos specs de request e no Vitest.
const PASSWORD = 'senha-segura-123'
const unique = () => `${Date.now()}-${Math.random().toString(36).slice(2, 7)}`
const toast = (page: Page, text: string) => expect(page.getByRole('status').filter({ hasText: text })).toBeVisible()
const AI_TIMEOUT = { timeout: 30_000 }

/** Data e hora de daqui a alguns dias no fuso padrão da organização, no formato do campo datetime-local. */
function daysAheadInSaoPaulo(days: number) {
  const parts = Object.fromEntries(
    new Intl.DateTimeFormat('en-US', {
      timeZone: 'America/Sao_Paulo', hourCycle: 'h23', year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit',
    }).formatToParts(new Date(Date.now() + days * 86_400_000)).map((part) => [part.type, part.value]),
  )
  return `${parts.year}-${parts.month}-${parts.day}T10:00`
}

test('AI Copilot: liga a IA → ficha do lead → caixa de entrada → preparação da reunião → insights → consumo', async ({ page }) => {
  test.setTimeout(240_000)
  const id = unique()
  const owner = `gestora-${id}@exemplo.com.br`
  const nav = page.getByRole('navigation', { name: 'Principal' })

  // 1. Organização nova
  await page.goto('/cadastro')
  await page.getByLabel('Nome completo').fill('Gabi Gestora')
  await page.getByLabel('E-mail de trabalho').fill(owner)
  await page.getByLabel('Senha').fill(PASSWORD)
  await page.getByRole('button', { name: 'Criar conta' }).click()
  await page.getByLabel('Nome da empresa').fill(`IA ${id}`)
  await page.getByRole('button', { name: 'Continuar' }).click()
  await page.getByRole('button', { name: 'Pular por agora' }).click()
  await expect(page.getByRole('heading', { name: 'Olá, Gabi' })).toBeVisible()

  // 2. A dona liga a IA: sem marcar o aceite do aviso de dados, não salva
  await page.goto('/configuracoes/ia')
  await page.getByLabel('Ligar o AI Copilot').check()
  await expect(page.getByText(/Anthropic \(EUA\)/)).toBeVisible()
  await expect(page.getByRole('button', { name: 'Salvar' })).toBeDisabled()
  await page.getByLabel(/Li e aceito/).check()
  await page.getByRole('button', { name: 'Salvar' }).click()
  await toast(page, 'Configuração da IA salva')

  // 3. Caixa de e-mail em sandbox e cadência de um e-mail, para o lead ter uma conversa
  await nav.getByRole('link', { name: 'Integrações' }).click()
  await page.getByRole('button', { name: 'Nova caixa de e-mail' }).click()
  await page.getByLabel('Provedor').selectOption('sandbox')
  await page.getByLabel('Nome', { exact: true }).fill('Caixa comercial')
  await page.getByLabel('E-mail do remetente').fill(`vendas-${id}@exemplo.com.br`)
  await page.getByLabel('Nome do remetente').fill('Gabi Gestora')
  await page.getByRole('button', { name: 'Salvar' }).click()
  await toast(page, 'Caixa conectada')

  await nav.getByRole('link', { name: 'Cadências' }).click()
  await page.getByRole('button', { name: 'Nova cadência' }).click()
  await page.getByLabel('Nome', { exact: true }).fill(`Outbound ${id}`)
  await page.getByLabel('Situação').selectOption('active')
  for (const day of ['Dom', 'Sáb']) await page.getByLabel(day, { exact: true }).check()
  await page.getByLabel('Das').fill('00:00')
  await page.getByLabel('Até').fill('23:59')
  await page.getByRole('button', { name: 'Adicionar passo' }).click()
  const step = page.getByRole('dialog')
  await step.getByLabel('Assunto').fill('Uma ideia rápida')
  await step.getByLabel('Mensagem').fill('Olá {{contato.primeiro_nome}}, posso te mostrar como ganhar tempo na prospecção?')
  await step.getByRole('button', { name: 'Aplicar' }).click()
  await page.getByRole('button', { name: 'Salvar' }).click()
  await toast(page, 'Cadência criada')

  await nav.getByRole('link', { name: 'Campanhas' }).click()
  await page.getByRole('button', { name: 'Nova campanha' }).click()
  await page.getByLabel('Nome', { exact: true }).fill(`Evento ${id}`)
  await page.getByLabel('Cadência').selectOption({ label: `Outbound ${id} · Ativa` })
  await page.getByRole('button', { name: 'Salvar' }).click()
  await toast(page, 'Campanha criada')
  await page.getByRole('button', { name: 'Iniciar' }).click()
  await toast(page, 'Campanha iniciada')

  // 4. Lead novo; na ficha, gera o resumo, avalia e pede a próxima ação
  await nav.getByRole('link', { name: 'Leads' }).click()
  await page.getByRole('button', { name: 'Novo lead' }).click()
  await page.getByLabel('Nome do contato').fill('Ana Alves')
  await page.getByLabel('E-mail').fill(`ana-${id}@cliente.com.br`)
  await page.getByRole('button', { name: 'Criar lead' }).click()
  await toast(page, 'Lead criado')
  await page.goto('/leads?view=lista')
  await page.getByRole('link', { name: 'Ana Alves' }).click()

  await page.getByRole('button', { name: 'Gerar resumo' }).click()
  await expect(page.getByText(/Ana Alves está na etapa/)).toBeVisible(AI_TIMEOUT)
  await expect(page.getByText(/Sugestão da IA — confira antes de usar/)).toBeVisible()
  await page.getByRole('button', { name: 'Útil', exact: true }).click()
  await expect(page.getByRole('button', { name: 'Útil', exact: true })).toHaveAttribute('aria-pressed', 'true')

  // Lead sem atividades: o sandbox sugere ligar; o botão abre o registro da ligação do lead (nada muda sozinho)
  const copilot = page.getByRole('group', { name: 'Copilot' }).locator('..')
  await copilot.getByRole('button', { name: 'Próxima ação' }).click()
  await copilot.getByRole('button', { name: 'Sugerir próxima ação' }).click()
  await expect(copilot.getByText('Ligar para Ana')).toBeVisible(AI_TIMEOUT)
  await copilot.getByRole('button', { name: 'Registrar ligação' }).click()
  await expect(page.getByRole('dialog', { name: /Registrar ligação · Ana Alves/ })).toBeVisible()
  await page.getByRole('dialog').getByRole('button', { name: 'Cancelar' }).click()

  // Reunião com o lead, conduzida pela gestora
  await page.getByRole('button', { name: 'Agendar reunião' }).click()
  await page.getByLabel('Executivo').selectOption({ label: 'Gabi Gestora' })
  await page.getByLabel('Data e hora').fill(daysAheadInSaoPaulo(2))
  await page.getByRole('button', { name: 'Salvar' }).click()
  await toast(page, 'Reunião agendada')

  // 5. O lead entra na campanha; o e-mail sai e o contato responde (sandbox)
  await page.goto('/leads?view=lista')
  await page.getByRole('checkbox', { name: 'Selecionar Ana Alves' }).check()
  await page.getByRole('button', { name: 'Adicionar à campanha' }).click()
  await page.getByRole('dialog').getByLabel('Campanha', { exact: true }).selectOption({ label: `Evento ${id} · Em andamento` })
  await page.getByRole('button', { name: 'Adicionar 1 lead' }).click()
  await toast(page, '1 lead adicionado à campanha')
  await waitForLink(`ana-${id}@cliente.com.br`, /https?:\/\/[^/\s]+\/descadastro\/[^\s"'<>)\]]+/, 60_000)
  await nav.getByRole('link', { name: /Caixa de entrada/ }).click()
  await page.getByRole('link', { name: /Ana Alves/ }).click()
  await page.getByRole('button', { name: 'Simular resposta' }).click()
  await toast(page, 'Resposta simulada')

  // 6. Analisa a conversa, pede a sugestão de resposta, usa e envia
  await page.getByRole('button', { name: 'Analisar', exact: true }).click()
  await page.getByRole('button', { name: 'Analisar conversa' }).click()
  await expect(page.getByText('Responder ainda hoje.')).toBeVisible(AI_TIMEOUT)
  await page.getByRole('button', { name: 'Sugerir resposta' }).click()
  await page.getByRole('button', { name: 'Usar', exact: true }).click({ timeout: 30_000 })
  await expect(page.getByLabel('Mensagem')).toHaveValue(/Obrigado pelo retorno/)
  await page.getByRole('button', { name: 'Enviar', exact: true }).click()
  await expect(page.getByRole('list', { name: 'Mensagens' }).getByText(/Obrigado pelo retorno/)).toBeVisible()

  // 7. Quem conduz a reunião a prepara
  await nav.getByRole('link', { name: 'Reuniões' }).click()
  await page.getByRole('button', { name: 'Preparar reunião' }).first().click()
  await page.getByRole('button', { name: 'Preparar com IA' }).click()
  await expect(page.getByRole('dialog').getByText('Perguntas para fazer')).toBeVisible(AI_TIMEOUT)
  await page.keyboard.press('Escape')
  await expect(page.getByRole('dialog')).toBeHidden()

  // 8. Insights da equipe e consumo do mês
  await nav.getByRole('link', { name: 'AI Copilot' }).click()
  await page.getByRole('button', { name: 'Gerar insights' }).click()
  await expect(page.getByText('Destaques')).toBeVisible(AI_TIMEOUT)
  await expect(page.getByRole('link', { name: 'Ver no relatório' }).first()).toBeVisible()

  await page.goto('/configuracoes/ia')
  const byFeature = page.getByRole('table').first()
  for (const feature of ['Resumo do lead', 'Próxima ação', 'Análise de conversa', 'Sugestão de resposta', 'Preparação de reunião', 'Insights da equipe']) {
    await expect(byFeature.getByRole('row').filter({ hasText: feature })).toBeVisible()
  }
  await expect(page.getByRole('row').filter({ hasText: 'Gabi Gestora' })).toBeVisible()
  await expect(page.getByText(/de 3\.000 créditos/)).toBeVisible()
})
