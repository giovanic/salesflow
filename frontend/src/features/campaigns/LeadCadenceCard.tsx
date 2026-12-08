import { useState } from 'react'
import { Link } from 'react-router'
import { Plus } from 'lucide-react'
import { Badge, Button, Card, CardHeader } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { stepKinds } from '@/features/cadences/labels'
import { formatDate, formatDateTime } from '@/lib/format'
import type { CadenceEnrollment, PersonRef } from '@/lib/types'
import { AddToCampaignDialog } from './AddToCampaignDialog'
import { useEnrollments } from './api'
import { EnrollmentActions } from './EnrollmentActions'
import { enrollmentStatuses, stopReasons } from './labels'

/** Bloco "Cadência" da ficha do lead: a campanha atual, o próximo passo e quando; as anteriores, resumidas. */
export function LeadCadenceCard({ lead }: { lead: PersonRef }) {
  const { can } = useSession()
  const enrollments = useEnrollments({ lead_id: lead.id, per_page: 20 })
  const [adding, setAdding] = useState(false)
  const list = enrollments.data?.data ?? []
  const current = list.find((item) => item.status === 'active' || item.status === 'paused')
  const past = list.filter((item) => item !== current)

  return (
    <Card>
      <CardHeader title="Cadência" actions={can('campaigns.manage') && !current && (
        <Button size="sm" variant="ghost" onClick={() => setAdding(true)}><Plus className="size-4" aria-hidden="true" />Adicionar a uma campanha</Button>
      )} />
      {enrollments.isPending ? (
        <p className="px-5 py-4 text-sm text-slate-500">Carregando…</p>
      ) : !current && past.length === 0 ? (
        <p className="px-5 py-4 text-sm text-slate-500">Este lead não está em nenhuma cadência.</p>
      ) : (
        <div className="divide-y divide-slate-100">
          {current && <CurrentEnrollment enrollment={current} />}
          {past.length > 0 && (
            <ul className="px-5 py-3 text-sm">
              {past.map((item) => (
                <li key={item.id} className="flex flex-wrap items-center justify-between gap-2 py-1">
                  <Link to={`/campanhas/${item.campaign.id}`} className="text-slate-700 hover:text-brand-700">{item.campaign.name}</Link>
                  <span className="text-xs text-slate-500">
                    {item.stop_reason ? stopReasons[item.stop_reason] : enrollmentStatuses[item.status].label}
                    {' · '}{formatDate(item.stopped_at ?? item.completed_at ?? item.created_at)}
                  </span>
                </li>
              ))}
            </ul>
          )}
        </div>
      )}
      {adding && <AddToCampaignDialog leads={[lead]} onClose={() => setAdding(false)} />}
    </Card>
  )
}

function CurrentEnrollment({ enrollment }: { enrollment: CadenceEnrollment }) {
  const status = enrollmentStatuses[enrollment.status]
  const step = enrollment.next_step
  return (
    <div className="space-y-2 px-5 py-4 text-sm">
      <div className="flex flex-wrap items-center gap-2">
        <Link to={`/campanhas/${enrollment.campaign.id}`} className="font-medium text-slate-900 hover:text-brand-700">{enrollment.campaign.name}</Link>
        <Badge tone={status.tone}>{status.label}</Badge>
      </div>
      <p className="text-slate-600">
        {step ? (
          <>Passo {step.position} de {enrollment.cadence.steps_count} · {stepKinds[step.kind].label}
            {step.subject && <> · {step.subject}</>}
            <span className="block text-xs text-slate-500">
              {enrollment.next_run_at ? `Sai em ${formatDateTime(enrollment.next_run_at)}` : 'Aguardando a tarefa do passo anterior ser concluída'}
            </span></>
        ) : 'Último passo executado.'}
      </p>
      <EnrollmentActions enrollment={enrollment} />
    </div>
  )
}
