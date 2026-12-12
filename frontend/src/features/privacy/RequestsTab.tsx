import { useState } from 'react'
import { Link, useNavigate } from 'react-router'
import { Plus, ShieldCheck } from 'lucide-react'
import { Alert, Badge, Button, Card, CardHeader, EmptyState, PageLoader, Pagination, SelectField, Table, Td, Th } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { zonedDay } from '@/features/meetings/time'
import { formatDay } from '@/lib/format'
import { usePrivacyRequests } from './api'
import { daysUntil, dueLabel, isPending, options, requestKinds, requestStatuses } from './labels'
import { RequestFormDialog } from './RequestFormDialog'

const SITUATIONS = [
  { value: 'pending', label: 'A atender' }, { value: 'overdue', label: 'Atrasadas' },
  { value: 'completed', label: 'Concluídas' }, { value: 'rejected', label: 'Rejeitadas' }, { value: '', label: 'Todas' },
]

/** Pedidos de titulares (LGPD art. 18), por prazo. */
export function RequestsTab() {
  const { organization } = useSession()
  const navigate = useNavigate()
  const [situation, setSituation] = useState('pending')
  const [kind, setKind] = useState('')
  const [page, setPage] = useState(1)
  const [creating, setCreating] = useState(false)
  const requests = usePrivacyRequests({
    ...(situation === 'overdue' ? { overdue: '1' } : { status: situation || undefined }), kind: kind || undefined, page,
  })
  const [now] = useState(() => new Date())
  const today = zonedDay(now, organization?.timezone ?? 'America/Sao_Paulo')

  return (
    <Card>
      <CardHeader title="Solicitações de titulares"
        description="Pedidos de quem tem dados no CRM: acesso, correção, exclusão ou não ser mais contatado. O prazo é de 15 dias."
        actions={<Button size="sm" onClick={() => setCreating(true)}><Plus className="size-4" aria-hidden="true" />Nova solicitação</Button>} />
      <div className="grid gap-3 border-b border-slate-200 px-5 py-3 sm:grid-cols-2">
        <SelectField label="Situação" value={situation} options={SITUATIONS}
          onChange={(event) => { setSituation(event.target.value); setPage(1) }} />
        <SelectField label="Tipo" value={kind} placeholder="Todos os tipos" options={options(requestKinds)}
          onChange={(event) => { setKind(event.target.value); setPage(1) }} />
      </div>
      {requests.isPending ? (
        <PageLoader />
      ) : requests.isError ? (
        <div className="p-5"><Alert tone="error">Não foi possível carregar as solicitações.</Alert></div>
      ) : requests.data.data.length === 0 ? (
        <EmptyState icon={ShieldCheck} title={situation === 'pending' ? 'Nenhuma solicitação a atender' : 'Nenhuma solicitação encontrada'}
          description="Quando alguém pedir acesso, correção ou exclusão dos próprios dados, registre aqui para acompanhar o prazo." />
      ) : (
        <>
          <Table>
            <thead className="bg-slate-50"><tr><Th>Titular</Th><Th>Pedido</Th><Th>Situação</Th><Th>Prazo</Th></tr></thead>
            <tbody className="divide-y divide-slate-100">
              {requests.data.data.map((request) => (
                <tr key={request.id} className="hover:bg-slate-50">
                  <Td>
                    <Link to={`/configuracoes/privacidade/solicitacoes/${request.id}`} className="font-medium text-slate-900 hover:text-brand-700">{request.subject_name}</Link>
                    <p className="text-xs text-slate-500">{request.subject_email ?? request.subject_phone}</p>
                  </Td>
                  <Td>{requestKinds[request.kind].label}</Td>
                  <Td><Badge tone={requestStatuses[request.status].tone}>{requestStatuses[request.status].label}</Badge></Td>
                  <Td>
                    {formatDay(request.due_on)}
                    {isPending(request) && (
                      <span className="ml-2">
                        <Badge tone={request.overdue ? 'danger' : daysUntil(request.due_on, today) <= 3 ? 'warning' : 'neutral'}>{dueLabel(request.due_on, today)}</Badge>
                      </span>
                    )}
                  </Td>
                </tr>
              ))}
            </tbody>
          </Table>
          <Pagination meta={requests.data.meta.pagination} noun="solicitações" onPage={setPage} />
        </>
      )}
      {creating && (
        <RequestFormDialog onClose={() => setCreating(false)}
          onSaved={(request) => navigate(`/configuracoes/privacidade/solicitacoes/${request.id}`)} />
      )}
    </Card>
  )
}
