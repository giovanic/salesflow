import { useState } from 'react'
import { Card, CardHeader, Tabs } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import type { Lead } from '@/lib/types'
import { AiPanel } from './AiPanel'
import { useAiAvailable } from './available'
import { LeadSummaryResult } from './results/LeadSummaryResult'
import { NextActionResult } from './results/NextActionResult'
import { QualificationResult } from './results/QualificationResult'
import type { LeadSummary, NextAction, Qualification } from './types'

type Tab = 'lead_summary' | 'next_action' | 'qualification'

/** AI Copilot na ficha do lead: resumo, próxima ação e qualificação. Só aparece com `ai.use` e a IA ligada. */
export function LeadCopilotCard({ lead }: { lead: Lead }) {
  const { can } = useSession()
  const available = useAiAvailable()
  const [tab, setTab] = useState<Tab>('lead_summary')
  if (!available) return null
  const subject = { lead_id: lead.id }

  return (
    <Card>
      <CardHeader title="Copilot" description="Sugestões da IA a partir do histórico do lead" />
      <Tabs label="Copilot" value={tab} onChange={setTab} items={[
        { value: 'lead_summary', label: 'Resumo' },
        { value: 'next_action', label: 'Próxima ação' },
        { value: 'qualification', label: 'Qualificação' },
      ]} />
      {tab === 'lead_summary' && (
        <AiPanel<LeadSummary> key={tab} feature="lead_summary" subject={subject} generateLabel="Gerar resumo">
          {(result) => <LeadSummaryResult result={result} />}
        </AiPanel>
      )}
      {tab === 'next_action' && (
        <AiPanel<NextAction> key={tab} feature="next_action" subject={subject} generateLabel="Sugerir próxima ação">
          {(result, request) => <NextActionResult result={result} request={request} lead={lead} />}
        </AiPanel>
      )}
      {tab === 'qualification' && (
        <AiPanel<Qualification> key={tab} feature="qualification" subject={subject} generateLabel="Avaliar qualificação">
          {(result, request) => (
            <QualificationResult result={result} request={request} leadId={lead.id} canLog={can('leads.manage') && lead.can_edit !== false} />
          )}
        </AiPanel>
      )}
    </Card>
  )
}
