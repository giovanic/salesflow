import { expect, test, type Page } from '@playwright/test'
import { waitForLink } from './mailpit'

const PASSWORD = 'senha-segura-123'
const unique = () => `${Date.now()}-${Math.random().toString(36).slice(2, 7)}`

async function signUp(page: Page, name: string, email: string) {
  await page.goto('/cadastro')
  await page.getByLabel('Nome completo').fill(name)
  await page.getByLabel('E-mail de trabalho').fill(email)
  await page.getByLabel('Senha').fill(PASSWORD)
  await page.getByRole('button', { name: 'Criar conta' }).click()
}

async function signOut(page: Page) {
  await page.getByRole('button', { name: 'Menu da conta' }).click()
  await page.getByRole('menuitem', { name: 'Sair' }).click()
  await expect(page).toHaveURL(/\/entrar/)
}

test('cadastro → organização → convite → aceite → isolamento entre organizações', async ({ page }) => {
  const id = unique()
  const ownerEmail = `dona-${id}@exemplo.com.br`
  const sdrEmail = `sdr-${id}@exemplo.com.br`
  const orgName = `Acme ${id}`

  // 1. Cadastro e onboarding (passo 1: organização)
  await signUp(page, 'Dona Acme', ownerEmail)
  await expect(page).toHaveURL(/\/onboarding$/)
  await page.getByLabel('Nome da empresa').fill(orgName)
  await page.getByLabel('Segmento').selectOption('software')
  await page.getByLabel('Tamanho').selectOption('11-50')
  await page.getByRole('button', { name: 'Continuar' }).click()

  // 2. Onboarding passo 2: convidar SDR
  await expect(page.getByRole('heading', { name: 'Convide sua equipe' })).toBeVisible()
  await page.getByLabel('E-mail').fill(sdrEmail)
  await page.getByLabel('Função').selectOption({ label: 'SDR / BDR' })
  await page.getByRole('button', { name: 'Enviar convite' }).click()
  await expect(page.getByRole('status').filter({ hasText: `Convite enviado para ${sdrEmail}` })).toBeVisible()
  await page.getByRole('button', { name: 'Concluir' }).click()

  // 3. Dashboard com a organização ativa e o convite contado
  await expect(page.getByRole('heading', { name: 'Olá, Dona' })).toBeVisible()
  await expect(page.getByRole('button', { name: 'Trocar organização' })).toContainText(orgName)
  await page.getByRole('link', { name: /Membros e convites|Membros/ }).first().click()
  await expect(page.getByRole('cell', { name: sdrEmail })).toBeVisible()

  // 4. Link do convite chega por e-mail (Sidekiq + Mailpit)
  const inviteLink = await waitForLink(sdrEmail, /http:\/\/localhost:5173\/convite\/[\w-]+/)
  await signOut(page)

  // 5. SDR cria a conta pelo convite e entra na organização como SDR
  await page.goto(inviteLink.replace('http://localhost:5173', ''))
  await expect(page.getByRole('heading', { name: `Convite para ${orgName}` })).toBeVisible()
  await page.getByRole('button', { name: 'Criar conta e aceitar' }).click()
  await expect(page.getByLabel('E-mail de trabalho')).toHaveValue(sdrEmail)
  await page.getByLabel('Nome completo').fill('Sofia SDR')
  await page.getByLabel('Senha').fill(PASSWORD)
  await page.getByRole('button', { name: 'Criar conta' }).click()
  await page.getByRole('button', { name: 'Aceitar convite' }).click()
  await expect(page.getByRole('heading', { name: 'Olá, Sofia' })).toBeVisible()

  // 6. Permissões: SDR não vê Integrações nem Auditoria, e não convida
  await expect(page.getByRole('link', { name: /Integrações/ })).toHaveCount(0)
  await page.goto('/configuracoes/auditoria')
  await expect(page.getByText('Acesso restrito')).toBeVisible()
  await page.goto('/configuracoes/membros')
  await expect(page.getByRole('cell', { name: /Dona Acme/ })).toBeVisible()
  await expect(page.getByRole('button', { name: 'Convidar' })).toHaveCount(0)
  await signOut(page)

  // 7. Isolamento: alguém de outra organização não vê nada da Acme
  const outsiderEmail = `fora-${id}@exemplo.com.br`
  await signUp(page, 'Pessoa de Fora', outsiderEmail)
  await page.getByLabel('Nome da empresa').fill(`Outra ${id}`)
  await page.getByRole('button', { name: 'Continuar' }).click()
  await page.getByRole('button', { name: 'Pular por agora' }).click()
  await page.goto('/configuracoes/membros')
  await expect(page.getByRole('cell', { name: outsiderEmail })).toBeVisible()
  await expect(page.getByText(ownerEmail)).toHaveCount(0)
  await expect(page.getByText(sdrEmail)).toHaveCount(0)
})

test('rotas internas exigem login', async ({ page }) => {
  await page.goto('/configuracoes/membros')
  await expect(page).toHaveURL(/\/entrar\?next=%2Fconfiguracoes%2Fmembros/)
})
