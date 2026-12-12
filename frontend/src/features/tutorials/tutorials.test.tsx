import { screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { matchPath } from 'react-router'
import { navigation, settingsNavigation } from '@/app/navigation'
import { buildMe, renderWithApp } from '@/test/utils'
import { findTutorial, tutorials } from './content'
import { TutorialButton } from './TutorialButton'

const renderAt = (path: string, pattern = path) =>
  renderWithApp([{ path: pattern, element: <TutorialButton /> }], { me: buildMe(), path })

describe('Tutoriais', () => {
  it('o "?" abre o tutorial da tela e navega entre os passos', async () => {
    const user = userEvent.setup()
    const total = findTutorial('/leads')!.steps.length
    renderAt('/leads')

    await user.click(screen.getByRole('button', { name: 'Como usar esta tela' }))
    const dialog = screen.getByRole('dialog', { name: 'Como usar: Leads' })
    expect(dialog).toHaveTextContent(`1/${total}`)
    expect(screen.getByRole('button', { name: 'Anterior' })).toBeDisabled()

    await user.click(screen.getByRole('button', { name: 'Próximo' }))
    expect(dialog).toHaveTextContent(`2/${total}`)
    await user.keyboard('{ArrowLeft}')
    expect(dialog).toHaveTextContent(`1/${total}`)
    await user.keyboard('{ArrowRight}')
    expect(dialog).toHaveTextContent(`2/${total}`)

    for (let step = 2; step < total; step++) await user.click(screen.getByRole('button', { name: 'Próximo' }))
    expect(dialog).toHaveTextContent(`${total}/${total}`)
    expect(screen.queryByRole('button', { name: 'Próximo' })).not.toBeInTheDocument()
    await user.click(screen.getByRole('button', { name: 'Concluir' }))
    await waitFor(() => expect(screen.queryByRole('dialog')).not.toBeInTheDocument())

    await user.click(screen.getByRole('button', { name: 'Como usar esta tela' }))
    expect(screen.getByRole('dialog', { name: 'Como usar: Leads' })).toHaveTextContent(`1/${total}`)
  })

  it('casa as rotas de detalhe', () => {
    expect(findTutorial('/leads/123')?.title).toBe('Ficha do lead')
    expect(findTutorial('/caixa-de-entrada/abc')?.title).toBe('Caixa de entrada')
    expect(findTutorial('/')?.title).toBe('Dashboard')
  })

  it('tela sem tutorial não mostra o "?"', () => {
    renderAt('/qualquer-coisa')
    expect(screen.queryByRole('button', { name: 'Como usar esta tela' })).not.toBeInTheDocument()
  })

  it('toda tela do menu, das configurações e de detalhe tem tutorial com passos', () => {
    const detail = ['/leads/1', '/contatos/1', '/empresas/1', '/campanhas/1', '/cadencias/1', '/dados/importar', '/dados/importacoes/1', '/configuracoes/privacidade/solicitacoes/1']
    const paths = [...navigation, ...settingsNavigation].map((item) => item.to).filter((to) => to !== '/configuracoes')
    for (const path of [...paths, ...detail]) {
      const tutorial = findTutorial(path)
      expect(tutorial, path).toBeDefined()
      expect(tutorial!.steps.length, path).toBeGreaterThanOrEqual(3)
    }
    // Nenhum padrão duplicado nem inalcançável.
    for (const tutorial of tutorials) expect(findTutorial(tutorial.path.replace(/:id\??/, '1'))).toBe(tutorial)
    expect(matchPath('/leads/:id', '/leads/1')).not.toBeNull()
  })
})
