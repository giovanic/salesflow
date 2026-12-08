import { Link, useNavigate } from 'react-router'
import { Plus, Workflow } from 'lucide-react'
import { Alert, Badge, Button, Card, EmptyState, PageHeader, PageLoader, Table, Td, Th } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { formatDate } from '@/lib/format'
import { useCadences } from './api'
import { cadenceStatuses, stepDays, stepKinds, windowLabel } from './labels'

export function CadencesPage() {
  const navigate = useNavigate()
  const { can } = useSession()
  const cadences = useCadences()

  return (
    <div>
      <PageHeader title="Cadências" description="Sequências de e-mail, WhatsApp, ligações e tarefas usadas pelas campanhas."
        actions={can('campaigns.manage') && (
          <Button onClick={() => navigate('/cadencias/nova')}><Plus className="size-4" aria-hidden="true" />Nova cadência</Button>
        )} />
      <Card>
        {cadences.isPending ? <PageLoader /> : cadences.isError ? (
          <div className="p-5"><Alert tone="error">Não foi possível carregar as cadências.</Alert></div>
        ) : cadences.data.length === 0 ? (
          <EmptyState icon={Workflow} title="Nenhuma cadência ainda" description="Monte a sequência de passos e use-a nas campanhas." />
        ) : (
          <Table>
            <thead className="bg-slate-50"><tr><Th>Nome</Th><Th>Passos</Th><Th>Janela</Th><Th>Situação</Th><Th>Campanhas</Th><Th>Atualizada</Th></tr></thead>
            <tbody className="divide-y divide-slate-100">
              {cadences.data.map((cadence) => {
                const days = stepDays(cadence.steps)
                const status = cadenceStatuses[cadence.status]
                return (
                  <tr key={cadence.id}>
                    <Td><Link to={`/cadencias/${cadence.id}`} className="font-medium text-slate-900 hover:text-brand-700">{cadence.name}</Link></Td>
                    <Td>
                      <span className="flex items-center gap-1.5">
                        {cadence.steps.map((step, index) => {
                          const Icon = stepKinds[step.kind].icon
                          return <Icon key={step.id ?? index} className="size-4 text-slate-500" aria-label={stepKinds[step.kind].label} />
                        })}
                        <span className="ml-1 text-xs text-slate-500">
                          {cadence.steps.length} {cadence.steps.length === 1 ? 'passo' : 'passos'}
                          {days.length > 0 && ` · ${days[days.length - 1]} ${days[days.length - 1] === 1 ? 'dia' : 'dias'}`}
                        </span>
                      </span>
                    </Td>
                    <Td className="text-xs text-slate-500">{windowLabel(cadence)}</Td>
                    <Td><Badge tone={status.tone}>{status.label}</Badge></Td>
                    <Td>{cadence.campaigns_count}</Td>
                    <Td className="text-slate-500">{formatDate(cadence.updated_at)}</Td>
                  </tr>
                )
              })}
            </tbody>
          </Table>
        )}
      </Card>
    </div>
  )
}
