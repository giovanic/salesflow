import { useState } from 'react'
import { Link } from 'react-router'
import { Alert, Card, PageHeader, Tabs } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { HistoryTab } from './HistoryTab'
import { InsightsTab } from './InsightsTab'
import { UsageTab } from './UsageTab'

type Tab = 'insights' | 'usage' | 'history'

/** Insights da equipe, consumo do mês e histórico de pedidos à IA. */
export function CopilotPage() {
  const { can, organization } = useSession()
  const seesInsights = can('ai.insights') && can('analytics.read_team')
  const [tab, setTab] = useState<Tab>(seesInsights ? 'insights' : 'usage')
  const header = <PageHeader title="AI Copilot" description="Sugestões da IA — sempre conferidas por uma pessoa antes de usar." />

  if (!organization?.ai_enabled) {
    return (
      <div>
        {header}
        <Alert>
          A IA está desligada nesta organização.{' '}
          {can('organization.manage')
            ? <Link to="/configuracoes/ia" className="font-medium underline">Ligar a IA</Link>
            : 'Peça a quem administra a organização para ligar.'}
        </Alert>
      </div>
    )
  }

  return (
    <div>
      {header}
      <Card className="mb-6">
        <Tabs label="Copilot" value={tab} onChange={setTab} items={[
          ...(seesInsights ? [{ value: 'insights' as const, label: 'Insights' }] : []),
          { value: 'usage', label: 'Consumo' },
          { value: 'history', label: 'Histórico' },
        ]} />
      </Card>
      {tab === 'insights' && <InsightsTab />}
      {tab === 'usage' && <UsageTab />}
      {tab === 'history' && <HistoryTab />}
    </div>
  )
}
