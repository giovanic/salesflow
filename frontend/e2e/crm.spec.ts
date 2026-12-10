import { expect, test, type Page } from '@playwright/test'

const PASSWORD = 'senha-segura-123'
const unique = () => `${Date.now()}-${Math.random().toString(36).slice(2, 7)}`

async function createOwnerWithOrganization(page: Page, id: string) {
  await page.goto('/cadastro')
  await page.getByLabel('Nome completo').fill('Gabi Gestora')
  await page.getByLabel('E-mail de trabalho').fill(`gestora-${id}@exemplo.com.br`)
  await page.getByLabel('Senha').fill(PASSWORD)
  await page.getByRole('button', { name: 'Criar conta' }).click()
  await page.getByLabel('Nome da empresa').fill(`CRM ${id}`)
  await page.getByRole('button', { name: 'Continuar' }).click()
  await page.getByRole('button', { name: 'Pular por agora' }).click()
  await expect(page.getByRole('heading', { name: 'Olá, Gabi' })).toBeVisible()
}

const column = (page: Page, stage: string) => page.getByRole('region', { name: `Etapa ${stage}` })

test('CRM: empresa → contato → lead no quadro → atividade → descarte → importação → exportação', async ({ page }) => {
  const id = unique()
  await createOwnerWithOrganization(page, id)

  // 1. Empresa com tag
  const nav = page.getByRole('navigation', { name: 'Principal' })
  await nav.getByRole('link', { name: 'Empresas' }).click()
  await page.getByRole('button', { name: 'Nova empresa' }).click()
  await page.getByLabel('Nome', { exact: true }).fill(`Alfa ${id}`)
  await page.getByLabel('Site').fill('www.alfa-e2e.com.br/contato')
  await page.getByLabel('Tags').fill('Enterprise')
  await page.getByLabel('Tags').press('Enter')
  await page.getByRole('button', { name: 'Salvar' }).click()
  await expect(page.getByRole('status').filter({ hasText: 'Empresa criada' })).toBeVisible()
  await page.getByRole('link', { name: `Alfa ${id}` }).click()
  await expect(page.getByText('www.alfa-e2e.com.br/contato')).toBeVisible()

  // 2. Lead criado a partir da empresa, já com um contato novo
  await page.getByRole('button', { name: 'Novo lead' }).click()
  await page.getByLabel('Nome do contato').fill('Carla Compras')
  await page.getByLabel('E-mail').fill(`carla-${id}@alfa.com.br`)
  await page.getByLabel('Valor estimado (R$)').fill('12000')
  await page.getByRole('button', { name: 'Criar lead' }).click()
  await expect(page.getByRole('status').filter({ hasText: 'Lead criado' })).toBeVisible()
  await expect(page.getByRole('link', { name: 'Carla Compras' }).first()).toBeVisible()

  // 3. Quadro: arrastar de "Novo" para "Em contato"
  await nav.getByRole('link', { name: 'Leads' }).click()
  // Tutorial da tela, pelo "?" no topo: percorre até o fim
  await page.getByRole('button', { name: 'Como usar esta tela' }).click()
  const tutorial = page.getByRole('dialog', { name: 'Como usar: Leads' })
  await expect(tutorial.getByText('Para que serve')).toBeVisible()
  while (await tutorial.getByRole('button', { name: 'Próximo' }).isVisible()) await tutorial.getByRole('button', { name: 'Próximo' }).click()
  await tutorial.getByRole('button', { name: 'Concluir' }).click()
  await expect(tutorial).toBeHidden()
  const card = column(page, 'Novo').getByRole('listitem').filter({ hasText: 'Carla Compras' })
  await expect(card).toBeVisible()
  await card.dragTo(column(page, 'Em contato'))
  await expect(column(page, 'Em contato').getByText('Carla Compras')).toBeVisible()
  await expect(column(page, 'Novo').getByText('Carla Compras')).toHaveCount(0)

  // 4. Detalhe: registrar ligação e conferir o histórico
  await column(page, 'Em contato').getByRole('link', { name: 'Carla Compras' }).click()
  await page.getByLabel('Assunto').fill('Primeira ligação')
  await page.getByLabel('Resultado').fill('Atendeu')
  await page.getByRole('button', { name: 'Registrar', exact: true }).click()
  await expect(page.getByText('Primeira ligação')).toBeVisible()
  await page.getByRole('button', { name: /Histórico/ }).click()
  await expect(page.getByText('Mudou de etapa')).toBeVisible()
  await expect(page.getByText(/Novo → Em contato/)).toBeVisible()

  // 5. Descartar exige motivo
  await page.getByLabel('Etapa').selectOption({ label: 'Desqualificado · Descartado' })
  await page.getByLabel('Motivo').fill('Sem orçamento')
  await page.getByRole('button', { name: 'Confirmar' }).click()
  await expect(page.getByText('Motivo do descarte')).toBeVisible()
  await expect(page.getByText('Sem orçamento').first()).toBeVisible()

  // 6. Importação de leads por CSV (separador ";", como o Excel em português)
  await page.goto('/dados/importar?tipo=leads')
  const csv = ['Nome;E-mail;Empresa;Valor', `Davi Dados;davi-${id}@beta.com.br;Beta ${id};R$ 5.000,00`, `Eva Lima;eva-${id}@beta.com.br;Beta ${id};`, ';;;'].join('\n')
  await page.getByLabel('Arquivo').setInputFiles({ name: 'leads.csv', mimeType: 'text/csv', buffer: Buffer.from(csv) })
  await page.getByRole('button', { name: 'Enviar e mapear colunas' }).click()
  await expect(page.getByLabel('Campo para a coluna Nome')).toHaveValue('contact_name')
  await expect(page.getByLabel('Campo para a coluna Empresa')).toHaveValue('company_name')
  await page.getByLabel('Base legal dos contatos (LGPD)').selectOption({ label: 'Legítimo interesse' })
  await page.getByRole('button', { name: 'Pré-visualizar' }).click()
  await expect(page.getByRole('cell', { name: 'Novo', exact: true })).toHaveCount(2)
  await page.getByRole('button', { name: 'Importar planilha' }).click()
  await expect(page.getByText('2 linhas processadas.')).toBeVisible({ timeout: 30_000 })
  await page.getByRole('link', { name: 'Ver leads' }).click()
  await expect(column(page, 'Novo').getByText('Davi Dados')).toBeVisible()

  // 7. Exportação dos leads em andamento (CSV gerado pelo Sidekiq)
  await page.getByRole('button', { name: 'Exportar CSV' }).click()
  await expect(page).toHaveURL(/\/dados\?aba=exportacoes/)
  const downloadLink = page.getByRole('link', { name: 'Baixar' }).first()
  await expect(downloadLink).toBeVisible({ timeout: 30_000 })
  const [download] = await Promise.all([page.waitForEvent('download'), downloadLink.click()])
  const content = await (await download.createReadStream()).toArray()
  const text = Buffer.concat(content).toString('utf8')
  expect(text).toContain('Contato;E-mail;Telefone;Empresa;Etapa')
  expect(text).toContain('Davi Dados')
  expect(text).toContain('Carla Compras')

  // 8. Pipeline configurável
  await page.goto('/configuracoes/pipeline')
  await expect(page.getByRole('heading', { name: 'Etapas do pipeline' })).toBeVisible()
  await expect(page.getByText('Reunião agendada')).toBeVisible()
})
