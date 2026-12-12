import { useState } from 'react'
import { Plus, ShieldCheck } from 'lucide-react'
import { Alert, Badge, Button, Card, CardHeader, EmptyState, PageLoader, Pagination, Table, Td, Th } from '@/components/ui'
import { formatDateTime, formatDay } from '@/lib/format'
import type { PrivacyIncident } from '@/lib/types'
import { usePrivacyIncidents } from './api'
import { IncidentFormDialog } from './IncidentFormDialog'
import { incidentRisks, incidentStatuses } from './labels'

/** Registro de incidentes de segurança com dados pessoais (LGPD art. 48). */
export function IncidentsTab() {
  const [page, setPage] = useState(1)
  const incidents = usePrivacyIncidents(page)
  const [editing, setEditing] = useState<PrivacyIncident | 'new' | null>(null)

  return (
    <Card>
      <CardHeader title="Incidentes de segurança"
        description="Vazamento, perda ou acesso indevido a dados pessoais. Risco relevante exige avisar a ANPD e os titulares em 3 dias úteis."
        actions={<Button size="sm" onClick={() => setEditing('new')}><Plus className="size-4" aria-hidden="true" />Registrar incidente</Button>} />
      {incidents.isPending ? (
        <PageLoader />
      ) : incidents.isError ? (
        <div className="p-5"><Alert tone="error">Não foi possível carregar os incidentes.</Alert></div>
      ) : incidents.data.data.length === 0 ? (
        <EmptyState icon={ShieldCheck} title="Nenhum incidente registrado"
          description="Registre todo incidente, mesmo os de risco baixo: o registro é obrigatório." />
      ) : (
        <>
          <Table>
            <thead className="bg-slate-50"><tr><Th>Incidente</Th><Th>Detectado em</Th><Th>Risco</Th><Th>Situação</Th><Th>Comunicação</Th></tr></thead>
            <tbody className="divide-y divide-slate-100">
              {incidents.data.data.map((incident) => (
                <tr key={incident.id} className="hover:bg-slate-50">
                  <Td className="whitespace-normal">
                    <button type="button" className="text-left font-medium text-slate-900 hover:text-brand-700" onClick={() => setEditing(incident)}>{incident.title}</button>
                  </Td>
                  <Td>{formatDateTime(incident.detected_at)}</Td>
                  <Td>{incidentRisks[incident.risk_level]}</Td>
                  <Td><Badge tone={incidentStatuses[incident.status].tone}>{incidentStatuses[incident.status].label}</Badge></Td>
                  <Td>
                    {incident.notification_pending ? <Badge tone="danger">Avisar até {formatDay(incident.notification_due_on)}</Badge>
                      : incident.risk_level === 'relevant' ? 'ANPD e titulares avisados'
                        : <span className="text-slate-500">Não exigida</span>}
                  </Td>
                </tr>
              ))}
            </tbody>
          </Table>
          <Pagination meta={incidents.data.meta.pagination} noun="incidentes" onPage={setPage} />
        </>
      )}
      {editing && <IncidentFormDialog incident={editing === 'new' ? undefined : editing} onClose={() => setEditing(null)} />}
    </Card>
  )
}
