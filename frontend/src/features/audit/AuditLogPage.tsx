import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { History } from 'lucide-react'
import { Alert, Button, Card, CardHeader, EmptyState, PageLoader, Table, Td, Th } from '@/components/ui'
import { api, toQuery } from '@/lib/api'
import { formatDateTime } from '@/lib/format'
import type { AuditLog } from '@/lib/types'

const actionLabels: Record<string, string> = {
  'organization.created': 'Organização criada',
  'organization.updated': 'Organização alterada',
  'invitation.created': 'Convite enviado',
  'invitation.resent': 'Convite reenviado',
  'invitation.revoked': 'Convite revogado',
  'invitation.accepted': 'Convite aceito',
  'membership.updated': 'Membro alterado',
  'membership.removed': 'Membro removido',
  'role.created': 'Função criada',
  'role.updated': 'Função alterada',
  'role.deleted': 'Função excluída',
}

export function AuditLogPage() {
  const [page, setPage] = useState(1)
  const logs = useQuery({
    queryKey: ['audit_logs', page],
    queryFn: () => api.list<AuditLog>(`/audit_logs${toQuery({ page, per_page: 50 })}`),
  })
  const pagination = logs.data?.meta.pagination

  return (
    <Card>
      <CardHeader title="Auditoria" description="Registro imutável das ações administrativas nesta organização." />
      {logs.isPending ? (
        <PageLoader />
      ) : logs.isError ? (
        <div className="p-5"><Alert tone="error">Não foi possível carregar a auditoria.</Alert></div>
      ) : logs.data.data.length === 0 ? (
        <EmptyState icon={History} title="Nenhum registro ainda" />
      ) : (
        <>
          <Table>
            <thead className="bg-slate-50"><tr><Th>Quando</Th><Th>Quem</Th><Th>Ação</Th><Th>Detalhes</Th><Th>IP</Th></tr></thead>
            <tbody className="divide-y divide-slate-100">
              {logs.data.data.map((log) => (
                <tr key={log.id}>
                  <Td>{formatDateTime(log.created_at)}</Td>
                  <Td>{log.actor?.name ?? 'Sistema'}</Td>
                  <Td>{actionLabels[log.action] ?? log.action}</Td>
                  <Td className="max-w-md truncate font-mono text-xs text-slate-500" title={JSON.stringify(log.changeset)}>
                    {Object.keys(log.changeset).length > 0 ? JSON.stringify(log.changeset) : '—'}
                  </Td>
                  <Td className="text-xs text-slate-500">{log.ip_address ?? '—'}</Td>
                </tr>
              ))}
            </tbody>
          </Table>
          {pagination && pagination.total_pages > 1 && (
            <div className="flex justify-end gap-2 border-t border-slate-200 px-5 py-3">
              <Button size="sm" variant="secondary" disabled={page <= 1} onClick={() => setPage(page - 1)}>Anterior</Button>
              <Button size="sm" variant="secondary" disabled={page >= pagination.total_pages} onClick={() => setPage(page + 1)}>Próxima</Button>
            </div>
          )}
        </>
      )}
    </Card>
  )
}
