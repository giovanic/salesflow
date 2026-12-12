import { useSearchParams } from 'react-router'
import { Tabs } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { IncidentsTab } from './IncidentsTab'
import { RequestsTab } from './RequestsTab'
import { RetentionTab } from './RetentionTab'
import { SuppressionsTab } from './SuppressionsTab'

const TABS = ['solicitacoes', 'incidentes', 'retencao', 'descadastros'] as const
type Tab = (typeof TABS)[number]

/** Privacidade (LGPD): solicitações de titulares, incidentes, retenção e descadastros. A aba fica na URL. */
export function PrivacySettingsPage() {
  const { organization } = useSession()
  const [params, setParams] = useSearchParams()
  const requested = params.get('aba') as Tab | null
  const tab: Tab = requested && TABS.includes(requested) ? requested : 'solicitacoes'
  const pending = organization?.privacy_requests_pending

  return (
    <div className="space-y-6">
      <Tabs label="Privacidade" value={tab} onChange={(value) => setParams({ aba: value }, { replace: true })}
        items={[
          { value: 'solicitacoes', label: 'Solicitações', count: pending || undefined },
          { value: 'incidentes', label: 'Incidentes' },
          { value: 'retencao', label: 'Retenção' },
          { value: 'descadastros', label: 'Descadastros' },
        ]} />
      {tab === 'solicitacoes' && <RequestsTab />}
      {tab === 'incidentes' && <IncidentsTab />}
      {tab === 'retencao' && <RetentionTab />}
      {tab === 'descadastros' && <SuppressionsTab />}
    </div>
  )
}
