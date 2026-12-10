import { useState } from 'react'
import { Link } from 'react-router'
import { History } from 'lucide-react'
import { Alert, Badge, Card, EmptyState, PageLoader, Pagination, SelectField, Table, Td, Th } from '@/components/ui'
import { formatDateTime } from '@/lib/format'
import { useAiRequests } from './api'
import { number } from './format'
import { aiFeatureLabels, aiStatusLabels, type AiFeature, type AiRequest } from './types'

const statusTone = { pending: 'neutral', running: 'brand', succeeded: 'success', failed: 'danger', refused: 'warning' } as const

const recordLink = (request: AiRequest) =>
  request.lead_id ? { to: `/leads/${request.lead_id}`, label: 'Lead' }
    : request.conversation_id ? { to: `/caixa-de-entrada/${request.conversation_id}`, label: 'Conversa' }
      : request.cadence_id ? { to: `/cadencias/${request.cadence_id}`, label: 'Cadência' }
        : request.meeting_id ? { to: '/reunioes', label: 'Reunião' }
          : null

/** Pedidos feitos à IA, do mais recente, com o registro de origem e o retorno de quem usou. */
export function HistoryTab() {
  const [feature, setFeature] = useState<AiFeature | ''>('')
  const [page, setPage] = useState(1)
  const requests = useAiRequests({ feature: feature || undefined, page })

  return (
    <Card>
      <div className="border-b border-slate-200 px-5 py-3">
        <div className="max-w-64">
          <SelectField label="Recurso" value={feature} onChange={(event) => { setFeature(event.target.value as AiFeature | ''); setPage(1) }}
            options={[{ value: '', label: 'Todos os recursos' }, ...Object.entries(aiFeatureLabels).map(([value, label]) => ({ value, label }))]} />
        </div>
      </div>
      {requests.isPending ? (
        <PageLoader />
      ) : requests.isError ? (
        <div className="p-5"><Alert tone="error">{requests.error.message}</Alert></div>
      ) : requests.data.data.length === 0 ? (
        <EmptyState icon={History} title="Nenhum pedido" />
      ) : (
        <>
          <Table>
            <thead className="bg-slate-50"><tr><Th>Quando</Th><Th>Recurso</Th><Th>Situação</Th><Th>Registro</Th><Th className="text-right">Créditos</Th><Th>Avaliação</Th></tr></thead>
            <tbody className="divide-y divide-slate-100">
              {requests.data.data.map((request) => {
                const link = recordLink(request)
                return (
                  <tr key={request.id}>
                    <Td>{formatDateTime(request.created_at)}</Td>
                    <Td className="font-medium text-slate-900">{aiFeatureLabels[request.feature]}</Td>
                    <Td><Badge tone={statusTone[request.status]}>{aiStatusLabels[request.status]}</Badge>{request.reused && <span className="ml-2 text-xs text-slate-500">reaproveitado</span>}</Td>
                    <Td>{link ? <Link to={link.to} className="text-brand-700 hover:underline">{link.label}</Link> : '—'}</Td>
                    <Td className="text-right tabular-nums">{number.format(request.credits)}</Td>
                    <Td>{request.feedback === 'useful' ? 'Útil' : request.feedback === 'not_useful' ? 'Não útil' : '—'}{request.applied_at && <span className="ml-2 text-xs text-slate-500">usada</span>}</Td>
                  </tr>
                )
              })}
            </tbody>
          </Table>
          <Pagination meta={requests.data.meta.pagination} onPage={setPage} noun="pedidos" />
        </>
      )}
    </Card>
  )
}
