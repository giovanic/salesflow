import { Link, useSearchParams } from 'react-router'
import { Download, FileSpreadsheet, Upload } from 'lucide-react'
import { Alert, Badge, Card, EmptyState, PageHeader, PageLoader, Pagination, Table, Tabs, Td, Th } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { useExports, useImports } from '@/features/crm/api'
import { importKindLabels } from '@/features/crm/labels'
import { formatDateTime } from '@/lib/format'
import { exportStatus, importStatus } from './labels'

type Tab = 'importacoes' | 'exportacoes'

export function DataPage() {
  const { can } = useSession()
  const [params, setParams] = useSearchParams()
  const available: Tab[] = [...(can('leads.import') ? ['importacoes' as const] : []), ...(can('data.export') ? ['exportacoes' as const] : [])]
  const requested = params.get('aba') as Tab | null
  const tab = requested && available.includes(requested) ? requested : available[0]
  const page = Number(params.get('page') ?? 1)
  const setTab = (value: Tab) => setParams({ aba: value }, { replace: true })
  const setPage = (value: number) => setParams({ aba: tab, page: String(value) }, { replace: true })

  return (
    <div>
      <PageHeader
        title="Importar e exportar"
        description="Planilhas CSV ou XLSX de empresas, contatos e leads. Exportações ficam disponíveis por 24 horas."
        actions={can('leads.import') && (
          <Link to="/dados/importar" className="inline-flex h-8 items-center gap-1.5 rounded-lg bg-brand-600 px-3 text-sm font-medium text-white hover:bg-brand-700">
            <Upload className="size-4" aria-hidden="true" />Nova importação
          </Link>
        )}
      />
      <Card>
        <Tabs label="Tipo" value={tab} onChange={setTab}
          items={available.map((value) => ({ value, label: value === 'importacoes' ? 'Importações' : 'Exportações' }))} />
        {tab === 'importacoes' ? <ImportList page={page} onPage={setPage} /> : <ExportList page={page} onPage={setPage} />}
      </Card>
    </div>
  )
}

function ImportList({ page, onPage }: { page: number; onPage: (page: number) => void }) {
  const imports = useImports(page)
  if (imports.isPending) return <PageLoader />
  if (imports.isError) return <div className="p-5"><Alert tone="error">Não foi possível carregar as importações.</Alert></div>
  if (imports.data.data.length === 0) {
    return <EmptyState icon={FileSpreadsheet} title="Nenhuma importação ainda" description="Traga sua base de empresas, contatos ou leads de uma planilha." />
  }
  return (
    <>
      <Table>
        <thead className="bg-slate-50"><tr><Th>Arquivo</Th><Th>Tipo</Th><Th>Situação</Th><Th>Resultado</Th><Th>Por</Th><Th>Quando</Th></tr></thead>
        <tbody className="divide-y divide-slate-100">
          {imports.data.data.map((item) => (
            <tr key={item.id} className="hover:bg-slate-50">
              <Td><Link to={`/dados/importacoes/${item.id}`} className="font-medium text-slate-900 hover:text-brand-700">{item.filename}</Link></Td>
              <Td>{importKindLabels[item.kind]}</Td>
              <Td><Badge tone={importStatus[item.status].tone}>{importStatus[item.status].label}</Badge></Td>
              <Td className="text-xs text-slate-500">
                {item.status === 'completed' || item.status === 'processing'
                  ? `${item.created_count} novos · ${item.updated_count} atualizados · ${item.skipped_count} ignorados · ${item.failed_count} com erro`
                  : '—'}
              </Td>
              <Td>{item.user?.name ?? '—'}</Td>
              <Td>{formatDateTime(item.created_at)}</Td>
            </tr>
          ))}
        </tbody>
      </Table>
      <Pagination meta={imports.data.meta.pagination} noun="importações" onPage={onPage} />
    </>
  )
}

function ExportList({ page, onPage }: { page: number; onPage: (page: number) => void }) {
  const exports = useExports(page)
  if (exports.isPending) return <PageLoader />
  if (exports.isError) return <div className="p-5"><Alert tone="error">Não foi possível carregar as exportações.</Alert></div>
  if (exports.data.data.length === 0) {
    return <EmptyState icon={Download} title="Nenhuma exportação" description="Use “Exportar CSV” nas listas de empresas, contatos ou leads." />
  }
  return (
    <>
      <Table>
        <thead className="bg-slate-50"><tr><Th>Dados</Th><Th>Situação</Th><Th className="text-right">Linhas</Th><Th>Pedida em</Th><Th>Disponível até</Th><Th className="text-right">Arquivo</Th></tr></thead>
        <tbody className="divide-y divide-slate-100">
          {exports.data.data.map((item) => (
            <tr key={item.id}>
              <Td>
                {importKindLabels[item.resource]}
                {Object.keys(item.filters).length > 0 && <p className="text-xs text-slate-500">com filtros</p>}
              </Td>
              <Td><Badge tone={exportStatus[item.status].tone}>{exportStatus[item.status].label}</Badge></Td>
              <Td className="text-right">{item.row_count ?? '—'}</Td>
              <Td>{formatDateTime(item.created_at)}</Td>
              <Td>{item.expires_at ? formatDateTime(item.expires_at) : '—'}</Td>
              <Td className="text-right">
                {item.downloadable ? (
                  <a href={`/api/v1/data_exports/${item.id}/download`} className="inline-flex items-center gap-1 font-medium text-brand-700 hover:underline">
                    <Download className="size-4" aria-hidden="true" />Baixar
                  </a>
                ) : item.status === 'completed' ? <span className="text-xs text-slate-400">Expirada</span> : '—'}
              </Td>
            </tr>
          ))}
        </tbody>
      </Table>
      <Pagination meta={exports.data.meta.pagination} noun="exportações" onPage={onPage} />
    </>
  )
}
