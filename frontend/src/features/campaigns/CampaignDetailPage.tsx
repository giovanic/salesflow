import { useState } from 'react'
import { Link, useParams } from 'react-router'
import { Users } from 'lucide-react'
import { Alert, Badge, Button, Card, CardHeader, Dialog, EmptyState, PageHeader, PageLoader, Pagination, SelectField, Table, Td, Th } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { stepKinds } from '@/features/cadences/labels'
import { ApiError } from '@/lib/api'
import { formatDate, formatDateTime } from '@/lib/format'
import type { Campaign, CampaignStats, CampaignStatus } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useCampaign, useCampaignStats, useChangeCampaignStatus, useEnrollments } from './api'
import { CampaignFormDialog } from './CampaignFormDialog'
import { EnrollmentActions } from './EnrollmentActions'
import { campaignStatuses, enrollmentStatuses, formatRate, stopReasons } from './labels'

const errorMessage = (error: unknown) => (error instanceof ApiError ? error.message : 'Erro inesperado. Tente novamente.')

export function CampaignDetailPage() {
  const { id = '' } = useParams()
  const campaign = useCampaign(id)
  const stats = useCampaignStats(id)
  const [editing, setEditing] = useState(false)

  if (campaign.isPending) return <PageLoader />
  if (campaign.isError) return <Alert tone="error">Campanha não encontrada.</Alert>
  const c = campaign.data
  const status = campaignStatuses[c.status]

  return (
    <div className="space-y-6">
      <PageHeader
        title={c.name}
        description={<><Link to="/campanhas" className="hover:underline">← Campanhas</Link>
          {' · '}Cadência <Link to={`/cadencias/${c.cadence.id}`} className="hover:underline">{c.cadence.name}</Link></>}
        actions={<CampaignActions campaign={c} onEdit={() => setEditing(true)} />}
      />
      <div className="flex flex-wrap items-center gap-2 text-sm text-slate-600">
        <Badge tone={status.tone}>{status.label}</Badge>
        {c.started_at && <span>Iniciada em {formatDate(c.started_at)}</span>}
        {c.finished_at && <span>· encerrada em {formatDate(c.finished_at)}</span>}
        {c.description && <span>· {c.description}</span>}
      </div>
      {stats.data && <StatsCards stats={stats.data} />}
      <EnrollmentsCard campaignId={c.id} draft={c.status === 'draft'} />
      {editing && <CampaignFormDialog campaign={c} onClose={() => setEditing(false)} />}
    </div>
  )
}

function CampaignActions({ campaign, onEdit }: { campaign: Campaign; onEdit: () => void }) {
  const { can } = useSession()
  const change = useChangeCampaignStatus()
  const [finishing, setFinishing] = useState(false)
  if (!can('campaigns.manage')) return null

  const run = async (status: CampaignStatus, success: string) => {
    try {
      await change.mutateAsync({ id: campaign.id, status })
      toast.success(success)
      setFinishing(false)
    } catch (err) {
      toast.error(errorMessage(err))
    }
  }

  return (
    <>
      {campaign.status !== 'finished' && <Button variant="secondary" onClick={onEdit}>Editar</Button>}
      {campaign.status === 'draft' && <Button loading={change.isPending} onClick={() => run('running', 'Campanha iniciada')}>Iniciar</Button>}
      {campaign.status === 'running' && <Button variant="secondary" loading={change.isPending} onClick={() => run('paused', 'Campanha pausada')}>Pausar</Button>}
      {campaign.status === 'paused' && <Button loading={change.isPending} onClick={() => run('running', 'Campanha retomada')}>Retomar</Button>}
      {campaign.status !== 'finished' && <Button variant="danger" onClick={() => setFinishing(true)}>Encerrar</Button>}
      {finishing && (
        <Dialog open onClose={() => setFinishing(false)} title={`Encerrar ${campaign.name}?`}
          footer={<><Button variant="secondary" onClick={() => setFinishing(false)}>Cancelar</Button>
            <Button variant="danger" loading={change.isPending} onClick={() => run('finished', 'Campanha encerrada')}>Encerrar campanha</Button></>}>
          <p className="text-sm text-slate-600">Todas as cadências em andamento param e a campanha não recebe mais leads. Os resultados continuam disponíveis.</p>
        </Dialog>
      )}
    </>
  )
}

function Tile({ label, value, detail }: { label: string; value: string | number; detail?: string }) {
  return (
    <div className="rounded-xl bg-white p-5 shadow-sm ring-1 ring-slate-200">
      <p className="text-sm text-slate-500">{label}</p>
      <p className="mt-2 text-3xl font-semibold tabular-nums text-slate-900">{value}</p>
      {detail && <p className="mt-1 text-xs text-slate-500">{detail}</p>}
    </div>
  )
}

function StatsCards({ stats }: { stats: CampaignStats }) {
  const reasons = Object.entries(stats.stop_reasons) as Array<[keyof typeof stopReasons, number]>
  return (
    <>
      <div className="grid gap-4 sm:grid-cols-3 lg:grid-cols-6">
        <Tile label="Inscritos" value={stats.enrolled} />
        <Tile label="Contatados" value={stats.contacted} />
        <Tile label="Taxa de resposta" value={formatRate(stats.reply_rate)} detail={`${stats.replied} responderam`} />
        <Tile label="Reuniões" value={stats.meetings_booked} />
        <Tile label="Convertidos" value={stats.converted} />
        <Tile label="Descadastros" value={stats.opted_out} />
      </div>
      <div className="grid gap-6 lg:grid-cols-2">
        <Card>
          <CardHeader title="Mensagens" />
          <Table>
            <thead className="bg-slate-50"><tr><Th>Canal</Th><Th className="text-right">Enviadas</Th><Th className="text-right">Entregues</Th><Th className="text-right">Falhas</Th><Th className="text-right">Bounces</Th></tr></thead>
            <tbody className="divide-y divide-slate-100">
              {(['email', 'whatsapp'] as const).map((channel) => (
                <tr key={channel}>
                  <Td>{stepKinds[channel].label}</Td>
                  <Td className="text-right tabular-nums">{stats.messages[channel].sent}</Td>
                  <Td className="text-right tabular-nums">{stats.messages[channel].delivered}</Td>
                  <Td className="text-right tabular-nums">{stats.messages[channel].failed}</Td>
                  <Td className="text-right tabular-nums">{stats.messages[channel].bounced}</Td>
                </tr>
              ))}
            </tbody>
          </Table>
        </Card>
        <Card>
          <CardHeader title="Interrupções" />
          {reasons.length === 0 ? <p className="px-5 py-4 text-sm text-slate-500">Nenhuma cadência interrompida.</p> : (
            <ul className="divide-y divide-slate-100 text-sm">
              {reasons.map(([reason, count]) => (
                <li key={reason} className="flex justify-between px-5 py-2.5"><span className="text-slate-700">{stopReasons[reason] ?? reason}:</span><span className="tabular-nums">{count}</span></li>
              ))}
            </ul>
          )}
        </Card>
      </div>
    </>
  )
}

function EnrollmentsCard({ campaignId, draft }: { campaignId: string; draft: boolean }) {
  const [status, setStatus] = useState('')
  const [page, setPage] = useState(1)
  const enrollments = useEnrollments({ campaign_id: campaignId, status, page, per_page: 50 })

  return (
    <Card>
      <CardHeader title="Leads da campanha" actions={
        <div className="w-48">
          <SelectField label="Situação" placeholder="Todas" value={status} onChange={(event) => { setStatus(event.target.value); setPage(1) }}
            options={Object.entries(enrollmentStatuses).map(([value, item]) => ({ value, label: item.label }))} />
        </div>
      } />
      {enrollments.isPending ? <PageLoader /> : enrollments.isError ? (
        <div className="p-5"><Alert tone="error">Não foi possível carregar as inscrições.</Alert></div>
      ) : enrollments.data.data.length === 0 ? (
        <EmptyState icon={Users} title="Nenhum lead aqui" description="Adicione leads pela lista de leads (seleção em lote) ou pela ficha do lead." />
      ) : (
        <>
          <Table>
            <thead className="bg-slate-50"><tr><Th>Lead</Th><Th>Situação</Th><Th>Próximo passo</Th><Th>Entrou em</Th><Th><span className="sr-only">Ações</span></Th></tr></thead>
            <tbody className="divide-y divide-slate-100">
              {enrollments.data.data.map((enrollment) => {
                const item = enrollmentStatuses[enrollment.status]
                const step = enrollment.next_step
                return (
                  <tr key={enrollment.id}>
                    <Td><Link to={`/leads/${enrollment.lead.id}`} className="font-medium text-slate-900 hover:text-brand-700">{enrollment.lead.name}</Link></Td>
                    <Td>
                      <Badge tone={item.tone}>{item.label}</Badge>
                      {enrollment.stop_reason && <span className="ml-2 text-xs text-slate-500">{stopReasons[enrollment.stop_reason]}</span>}
                    </Td>
                    <Td className="text-slate-600">
                      {step ? `${step.position}. ${stepKinds[step.kind].label}` : '—'}
                      {step && <span className="block text-xs text-slate-500">{enrollment.next_run_at ? formatDateTime(enrollment.next_run_at) : draft ? 'quando a campanha iniciar' : 'aguardando tarefa'}</span>}
                    </Td>
                    <Td className="text-slate-500">{formatDate(enrollment.created_at)}</Td>
                    <Td className="text-right"><EnrollmentActions enrollment={enrollment} /></Td>
                  </tr>
                )
              })}
            </tbody>
          </Table>
          <Pagination meta={enrollments.data.meta.pagination} noun="leads" onPage={setPage} />
        </>
      )}
    </Card>
  )
}
