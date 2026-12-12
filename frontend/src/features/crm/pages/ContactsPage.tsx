import { useState } from 'react'
import { Link } from 'react-router'
import { Contact as ContactIcon, Plus } from 'lucide-react'
import { Alert, Badge, Button, Card, EmptyState, PageHeader, PageLoader, Pagination, Table, Td, Th } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { useContacts, useTags } from '../api'
import { ExportButton } from '../components/ExportButton'
import { ImportButton } from '../components/ImportButton'
import { FilterSelect, SearchInput } from '../components/SearchInput'
import { TagList } from '../components/TagList'
import { ContactFormDialog } from '../forms/ContactFormDialog'
import { legalBasisLabels, legalBasisOptions } from '../labels'
import { useSearchText, useUrlFilters } from '../useUrlFilters'

export function ContactsPage() {
  const { can } = useSession()
  const [filters, setFilter] = useUrlFilters(['q', 'tag_id', 'legal_basis', 'sort'] as const)
  const [search, setSearch] = useSearchText(filters.q, (value) => setFilter('q', value))
  const query = { q: filters.q, tag_id: filters.tag_id, legal_basis: filters.legal_basis, sort: filters.sort || 'name', page: filters.page }
  const contacts = useContacts(query)
  const tags = useTags()
  const [creating, setCreating] = useState(false)
  const filtered = Boolean(filters.q || filters.tag_id || filters.legal_basis)

  return (
    <div>
      <PageHeader
        title="Contatos"
        description="Pessoas das empresas prospectadas, com a base legal de cada uma (LGPD)."
        actions={<>
          <ImportButton kind="contacts" />
          <ExportButton resource="contacts" filters={query} />
          {can('contacts.manage') && <Button size="sm" onClick={() => setCreating(true)}><Plus className="size-4" aria-hidden="true" />Novo contato</Button>}
        </>}
      />
      <Card>
        <div className="flex flex-wrap gap-2 border-b border-slate-200 p-3">
          <SearchInput label="Buscar contatos" value={search} onChange={setSearch} placeholder="Nome, e-mail ou telefone" />
          <FilterSelect label="Filtrar por tag" value={filters.tag_id} onChange={(value) => setFilter('tag_id', value)}
            options={[{ value: '', label: 'Todas as tags' }, ...(tags.data ?? []).map((tag) => ({ value: tag.id, label: tag.name }))]} />
          <FilterSelect label="Filtrar por base legal" value={filters.legal_basis} onChange={(value) => setFilter('legal_basis', value)}
            options={[{ value: '', label: 'Todas as bases legais' }, ...legalBasisOptions]} />
        </div>
        {contacts.isPending ? (
          <PageLoader />
        ) : contacts.isError ? (
          <div className="p-5"><Alert tone="error">Não foi possível carregar os contatos.</Alert></div>
        ) : contacts.data.data.length === 0 ? (
          <EmptyState icon={ContactIcon} title={filtered ? 'Nenhum contato encontrado' : 'Nenhum contato cadastrado'}
            description={filtered ? 'Ajuste a busca ou os filtros.' : 'Cadastre contatos ou importe uma planilha.'} />
        ) : (
          <>
            <Table>
              <thead className="bg-slate-50"><tr><Th>Nome</Th><Th>Empresa</Th><Th>Telefone</Th><Th>Base legal</Th><Th className="text-right">Leads</Th><Th>Tags</Th></tr></thead>
              <tbody className="divide-y divide-slate-100">
                {contacts.data.data.map((contact) => (
                  <tr key={contact.id} className="hover:bg-slate-50">
                    <Td>
                      <Link to={`/contatos/${contact.id}`} className="font-medium text-slate-900 hover:text-brand-700">{contact.name}</Link>
                      {contact.anonymized_at && <> <Badge>Anonimizado</Badge></>}
                      <p className="text-xs text-slate-500">{[contact.job_title, contact.email].filter(Boolean).join(' · ')}</p>
                    </Td>
                    <Td>{contact.company ? <Link to={`/empresas/${contact.company.id}`} className="hover:text-brand-700">{contact.company.name}</Link> : '—'}</Td>
                    <Td>{contact.phone ?? '—'}</Td>
                    <Td className="text-xs">{legalBasisLabels[contact.legal_basis]}</Td>
                    <Td className="text-right">{contact.leads_count ?? 0}</Td>
                    <Td><TagList tags={contact.tags} /></Td>
                  </tr>
                ))}
              </tbody>
            </Table>
            <Pagination meta={contacts.data.meta.pagination} noun="contatos" onPage={(page) => setFilter('page', String(page))} />
          </>
        )}
      </Card>
      {creating && <ContactFormDialog onClose={() => setCreating(false)} />}
    </div>
  )
}
