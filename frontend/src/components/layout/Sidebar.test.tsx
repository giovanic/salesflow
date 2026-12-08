import { screen } from '@testing-library/react'
import { Sidebar } from './Sidebar'
import { buildMe, renderPage } from '@/test/utils'

describe('Sidebar', () => {
  it('mostra só os módulos permitidos pela função', () => {
    renderPage(<Sidebar />, { me: buildMe({}, ['companies.read', 'leads.read']) })

    expect(screen.getByRole('link', { name: /Dashboard/ })).toBeInTheDocument()
    expect(screen.getByRole('link', { name: /Empresas/ })).toBeInTheDocument()
    expect(screen.getByRole('link', { name: /^Leads/ })).toBeInTheDocument()
    expect(screen.queryByRole('link', { name: /Contatos/ })).not.toBeInTheDocument()
    expect(screen.queryByRole('link', { name: /Importar e exportar/ })).not.toBeInTheDocument()
    expect(screen.getByRole('link', { name: /Configurações/ })).toBeInTheDocument()
    expect(screen.queryByRole('link', { name: /Integrações/ })).not.toBeInTheDocument()
    expect(screen.queryByRole('link', { name: /AI Copilot/ })).not.toBeInTheDocument()
  })

  it('mostra Leads com qualquer uma das permissões de leitura e a área de dados com importar ou exportar', () => {
    renderPage(<Sidebar />, { me: buildMe({}, ['leads.read_all', 'data.export']) })

    expect(screen.getByRole('link', { name: /^Leads/ })).toBeInTheDocument()
    expect(screen.getByRole('link', { name: /Importar e exportar/ })).toBeInTheDocument()
    expect(screen.queryByRole('link', { name: /Empresas/ })).not.toBeInTheDocument()
  })

  it('mostra o número de conversas não lidas na caixa de entrada', () => {
    renderPage(<Sidebar />, { me: buildMe({ inbox_unread: 4 }, ['inbox.read']) })

    expect(screen.getByRole('link', { name: /^Caixa de entrada\s*4 conversas não lidas$/ })).toBeInTheDocument()
  })

})
