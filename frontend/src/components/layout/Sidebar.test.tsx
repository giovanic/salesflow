import { screen } from '@testing-library/react'
import { Sidebar } from './Sidebar'
import { buildMe, renderPage } from '@/test/utils'

describe('Sidebar', () => {
  it('mostra só os módulos permitidos pela função', () => {
    renderPage(<Sidebar />, { me: buildMe({}, ['companies.read', 'leads.read']) })

    expect(screen.getByRole('link', { name: /Dashboard/ })).toBeInTheDocument()
    expect(screen.getByRole('link', { name: /Empresas/ })).toBeInTheDocument()
    expect(screen.getByRole('link', { name: /Leads e contatos/ })).toBeInTheDocument()
    expect(screen.getByRole('link', { name: /Configurações/ })).toBeInTheDocument()
    expect(screen.queryByRole('link', { name: /Integrações/ })).not.toBeInTheDocument()
    expect(screen.queryByRole('link', { name: /AI Copilot/ })).not.toBeInTheDocument()
  })
})
