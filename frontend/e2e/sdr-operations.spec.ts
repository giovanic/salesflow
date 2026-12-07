import { expect, test, type Page } from '@playwright/test'
import { waitForLink } from './mailpit'

const PASSWORD = 'senha-segura-123'
const unique = () => `${Date.now()}-${Math.random().toString(36).slice(2, 7)}`

async function signOut(page: Page) {
  await page.getByRole('button', { name: 'Menu da conta' }).click()
  await page.getByRole('menuitem', { name: 'Sair' }).click()
  await expect(page).toHaveURL(/\/entrar/)
}

async function signIn(page: Page, email: string) {
  await page.goto('/entrar')
  await page.getByLabel('E-mail').fill(email)
  await page.getByLabel('Senha').fill(PASSWORD)
  await page.getByRole('button', { name: 'Entrar' }).click()
  await expect(page.getByRole('heading', { name: /^Olá, / })).toBeVisible()
}

async function acceptInvite(page: Page, email: string, name: string) {
  const link = await waitForLink(email, /http:\/\/localhost:5173\/convite\/[\w-]+/)
  await page.goto(link.replace('http://localhost:5173', ''))
  await page.getByRole('button', { name: 'Criar conta e aceitar' }).click()
  await page.getByLabel('Nome completo').fill(name)
  await page.getByLabel('Senha').fill(PASSWORD)
  await page.getByRole('button', { name: 'Criar conta' }).click()
  await page.getByRole('button', { name: 'Aceitar convite' }).click()
  await expect(page.getByRole('heading', { name: `Olá, ${name.split(' ')[0]}` })).toBeVisible()
  await signOut(page)
}

/** Data e hora de alguns minutos atrás no fuso padrão da organização, no formato do campo datetime-local. */
function minutesAgoInSaoPaulo(minutes: number) {
  const parts = Object.fromEntries(
    new Intl.DateTimeFormat('en-US', {
      timeZone: 'America/Sao_Paulo', hourCycle: 'h23', year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit',
    }).formatToParts(new Date(Date.now() - minutes * 60_000)).map((part) => [part.type, part.value]),
  )
  return `${parts.year}-${parts.month}-${parts.day}T${parts.hour}:${parts.minute}`
}

const leadRows = (page: Page) => page.locator('tbody tr')

test('operação SDR: equipe → distribuição automática → reunião → executivo → meta → relatório', async ({ page }) => {
  test.setTimeout(180_000)
  const id = unique()
  const owner = `gestora-${id}@exemplo.com.br`
  const people = [
    { email: `sofia-${id}@exemplo.com.br`, name: 'Sofia SDR', role: 'SDR / BDR' },
    { email: `bruno-${id}@exemplo.com.br`, name: 'Bruno SDR', role: 'SDR / BDR' },
    { email: `edu-${id}@exemplo.com.br`, name: 'Edu Executivo', role: 'Executivo de contas' },
  ]

  // 1. Organização e convites para dois SDRs e um executivo
  await page.goto('/cadastro')
  await page.getByLabel('Nome completo').fill('Gabi Gestora')
  await page.getByLabel('E-mail de trabalho').fill(owner)
  await page.getByLabel('Senha').fill(PASSWORD)
  await page.getByRole('button', { name: 'Criar conta' }).click()
  await page.getByLabel('Nome da empresa').fill(`SDR ${id}`)
  await page.getByRole('button', { name: 'Continuar' }).click()
  for (const person of people) {
    await page.getByLabel('E-mail').fill(person.email)
    await page.getByLabel('Função').selectOption({ label: person.role })
    await page.getByRole('button', { name: 'Enviar convite' }).click()
    await expect(page.getByRole('status').filter({ hasText: `Convite enviado para ${person.email}` })).toBeVisible()
  }
  await page.getByRole('button', { name: 'Concluir' }).click()
  await expect(page.getByRole('heading', { name: 'Olá, Gabi' })).toBeVisible()
  await signOut(page)
  for (const person of people) await acceptInvite(page, person.email, person.name)

  // 2. Equipe com os dois SDRs, padrão e com distribuição automática
  await signIn(page, owner)
  const nav = page.getByRole('navigation', { name: 'Principal' })
  await nav.getByRole('link', { name: 'Equipe SDR' }).click()
  await page.getByRole('button', { name: 'Nova equipe' }).click()
  await page.getByLabel('Nome', { exact: true }).fill('SDR Sul')
  await page.getByLabel('Sofia SDR').check()
  await page.getByLabel('Bruno SDR').check()
  await page.getByLabel(/Equipe padrão/).check()
  await page.getByLabel(/Distribuição automática/).check()
  await page.getByRole('button', { name: 'Salvar' }).click()
  await expect(page.getByText('2 recebendo leads')).toBeVisible()

  // 3. Importação de 4 leads repartidos pela equipe padrão
  await page.goto('/dados/importar?tipo=leads')
  const csv = ['Nome;E-mail', ...[1, 2, 3, 4].map((n) => `Lead ${n} ${id};lead${n}-${id}@exemplo.com.br`)].join('\n')
  await page.getByLabel('Arquivo').setInputFiles({ name: 'leads.csv', mimeType: 'text/csv', buffer: Buffer.from(csv) })
  await page.getByRole('button', { name: 'Enviar e mapear colunas' }).click()
  await page.getByLabel('Base legal dos contatos (LGPD)').selectOption({ label: 'Legítimo interesse' })
  await page.getByLabel('Responsável padrão').selectOption({ label: 'Distribuir automaticamente (equipe padrão)' })
  await page.getByRole('button', { name: 'Pré-visualizar' }).click()
  await page.getByRole('button', { name: 'Importar planilha' }).click()
  await expect(page.getByText('4 linhas processadas.')).toBeVisible({ timeout: 30_000 })

  await page.goto('/leads?view=lista')
  for (const name of ['Sofia SDR', 'Bruno SDR']) {
    await page.getByLabel('Responsável').selectOption({ label: name })
    await expect(leadRows(page)).toHaveCount(2)
  }
  await signOut(page)

  // 4. SDR agenda a reunião (começou há pouco, para já poder ter resultado) com o executivo
  await signIn(page, people[0].email)
  await page.goto('/leads?view=lista')
  await leadRows(page).first().getByRole('link').click()
  await expect(page).toHaveURL(/\/leads\/[\w-]+$/)
  const leadName = await page.getByRole('heading', { level: 1 }).innerText()
  await page.getByRole('button', { name: 'Agendar reunião' }).click()
  await page.getByLabel('Executivo').selectOption({ label: 'Edu Executivo' })
  await page.getByLabel('Data e hora').fill(minutesAgoInSaoPaulo(5))
  await page.getByRole('button', { name: 'Salvar' }).click()
  await expect(page.getByRole('status').filter({ hasText: 'Reunião agendada' })).toBeVisible()
  await signOut(page)

  // 5. Executivo abre o lead pela reunião, sem poder editá-lo, e marca como realizada
  await signIn(page, people[2].email)
  await page.getByRole('navigation', { name: 'Principal' }).getByRole('link', { name: 'Reuniões' }).click()
  await page.getByRole('region', { name: 'Hoje' }).getByRole('link', { name: leadName }).click()
  await expect(page.getByRole('heading', { name: leadName })).toBeVisible()
  await expect(page.getByRole('button', { name: 'Editar' })).toHaveCount(0)
  await page.getByRole('button', { name: 'Realizada' }).click()
  await page.getByLabel('Resultado').fill('Pediu proposta')
  await page.getByRole('button', { name: 'Marcar como realizada' }).click()
  await expect(page.getByRole('status').filter({ hasText: 'Reunião marcada como realizada' })).toBeVisible()
  await signOut(page)

  // 6. Gestora define a meta do mês: 1 reunião realizada para a Sofia
  await signIn(page, owner)
  await page.getByRole('navigation', { name: 'Principal' }).getByRole('link', { name: 'Equipe SDR' }).click()
  await page.getByRole('button', { name: 'Metas' }).click()
  await page.getByRole('button', { name: 'Meta de Reuniões realizadas para Sofia SDR' }).click()
  await page.getByRole('dialog').getByLabel('Meta', { exact: true }).fill('1')
  await page.getByRole('button', { name: 'Salvar' }).click()
  await expect(page.getByRole('status').filter({ hasText: 'Meta salva' })).toBeVisible()

  // 7. Relatório do mês: 1 realizada e a meta da Sofia em 100%
  await page.getByRole('navigation', { name: 'Principal' }).getByRole('link', { name: 'Relatórios' }).click()
  await expect(page.getByRole('link', { name: /Realizadas/ })).toContainText('1')
  const sofia = page.getByRole('row').filter({ hasText: 'Sofia SDR' })
  await expect(sofia.getByText('100%')).toBeVisible()
})
