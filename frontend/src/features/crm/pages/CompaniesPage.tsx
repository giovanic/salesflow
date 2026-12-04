import { useState } from 'react'
import { Link } from 'react-router'
import { Building2, Plus } from 'lucide-react'
import { Alert, Button, Card, EmptyState, PageHeader, PageLoader, Pagination, Table, Td, Th } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { useCompanies, useTags } from '../api'
import { ExportButton } from '../components/ExportButton'
import { ImportButton } from '../components/ImportButton'
import { FilterSelect, SearchInput } from '../components/SearchInput'
import { TagList } from '../components/TagList'
import { CompanyFormDialog } from '../forms/CompanyFormDialog'
import { useSearchText, useUrlFilters } from '../useUrlFilters'

export function CompaniesPage() {
  const { can } = useSession()
  const [filters, setFilter] = useUrlFilters(['q', 'tag_id', 'sort'] as const)
  const [search, setSearch] = useSearchText(filters.q, (value) => setFilter('q', value))
  const q = filters.q
  const query = { q, tag_id: filters.tag_id, sort: filters.sort || 'name', page: filters.page }
  const companies = useCompanies(query)
  const tags = useTags()
  const [creating, setCreating] = useState(false)

  return (
    <div>
      <PageHeader
        title="Empresas"
        description="Contas que sua equipe prospecta."
        actions={<>
          <ImportButton kind="companies" />
          <ExportButton resource="companies" filters={query} />
          {can('companies.manage') && <Button size="sm" onClick={() => setCreating(true)}><Plus className="size-4" aria-hidden="true" />Nova empresa</Button>}
        </>}
      />
      <Card>
        <div className="flex flex-wrap gap-2 border-b border-slate-200 p-3">
          <SearchInput label="Buscar empresas" value={search} onChange={setSearch} placeholder="Nome, domínio ou CNPJ" />
          <FilterSelect label="Filtrar por tag" value={filters.tag_id} onChange={(value) => setFilter('tag_id', value)}
            options={[{ value: '', label: 'Todas as tags' }, ...(tags.data ?? []).map((tag) => ({ value: tag.id, label: tag.name }))]} />
          <FilterSelect label="Ordenar" value={filters.sort || 'name'} onChange={(value) => setFilter('sort', value)}
            options={[{ value: 'name', label: 'Nome (A–Z)' }, { value: 'recent', label: 'Mais recentes' }]} />
        </div>
        {companies.isPending ? (
          <PageLoader />
        ) : companies.isError ? (
          <div className="p-5"><Alert tone="error">Não foi possível carregar as empresas.</Alert></div>
        ) : companies.data.data.length === 0 ? (
          <EmptyState icon={Building2} title={q || filters.tag_id ? 'Nenhuma empresa encontrada' : 'Nenhuma empresa cadastrada'}
            description={q || filters.tag_id ? 'Ajuste a busca ou os filtros.' : 'Cadastre empresas uma a uma ou importe uma planilha.'} />
        ) : (
          <>
            <Table>
              <thead className="bg-slate-50"><tr><Th>Empresa</Th><Th>Local</Th><Th>Segmento</Th><Th className="text-right">Contatos</Th><Th className="text-right">Leads</Th><Th>Tags</Th></tr></thead>
              <tbody className="divide-y divide-slate-100">
                {companies.data.data.map((company) => (
                  <tr key={company.id} className="hover:bg-slate-50">
                    <Td>
                      <Link to={`/empresas/${company.id}`} className="font-medium text-slate-900 hover:text-brand-700">{company.name}</Link>
                      {company.domain && <p className="text-xs text-slate-500">{company.domain}</p>}
                    </Td>
                    <Td>{[company.city, company.state].filter(Boolean).join(' / ') || '—'}</Td>
                    <Td>{company.segment ?? '—'}</Td>
                    <Td className="text-right">{company.contacts_count ?? 0}</Td>
                    <Td className="text-right">{company.leads_count ?? 0}</Td>
                    <Td><TagList tags={company.tags} /></Td>
                  </tr>
                ))}
              </tbody>
            </Table>
            <Pagination meta={companies.data.meta.pagination} noun="empresas" onPage={(page) => setFilter('page', String(page))} />
          </>
        )}
      </Card>
      {creating && <CompanyFormDialog onClose={() => setCreating(false)} />}
    </div>
  )
}
