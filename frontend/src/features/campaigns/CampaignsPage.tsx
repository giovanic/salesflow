import { useState } from 'react'
import { Link } from 'react-router'
import { Megaphone, Plus } from 'lucide-react'
import { Alert, Badge, Button, Card, EmptyState, PageHeader, PageLoader, Pagination, Table, Td, Th } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { formatDate } from '@/lib/format'
import { useCampaigns } from './api'
import { CampaignFormDialog } from './CampaignFormDialog'
import { campaignStatuses, formatRate } from './labels'

export function CampaignsPage() {
  const { can } = useSession()
  const [page, setPage] = useState(1)
  const [creating, setCreating] = useState(false)
  const campaigns = useCampaigns({ page, per_page: 25 })

  return (
    <div>
      <PageHeader title="Campanhas" description="Leads percorrendo uma cadência, com resultados ao vivo."
        actions={can('campaigns.manage') && (
          <Button onClick={() => setCreating(true)}><Plus className="size-4" aria-hidden="true" />Nova campanha</Button>
        )} />
      <Card>
        {campaigns.isPending ? <PageLoader /> : campaigns.isError ? (
          <div className="p-5"><Alert tone="error">Não foi possível carregar as campanhas.</Alert></div>
        ) : campaigns.data.data.length === 0 ? (
          <EmptyState icon={Megaphone} title="Nenhuma campanha ainda" description="Crie uma campanha, escolha a cadência e adicione leads pela lista de leads." />
        ) : (
          <>
            <Table>
              <thead className="bg-slate-50"><tr><Th>Campanha</Th><Th>Cadência</Th><Th>Situação</Th><Th className="text-right">Inscritos</Th><Th className="text-right">Ativos</Th><Th className="text-right">Taxa de resposta</Th><Th>Início</Th></tr></thead>
              <tbody className="divide-y divide-slate-100">
                {campaigns.data.data.map((campaign) => {
                  const status = campaignStatuses[campaign.status]
                  return (
                    <tr key={campaign.id}>
                      <Td><Link to={`/campanhas/${campaign.id}`} className="font-medium text-slate-900 hover:text-brand-700">{campaign.name}</Link></Td>
                      <Td className="text-slate-600">{campaign.cadence.name}</Td>
                      <Td><Badge tone={status.tone}>{status.label}</Badge></Td>
                      <Td className="text-right tabular-nums">{campaign.summary?.enrolled ?? 0}</Td>
                      <Td className="text-right tabular-nums">{campaign.summary?.active ?? 0}</Td>
                      <Td className="text-right tabular-nums">{formatRate(campaign.summary?.reply_rate)}</Td>
                      <Td className="text-slate-500">{campaign.started_at ? formatDate(campaign.started_at) : '—'}</Td>
                    </tr>
                  )
                })}
              </tbody>
            </Table>
            <Pagination meta={campaigns.data.meta.pagination} noun="campanhas" onPage={setPage} />
          </>
        )}
      </Card>
      {creating && <CampaignFormDialog campaign={null} onClose={() => setCreating(false)} />}
    </div>
  )
}
