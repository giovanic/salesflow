import { useState, type DragEvent } from 'react'
import { Link } from 'react-router'
import { Kanban, List, Plus } from 'lucide-react'
import { Alert, Badge, Button, Card, ColorBadge, EmptyState, PageHeader, PageLoader, Pagination, Table, Td, Th } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { AddToCampaignDialog } from '@/features/campaigns/AddToCampaignDialog'
import { colorClasses } from '@/lib/colors'
import { cn } from '@/lib/cn'
import { formatCurrency, formatRelative, initials } from '@/lib/format'
import type { Lead, PipelineStage } from '@/lib/types'
import { useActiveMembers, useLeads, usePipelineStages, useTags, type Filters } from '../api'
import { AssignLeadsDialog } from '../components/AssignLeadsDialog'
import { ExportButton } from '../components/ExportButton'
import { ImportButton } from '../components/ImportButton'
import { LostReasonDialog } from '../components/LostReasonDialog'
import { FilterSelect, SearchInput } from '../components/SearchInput'
import { TagList } from '../components/TagList'
import { LeadFormDialog } from '../forms/LeadFormDialog'
import { stageKindLabels } from '../labels'
import { useMoveLead } from '../useMoveLead'
import { useSearchText, useUrlFilters } from '../useUrlFilters'

export function LeadsPage() {
  const { can } = useSession()
  const seesAll = can('leads.read_all')
  const [filters, setFilter] = useUrlFilters(['q', 'owner_id', 'tag_id', 'status', 'pipeline_stage_id', 'view'] as const)
  const [search, setSearch] = useSearchText(filters.q, (value) => setFilter('q', value))
  const view = filters.view === 'lista' ? 'list' : 'board'
  const shared: Filters = { q: filters.q, owner_id: filters.owner_id, tag_id: filters.tag_id }
  const stages = usePipelineStages()
  const tags = useTags()
  const members = useActiveMembers(seesAll)
  const mover = useMoveLead()
  const [creating, setCreating] = useState(false)

  const ownerOptions = [
    { value: '', label: seesAll ? 'Todos os responsáveis' : 'Meus leads' },
    ...(seesAll ? [{ value: 'me', label: 'Meus leads' }, { value: 'none', label: 'Sem responsável' }] : []),
    ...(members.data ?? []).map((member) => ({ value: member.id, label: member.name })),
  ]

  return (
    <div>
      <PageHeader
        title="Leads"
        description={seesAll ? 'Todos os leads da organização, por etapa do pipeline.' : 'Os leads sob sua responsabilidade.'}
        actions={<>
          <ImportButton kind="leads" />
          <ExportButton resource="leads" filters={{ ...shared, ...(view === 'list' ? { status: filters.status, pipeline_stage_id: filters.pipeline_stage_id } : {}) }} />
          {can('leads.manage') && <Button size="sm" onClick={() => setCreating(true)}><Plus className="size-4" aria-hidden="true" />Novo lead</Button>}
        </>}
      />
      <div className="mb-4 flex flex-wrap items-center gap-2">
        <SearchInput label="Buscar leads" value={search} onChange={setSearch} placeholder="Contato, e-mail ou empresa" />
        {seesAll && <FilterSelect label="Responsável" value={filters.owner_id} onChange={(value) => setFilter('owner_id', value)} options={ownerOptions} />}
        <FilterSelect label="Tag" value={filters.tag_id} onChange={(value) => setFilter('tag_id', value)}
          options={[{ value: '', label: 'Todas as tags' }, ...(tags.data ?? []).map((tag) => ({ value: tag.id, label: tag.name }))]} />
        {view === 'list' && (
          <FilterSelect label="Situação" value={filters.status} onChange={(value) => setFilter('status', value)}
            options={[{ value: '', label: 'Todas as situações' }, ...Object.entries(stageKindLabels).map(([value, label]) => ({ value, label }))]} />
        )}
        {view === 'list' && (
          <FilterSelect label="Etapa" value={filters.pipeline_stage_id} onChange={(value) => setFilter('pipeline_stage_id', value)}
            options={[{ value: '', label: 'Todas as etapas' }, ...(stages.data ?? []).map((stage) => ({ value: stage.id, label: stage.name }))]} />
        )}
        <div role="group" aria-label="Visualização" className="ml-auto inline-flex rounded-lg bg-white p-0.5 ring-1 ring-slate-300 ring-inset">
          {([['board', 'Quadro', Kanban], ['list', 'Lista', List]] as const).map(([value, label, Icon]) => (
            <button key={value} type="button" aria-pressed={view === value} onClick={() => setFilter('view', value === 'list' ? 'lista' : '')}
              className={cn('inline-flex items-center gap-1.5 rounded-md px-3 py-1.5 text-sm font-medium', view === value ? 'bg-slate-900 text-white' : 'text-slate-600 hover:text-slate-900')}>
              <Icon className="size-4" aria-hidden="true" />{label}
            </button>
          ))}
        </div>
      </div>

      {stages.isPending ? (
        <PageLoader />
      ) : stages.isError ? (
        <Alert tone="error">Não foi possível carregar o pipeline.</Alert>
      ) : view === 'board' ? (
        <div className="-mx-4 flex gap-3 overflow-x-auto px-4 pb-4 sm:-mx-6 sm:px-6 lg:-mx-8 lg:px-8">
          {stages.data.map((stage) => (
            <BoardColumn key={stage.id} stage={stage} filters={shared} canMove={can('leads.manage')} onDropLead={(lead) => mover.move(lead, stage)} />
          ))}
        </div>
      ) : (
        <LeadList filters={{ ...shared, status: filters.status, pipeline_stage_id: filters.pipeline_stage_id, page: filters.page }} onPage={(page) => setFilter('page', String(page))}
          canAssign={can('leads.assign')} canCampaign={can('campaigns.manage')} />
      )}

      {creating && <LeadFormDialog onClose={() => setCreating(false)} />}
      {mover.pending && (
        <LostReasonDialog stageName={mover.pending.stage.name} loading={mover.saving} error={mover.error}
          onClose={mover.cancel} onConfirm={(reason) => void mover.confirmLost(reason)} />
      )}
    </div>
  )
}

const DRAG_TYPE = 'application/x-salesflow-lead'

function BoardColumn({ stage, filters, canMove, onDropLead }: {
  stage: PipelineStage
  filters: Filters
  canMove: boolean
  onDropLead: (lead: Pick<Lead, 'id' | 'stage'>) => void
}) {
  const [perPage, setPerPage] = useState(30)
  const [over, setOver] = useState(false)
  const leads = useLeads({ ...filters, pipeline_stage_id: stage.id, per_page: perPage, sort: 'stage_changed' })
  const total = leads.data?.meta.pagination.total ?? 0
  const value = (leads.data?.data ?? []).reduce((sum, lead) => sum + (lead.estimated_value ?? 0), 0)

  const onDrop = (event: DragEvent) => {
    event.preventDefault()
    setOver(false)
    const payload = event.dataTransfer.getData(DRAG_TYPE)
    if (payload) onDropLead(JSON.parse(payload))
  }

  return (
    <section
      aria-label={`Etapa ${stage.name}`}
      onDragOver={canMove ? (event) => { event.preventDefault(); setOver(true) } : undefined}
      onDragLeave={() => setOver(false)}
      onDrop={canMove ? onDrop : undefined}
      className={cn('flex w-72 shrink-0 flex-col rounded-xl bg-slate-100/80 ring-1 ring-slate-200', over && 'ring-2 ring-brand-500')}
    >
      <header className="flex items-center gap-2 px-3 pt-3 pb-2">
        <span className={cn('size-2 rounded-full', colorClasses[stage.color].dot)} aria-hidden="true" />
        <h2 className="flex-1 truncate text-sm font-semibold text-slate-800">{stage.name}</h2>
        <span className="text-xs font-medium text-slate-500" title="Leads nesta etapa">{total}</span>
      </header>
      {value > 0 && <p className="px-3 pb-2 text-xs text-slate-500">{formatCurrency(value)}{total > perPage && ' nos visíveis'}</p>}
      <ul className="flex min-h-24 flex-1 flex-col gap-2 overflow-y-auto px-2 pb-2" style={{ maxHeight: '70vh' }}>
        {leads.isPending ? (
          <li className="py-6 text-center text-xs text-slate-400">Carregando…</li>
        ) : (
          leads.data?.data.map((lead) => <LeadCard key={lead.id} lead={lead} draggable={canMove} />)
        )}
        {leads.data && total === 0 && <li className="py-6 text-center text-xs text-slate-400">Nenhum lead</li>}
      </ul>
      {total > perPage && (
        <button type="button" className="mx-2 mb-2 rounded-md py-1.5 text-xs font-medium text-slate-600 hover:bg-white" onClick={() => setPerPage(Math.min(perPage + 50, 100))} disabled={perPage >= 100}>
          {perPage >= 100 ? `Mostrando 100 de ${total} — use a lista para ver todos` : `Carregar mais (${total - perPage})`}
        </button>
      )}
    </section>
  )
}

function LeadCard({ lead, draggable }: { lead: Lead; draggable: boolean }) {
  return (
    <li
      draggable={draggable}
      onDragStart={(event) => {
        event.dataTransfer.setData(DRAG_TYPE, JSON.stringify({ id: lead.id, stage: lead.stage }))
        event.dataTransfer.effectAllowed = 'move'
      }}
      className={cn('rounded-lg bg-white p-3 text-sm shadow-sm ring-1 ring-slate-200', draggable && 'cursor-grab active:cursor-grabbing')}
    >
      <Link to={`/leads/${lead.id}`} className="font-medium text-slate-900 hover:text-brand-700">{lead.contact?.name ?? lead.company?.name}</Link>
      {lead.contact && lead.company && <p className="truncate text-xs text-slate-500">{lead.company.name}</p>}
      <div className="mt-2 flex items-center gap-2 text-xs text-slate-500">
        {lead.estimated_value != null && <span className="font-medium text-slate-700">{formatCurrency(lead.estimated_value)}</span>}
        <span className="ml-auto" title="Última atividade">{lead.last_activity_at ? formatRelative(lead.last_activity_at) : 'sem atividade'}</span>
        {lead.owner && (
          <span className="flex size-6 items-center justify-center rounded-full bg-brand-50 text-[10px] font-semibold text-brand-700" title={lead.owner.name}>
            {initials(lead.owner.name)}
          </span>
        )}
      </div>
      {lead.tags.length > 0 && <div className="mt-2"><TagList tags={lead.tags} /></div>}
    </li>
  )
}

/** Lista paginada. Com `leads.assign`, permite selecionar leads (a página inteira de uma vez) e distribuí-los. */
function LeadList({ filters, onPage, canAssign, canCampaign }: { filters: Filters; onPage: (page: number) => void; canAssign: boolean; canCampaign: boolean }) {
  const selectable = canAssign || canCampaign
  const leads = useLeads({ ...filters, per_page: selectable ? 50 : undefined, sort: 'recent' })
  // id → nome: a seleção atravessa páginas e o diálogo de campanha lista os nomes.
  const [selected, setSelected] = useState<Map<string, string>>(() => new Map())
  const [assigning, setAssigning] = useState(false)
  const [enrolling, setEnrolling] = useState(false)
  if (leads.isPending) return <PageLoader />
  if (leads.isError) return <Alert tone="error">Não foi possível carregar os leads.</Alert>

  const pageLeads = leads.data.data.map((lead) => ({ id: lead.id, name: lead.contact?.name ?? lead.company?.name ?? lead.name }))
  const pageIds = pageLeads.map((lead) => lead.id)
  const allOnPage = pageIds.length > 0 && pageIds.every((id) => selected.has(id))
  const toggle = (id: string, name: string) => setSelected((current) => {
    const next = new Map(current)
    if (next.has(id)) next.delete(id)
    else next.set(id, name)
    return next
  })
  const togglePage = () => setSelected((current) => {
    const next = new Map(current)
    pageLeads.forEach((lead) => (allOnPage ? next.delete(lead.id) : next.set(lead.id, lead.name)))
    return next
  })

  return (
    <Card>
      {selectable && selected.size > 0 && (
        <div className="flex flex-wrap items-center gap-3 border-b border-slate-200 bg-brand-50 px-5 py-2.5 text-sm">
          <span className="font-medium text-brand-900">{selected.size} {selected.size === 1 ? 'lead selecionado' : 'leads selecionados'}</span>
          {canAssign && <Button size="sm" onClick={() => setAssigning(true)}>Distribuir</Button>}
          {canCampaign && <Button size="sm" variant="secondary" onClick={() => setEnrolling(true)}>Adicionar à campanha</Button>}
          <Button size="sm" variant="ghost" onClick={() => setSelected(new Map())}>Limpar seleção</Button>
        </div>
      )}
      {leads.data.data.length === 0 ? (
        <EmptyState icon={Kanban} title="Nenhum lead encontrado" description="Ajuste os filtros, crie um lead ou importe uma planilha." />
      ) : (
        <>
          <Table>
            <thead className="bg-slate-50"><tr>
              {selectable && <Th className="w-10"><input type="checkbox" aria-label="Selecionar todos desta página" checked={allOnPage} onChange={togglePage} /></Th>}
              <Th>Lead</Th><Th>Etapa</Th><Th>Responsável</Th><Th className="text-right">Valor</Th><Th>Última atividade</Th><Th>Tags</Th>
            </tr></thead>
            <tbody className="divide-y divide-slate-100">
              {leads.data.data.map((lead) => (
                <tr key={lead.id} className={cn('hover:bg-slate-50', selected.has(lead.id) && 'bg-brand-50/40')}>
                  {selectable && (
                    <Td><input type="checkbox" aria-label={`Selecionar ${lead.name}`} checked={selected.has(lead.id)} onChange={() => toggle(lead.id, lead.contact?.name ?? lead.company?.name ?? lead.name)} /></Td>
                  )}
                  <Td>
                    <Link to={`/leads/${lead.id}`} className="font-medium text-slate-900 hover:text-brand-700">{lead.contact?.name ?? lead.company?.name}</Link>
                    {lead.contact && lead.company && <p className="text-xs text-slate-500">{lead.company.name}</p>}
                  </Td>
                  <Td><ColorBadge color={lead.stage.color}>{lead.stage.name}</ColorBadge></Td>
                  <Td>{lead.owner?.name ?? <Badge tone="warning">Sem responsável</Badge>}</Td>
                  <Td className="text-right">{formatCurrency(lead.estimated_value)}</Td>
                  <Td>{lead.last_activity_at ? formatRelative(lead.last_activity_at) : '—'}</Td>
                  <Td><TagList tags={lead.tags} /></Td>
                </tr>
              ))}
            </tbody>
          </Table>
          <Pagination meta={leads.data.meta.pagination} noun="leads" onPage={onPage} />
        </>
      )}
      {assigning && <AssignLeadsDialog leadIds={[...selected.keys()]} onClose={() => setAssigning(false)} onDone={() => setSelected(new Map())} />}
      {enrolling && (
        <AddToCampaignDialog leads={[...selected].map(([id, name]) => ({ id, name }))} onClose={() => setEnrolling(false)} onDone={() => setSelected(new Map())} />
      )}
    </Card>
  )
}
