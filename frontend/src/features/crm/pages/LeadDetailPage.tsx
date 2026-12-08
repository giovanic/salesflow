import { useState } from 'react'
import { Link, useParams } from 'react-router'
import { Alert, Button, Card, CardHeader, ColorBadge, PageHeader, PageLoader, SelectField } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { LeadCadenceCard } from '@/features/campaigns/LeadCadenceCard'
import { LeadConversationsCard } from '@/features/campaigns/LeadConversationsCard'
import { LeadCopilotCard } from '@/features/ai/LeadCopilotCard'
import { LogCallDialog } from '@/features/campaigns/LogCallDialog'
import { LeadMeetingsCard } from '@/features/meetings/LeadMeetingsCard'
import { ApiError } from '@/lib/api'
import { formatCurrency, formatDate, formatRelative } from '@/lib/format'
import { toast } from '@/stores/toast'
import { useActiveMembers, useLead, usePipelineStages, useSaveLead } from '../api'
import { DeleteRecordButton } from '../components/DeleteRecordButton'
import { DetailField } from '../components/DetailField'
import { LostReasonDialog } from '../components/LostReasonDialog'
import { RecordTimeline } from '../components/RecordTimeline'
import { TagList } from '../components/TagList'
import { LeadEditDialog } from '../forms/LeadEditDialog'
import { stageKindLabels } from '../labels'
import { useMoveLead } from '../useMoveLead'

export function LeadDetailPage() {
  const { id = '' } = useParams()
  const { can } = useSession()
  const lead = useLead(id)
  const stages = usePipelineStages()
  const members = useActiveMembers(can('leads.assign'))
  const save = useSaveLead()
  const mover = useMoveLead()
  const [editing, setEditing] = useState(false)
  const [calling, setCalling] = useState(false)

  if (lead.isPending) return <PageLoader />
  if (lead.isError) return <Alert tone="error">Lead não encontrado ou fora da sua carteira.</Alert>
  const l = lead.data
  // Executivo vê o lead pela reunião, mas não o edita (`can_edit` vem da API).
  const editable = l.can_edit !== false
  const manage = can('leads.manage') && editable
  const canAssign = can('leads.assign') && editable

  const assign = async (ownerId: string) => {
    try {
      await save.mutateAsync({ id: l.id, owner_id: ownerId || null })
      toast.success('Responsável atualizado')
    } catch (err) {
      toast.error(err instanceof ApiError ? err.message : 'Erro inesperado.')
    }
  }

  return (
    <div className="space-y-6">
      <PageHeader
        title={l.contact?.name ?? l.company?.name ?? 'Lead'}
        description={<Link to="/leads" className="hover:underline">← Leads</Link>}
        actions={manage && <>
          <DeleteRecordButton resource="leads" id={l.id} name="Lead" redirectTo="/leads" warning="As atividades do lead também são excluídas." />
          <Button size="sm" variant="secondary" onClick={() => setCalling(true)}>Registrar ligação</Button>
          <Button size="sm" variant="secondary" onClick={() => setEditing(true)}>Editar</Button>
        </>}
      />
      <div className="grid gap-6 lg:grid-cols-[22rem_1fr]">
        <div className="space-y-6">
          <Card className="space-y-4 p-5">
            {manage ? (
              <SelectField label="Etapa" value={l.stage.id}
                onChange={(event) => {
                  const stage = stages.data?.find((item) => item.id === event.target.value)
                  if (stage) mover.move(l, stage)
                }}
                options={(stages.data ?? []).map((stage) => ({ value: stage.id, label: `${stage.name} · ${stageKindLabels[stage.kind]}` }))} />
            ) : (
              <DetailField label="Etapa"><ColorBadge color={l.stage.color}>{l.stage.name}</ColorBadge></DetailField>
            )}
            {canAssign ? (
              <SelectField label="Responsável" placeholder="Sem responsável" value={l.owner?.id ?? ''} onChange={(event) => void assign(event.target.value)}
                options={(members.data ?? []).map((member) => ({ value: member.id, label: member.name }))} />
            ) : (
              <DetailField label="Responsável">{l.owner?.name}</DetailField>
            )}
            <dl className="grid grid-cols-2 gap-4">
              <DetailField label="Valor estimado">{formatCurrency(l.estimated_value)}</DetailField>
              <DetailField label="Origem">{l.source}</DetailField>
              <DetailField label="Na etapa desde">{formatRelative(l.stage_changed_at)}</DetailField>
              <DetailField label="Criado em">{formatDate(l.created_at)}</DetailField>
              {l.lost_reason && <div className="col-span-2"><DetailField label="Motivo do descarte">{l.lost_reason}</DetailField></div>}
              {l.tags.length > 0 && <div className="col-span-2"><DetailField label="Tags"><TagList tags={l.tags} /></DetailField></div>}
              {l.notes && <div className="col-span-2"><DetailField label="Observações"><span className="whitespace-pre-line">{l.notes}</span></DetailField></div>}
            </dl>
          </Card>

          <LeadCopilotCard lead={l} />
          <LeadMeetingsCard lead={{ id: l.id, name: l.name }} />
          {can('campaigns.read') && <LeadCadenceCard lead={{ id: l.id, name: l.name }} />}
          {can('inbox.read') && l.contact && <LeadConversationsCard contactId={l.contact.id} />}

          {l.contact && (
            <Card>
              <CardHeader title="Contato" />
              <div className="space-y-1 px-5 py-4 text-sm">
                <Link to={`/contatos/${l.contact.id}`} className="font-medium text-slate-900 hover:text-brand-700">{l.contact.name}</Link>
                {l.contact.job_title && <p className="text-slate-500">{l.contact.job_title}</p>}
                {l.contact.email && <p><a href={`mailto:${l.contact.email}`} className="text-brand-700 hover:underline">{l.contact.email}</a></p>}
                {l.contact.phone && <p className="text-slate-600">{l.contact.phone}</p>}
              </div>
            </Card>
          )}
          {l.company && (
            <Card>
              <CardHeader title="Empresa" />
              <div className="px-5 py-4 text-sm">
                <Link to={`/empresas/${l.company.id}`} className="font-medium text-slate-900 hover:text-brand-700">{l.company.name}</Link>
                {l.company.domain && <p className="text-slate-500">{l.company.domain}</p>}
              </div>
            </Card>
          )}
        </div>
        <RecordTimeline target={{ lead_id: l.id }} resource="leads" id={l.id} canLog={manage} />
      </div>

      {editing && <LeadEditDialog lead={l} onClose={() => setEditing(false)} />}
      {calling && <LogCallDialog lead={{ id: l.id, name: l.contact?.name ?? l.name, phone: l.contact?.phone }} onClose={() => setCalling(false)} />}
      {mover.pending && (
        <LostReasonDialog stageName={mover.pending.stage.name} loading={mover.saving} error={mover.error}
          onClose={mover.cancel} onConfirm={(reason) => void mover.confirmLost(reason)} />
      )}
    </div>
  )
}
