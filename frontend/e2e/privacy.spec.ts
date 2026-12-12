import { readFile } from 'node:fs/promises'
import { expect, test, type Page } from '@playwright/test'

const unique = () => `${Date.now()}-${Math.random().toString(36).slice(2, 7)}`
const toast = (page: Page, text: string) => expect(page.getByRole('status').filter({ hasText: text })).toBeVisible()

test('LGPD: acesso com relatório → exclusão anonimiza o contato → incidente → retenção', async ({ page }) => {
  test.setTimeout(180_000)
  const id = unique()
  const person = `Titular ${id}`
  const email = `titular-${id}@exemplo.com.br`
  const nav = page.getByRole('navigation', { name: 'Principal' })

  // 1. Entra com a dona da segunda organização dos seeds e cria um contato
  await page.goto('/entrar')
  await page.getByLabel('E-mail').fill('owner@outra.dev')
  await page.getByLabel('Senha').fill('salesflow-dev-123')
  await page.getByRole('button', { name: 'Entrar' }).click()
  await expect(page.getByRole('heading', { name: 'Olá, Otto' })).toBeVisible()

  await nav.getByRole('link', { name: 'Contatos' }).click()
  await page.getByRole('button', { name: 'Novo contato' }).click()
  const dialog = page.getByRole('dialog')
  await dialog.getByLabel('Nome', { exact: true }).fill(person)
  await dialog.getByLabel('E-mail', { exact: true }).fill(email)
  await dialog.getByRole('button', { name: 'Salvar' }).click()
  await page.getByRole('link', { name: person }).click()

  // 2. Pedido de acesso pela ficha: identidade → contatos → relatório com os dados da pessoa
  await page.getByRole('button', { name: 'Solicitação LGPD' }).click()
  await expect(dialog.getByLabel(/^E-mail/)).toHaveValue(email)
  await dialog.getByRole('button', { name: 'Registrar' }).click()
  await page.waitForURL(/\/configuracoes\/privacidade\/solicitacoes\//)
  await expect(page.getByText(/^Vence em \d+ dias$/)).toBeVisible()
  await page.getByRole('button', { name: 'Marcar identidade conferida' }).click()
  await page.getByRole('checkbox', { name: new RegExp(person) }).check()
  await page.getByRole('button', { name: 'Salvar seleção' }).click()
  await toast(page, 'Contatos do titular salvos')
  await page.getByRole('button', { name: 'Gerar relatório' }).click()
  const download = page.waitForEvent('download')
  await page.getByRole('link', { name: 'Baixar dados (JSON)' }).click({ timeout: 30_000 })
  const report = await readFile(await (await download).path(), 'utf8')
  expect(report).toContain(person)
  expect(report).toContain(email)
  await page.getByLabel('Resposta enviada').fill('Relatório enviado por e-mail.')
  await page.getByRole('button', { name: 'Concluir' }).click()
  await toast(page, 'Solicitação concluída')

  // 3. Pedido de exclusão: só anonimiza com o nome digitado
  await nav.getByRole('link', { name: 'Contatos' }).click()
  await page.getByRole('link', { name: person }).click()
  await page.getByRole('button', { name: 'Solicitação LGPD' }).click()
  await dialog.getByLabel('O que a pessoa pediu').selectOption('deletion')
  await dialog.getByRole('button', { name: 'Registrar' }).click()
  await page.getByRole('button', { name: 'Marcar identidade conferida' }).click()
  await page.getByRole('checkbox', { name: new RegExp(person) }).check()
  await page.getByRole('button', { name: 'Salvar seleção' }).click()
  await page.getByRole('button', { name: `Anonimizar ${person}` }).click()
  await expect(dialog.getByRole('button', { name: 'Anonimizar' })).toBeDisabled()
  await dialog.getByRole('textbox').fill(person)
  await dialog.getByRole('button', { name: 'Anonimizar' }).click()
  await expect(page.getByText('Os dados do titular foram anonimizados.')).toBeVisible()

  // 4. A pessoa sumiu dos contatos; a ficha ficou só para consulta
  await nav.getByRole('link', { name: 'Contatos' }).click()
  await expect(page.getByText('Anonimizado', { exact: true }).first()).toBeVisible()
  await expect(page.getByText(email)).toHaveCount(0)
  await page.getByRole('link', { name: /^Titular removido/ }).first().click()
  await expect(page.getByText(/Contato anonimizado em/)).toBeVisible()
  await expect(page.getByRole('button', { name: 'Editar' })).toHaveCount(0)

  // 5. Descadastro preservado sem o endereço
  await page.goto('/configuracoes/privacidade?aba=descadastros')
  await expect(page.getByText('Endereço removido (titular anonimizado)').first()).toBeVisible()

  // 6. Incidente de risco relevante mostra o prazo de comunicação
  await page.getByRole('button', { name: 'Incidentes' }).click()
  await page.getByRole('button', { name: 'Registrar incidente' }).click()
  await dialog.getByLabel('Título').fill('Planilha enviada por engano')
  await dialog.getByLabel('O que aconteceu').fill('Planilha com contatos foi para o destinatário errado.')
  await dialog.getByLabel('Risco aos titulares').selectOption('relevant')
  await dialog.getByRole('button', { name: 'Salvar' }).click()
  await toast(page, 'Incidente registrado')
  await expect(page.getByText(/^Avisar até \d{2}\/\d{2}\/\d{4}$/).first()).toBeVisible()

  // 7. Retenção: a prévia aparece antes de salvar e ligar a anonimização pede aceite
  await page.getByRole('button', { name: 'Retenção' }).click()
  await page.getByLabel('Anonimizar contatos parados').check()
  await expect(page.getByText(/Hoje, 0 contatos seriam anonimizados/)).toBeVisible()
  await expect(page.getByRole('button', { name: 'Salvar' })).toBeDisabled()
  await page.getByLabel(/Entendi e quero anonimizar/).check()
  await page.getByRole('button', { name: 'Salvar' }).click()
  await toast(page, 'Prazos de retenção salvos')

  // Desliga de novo: a organização é dos seeds e o roteiro pode rodar outra vez
  await page.getByLabel('Anonimizar contatos parados').uncheck()
  const saved = page.waitForResponse((response) => response.url().endsWith('/retention_settings') && response.request().method() === 'PUT')
  await page.getByRole('button', { name: 'Salvar' }).click()
  expect((await saved).status()).toBe(200)
  await expect(page.getByText(/Entendi e quero anonimizar/)).toHaveCount(0)
})
