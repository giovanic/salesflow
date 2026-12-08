import { Link } from 'react-router'
import { Alert, Badge } from '@/components/ui'
import { AiPanel } from './AiPanel'
import { List } from './results/LeadSummaryResult'

type Analysis = {
  intencao: 'interessado' | 'pediu_informacao' | 'objecao' | 'sem_interesse' | 'pediu_para_sair' | 'fora_do_escritorio' | 'outro'
  sentimento: 'positivo' | 'neutro' | 'negativo'
  objecoes: string[]
  resumo: string
  proximo_passo: string
}

const intents: Record<Analysis['intencao'], string> = {
  interessado: 'Interessado', pediu_informacao: 'Pediu informação', objecao: 'Objeção', sem_interesse: 'Sem interesse',
  pediu_para_sair: 'Pediu para sair', fora_do_escritorio: 'Fora do escritório', outro: 'Outro',
}
const sentiments = { positivo: 'success', neutro: 'neutral', negativo: 'danger' } as const

/** Análise da conversa (intenção, sentimento, objeções). Pedido de saída aponta para o consentimento do contato. */
export function ConversationAnalysis({ conversationId, contactId }: { conversationId: string; contactId: string }) {
  return (
    <AiPanel<Analysis> feature="conversation_analysis" subject={{ conversation_id: conversationId }} generateLabel="Analisar conversa">
      {(analysis) => (
        <div className="space-y-2 text-sm">
          {analysis.intencao === 'pediu_para_sair' && (
            <Alert tone="info" title="O contato pediu para não receber mais mensagens">
              Registre o descadastro antes de responder. <Link to={`/contatos/${contactId}`} className="font-medium underline">Abrir consentimento do contato</Link>
            </Alert>
          )}
          <div className="flex flex-wrap gap-2">
            <Badge tone="brand">{intents[analysis.intencao]}</Badge>
            <Badge tone={sentiments[analysis.sentimento]}>Sentimento {analysis.sentimento}</Badge>
          </div>
          <p className="text-slate-700">{analysis.resumo}</p>
          <List title="Objeções" items={analysis.objecoes} />
          <p className="text-slate-700"><span className="text-xs font-medium text-slate-500">Próximo passo: </span>{analysis.proximo_passo}</p>
        </div>
      )}
    </AiPanel>
  )
}
