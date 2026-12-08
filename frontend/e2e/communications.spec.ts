import { expect, test, type Page } from '@playwright/test'
import { waitForLink } from './mailpit'

const PASSWORD = 'senha-segura-123'
const unique = () => `${Date.now()}-${Math.random().toString(36).slice(2, 7)}`

async function createOwnerWithOrganization(page: Page, id: string) {
  await page.goto('/cadastro')
  await page.getByLabel('Nome completo').fill('Gabi Gestora')
  await page.getByLabel('E-mail de trabalho').fill(`gestora-${id}@exemplo.com.br`)
  await page.getByLabel('Senha').fill(PASSWORD)
  await page.getByRole('button', { name: 'Criar conta' }).click()
  await page.getByLabel('Nome da empresa').fill(`Comunicações ${id}`)
  await page.getByRole('button', { name: 'Continuar' }).click()
  await page.getByRole('button', { name: 'Pular por agora' }).click()
  await expect(page.getByRole('heading', { name: 'Olá, Gabi' })).toBeVisible()
}

const toast = (page: Page, text: string) => expect(page.getByRole('status').filter({ hasText: text })).toBeVisible()

test('Comunicações: sandbox → cadência → campanha → e-mail → resposta → caixa de entrada → descadastro → bloqueio', async ({ page }) => {
  test.setTimeout(180_000)
  const id = unique()
  const leadEmail = `ana-${id}@cliente.com.br`
  await createOwnerWithOrganization(page, id)
  const nav = page.getByRole('navigation', { name: 'Principal' })

  // 1. Integrações em sandbox: caixa de e-mail (sai pelo Mailpit) e WhatsApp com os modelos de exemplo
  await nav.getByRole('link', { name: 'Integrações' }).click()
  await page.getByRole('button', { name: 'Nova caixa de e-mail' }).click()
  await page.getByLabel('Provedor').selectOption('sandbox')
  await page.getByLabel('Nome', { exact: true }).fill('Caixa comercial')
  await page.getByLabel('E-mail do remetente').fill(`vendas-${id}@exemplo.com.br`)
  await page.getByLabel('Nome do remetente').fill('Gabi Gestora')
  await page.getByRole('button', { name: 'Salvar' }).click()
  await toast(page, 'Caixa conectada')

  await page.getByRole('button', { name: 'Conectar WhatsApp' }).click()
  await page.getByLabel('Nome', { exact: true }).fill('WhatsApp comercial')
  await page.getByRole('button', { name: 'Salvar' }).click()
  await toast(page, 'WhatsApp conectado')
  await page.getByRole('button', { name: 'Sincronizar modelos de WhatsApp comercial' }).click()
  await toast(page, 'Modelos sincronizados')

  // 2. Cadência: e-mail imediato + WhatsApp em 2 dias, janela aberta todos os dias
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

  await page.getByRole('button', { name: 'Adicionar passo depois do 1' }).click()
  await step.getByLabel('Tipo').selectOption('whatsapp')
  await step.getByLabel('Esperar (dias)').fill('2')
  await step.getByLabel('Modelo aprovado').selectOption('retomar_contato')
  await step.getByLabel('Parâmetro {{1}}').fill('Ana')
  await step.getByRole('button', { name: 'Aplicar' }).click()
  await page.getByRole('button', { name: 'Salvar' }).click()
  await toast(page, 'Cadência criada')

  // 3. Lead com contato que tem e-mail
  await nav.getByRole('link', { name: 'Leads' }).click()
  await page.getByRole('button', { name: 'Novo lead' }).click()
  await page.getByLabel('Nome do contato').fill('Ana Alves')
  await page.getByLabel('E-mail').fill(leadEmail)
  await page.getByRole('button', { name: 'Criar lead' }).click()
  await toast(page, 'Lead criado')

  // 4. Campanha com a cadência, iniciada
  await nav.getByRole('link', { name: 'Campanhas' }).click()
  await page.getByRole('button', { name: 'Nova campanha' }).click()
  await page.getByLabel('Nome', { exact: true }).fill(`Evento ${id}`)
  await page.getByLabel('Cadência').selectOption({ label: `Outbound ${id} · Ativa` })
  await page.getByRole('button', { name: 'Salvar' }).click()
  await toast(page, 'Campanha criada')
  await page.getByRole('button', { name: 'Iniciar' }).click()
  await toast(page, 'Campanha iniciada')

  // 5. Leads entram pela seleção em lote da lista
  await page.goto('/leads?view=lista')
  await page.getByRole('checkbox', { name: 'Selecionar Ana Alves' }).check()
  await page.getByRole('button', { name: 'Adicionar à campanha' }).click()
  await page.getByRole('dialog').getByLabel('Campanha', { exact: true }).selectOption({ label: `Evento ${id} · Em andamento` })
  await expect(page.getByText('1 entram')).toBeVisible()
  await page.getByRole('button', { name: 'Adicionar 1 lead' }).click()
  await toast(page, '1 lead adicionado à campanha')

  // 6. O primeiro passo sai na hora: o e-mail chega no Mailpit com o link de descadastro
  const unsubscribeLink = await waitForLink(leadEmail, /https?:\/\/[^/\s]+\/descadastro\/[^\s"'<>)\]]+/, 60_000)

  // 7. Caixa de entrada: a resposta simulada aparece e interrompe a cadência
  await nav.getByRole('link', { name: /Caixa de entrada/ }).click()
  await page.getByRole('link', { name: /Ana Alves/ }).click()
  await expect(page.getByRole('list', { name: 'Mensagens' }).getByText('Uma ideia rápida')).toBeVisible()
  await page.getByRole('button', { name: 'Simular resposta' }).click()
  await toast(page, 'Resposta simulada')
  await expect(page.getByRole('list', { name: 'Mensagens' }).getByText('Tenho interesse, podemos conversar?')).toBeVisible()

  await nav.getByRole('link', { name: 'Campanhas' }).click()
  await page.getByRole('link', { name: `Evento ${id}` }).click()
  const row = page.getByRole('row').filter({ hasText: 'Ana Alves' })
  await expect(row.getByText('Interrompida')).toBeVisible()
  await expect(row.getByText('Respondeu')).toBeVisible()

  // 8. Descadastro pelo link do e-mail: abrir a página não descadastra; o clique sim
  await page.goto(new URL(unsubscribeLink).pathname)
  await expect(page.getByText(/an\*\*\*@cliente\.com\.br/)).toBeVisible()
  await page.getByRole('button', { name: 'Confirmar descadastro' }).click()
  await expect(page.getByText(/não vai mais receber/)).toBeVisible()

  // 9. O lead é excluído e o contato ganha um lead novo: o endereço continua bloqueado na entrada da campanha
  await page.goto('/leads?view=lista')
  await page.getByRole('link', { name: 'Ana Alves' }).click()
  await page.getByRole('button', { name: 'Excluir' }).click()
  await page.getByRole('dialog').getByRole('button', { name: 'Excluir' }).click()
  await toast(page, 'Lead excluído(a)')
  await page.goto('/contatos')
  await page.getByRole('link', { name: 'Ana Alves' }).click()
  await page.getByRole('button', { name: 'Novo lead' }).click()
  await page.getByRole('button', { name: 'Criar lead' }).click()
  await toast(page, 'Lead criado')
  await page.goto('/leads?view=lista')
  await page.getByRole('checkbox', { name: 'Selecionar todos desta página' }).check()
  await page.getByRole('button', { name: 'Adicionar à campanha' }).click()
  await page.getByRole('dialog').getByLabel('Campanha', { exact: true }).selectOption({ label: `Evento ${id} · Em andamento` })
  await expect(page.getByText('0 entram')).toBeVisible()
  await expect(page.getByText(/sem canal permitido/)).toBeVisible()
  await expect(page.getByRole('button', { name: 'Adicionar 0 leads' })).toBeDisabled()
})
