export type AiFeature =
  | 'lead_summary' | 'next_action' | 'qualification' | 'conversation_analysis' | 'reply_draft'
  | 'cadence_step_draft' | 'meeting_prep' | 'team_insights'

export type AiStatus = 'pending' | 'running' | 'succeeded' | 'failed' | 'refused'

export type AiSubject = { lead_id?: string; conversation_id?: string; meeting_id?: string; cadence_id?: string }

export type AiRequest<R = Record<string, unknown>> = {
  id: string
  feature: AiFeature
  status: AiStatus
  error_code: string | null
  result: R | null
  params: Record<string, unknown>
  lead_id: string | null
  conversation_id: string | null
  meeting_id: string | null
  cadence_id: string | null
  /** Resultado igual das últimas 24 h, devolvido sem custo. */
  reused: boolean
  credits: number
  feedback: 'useful' | 'not_useful' | null
  feedback_comment: string | null
  applied_at: string | null
  applied_action: string | null
  created_at: string
  finished_at: string | null
}

export const OPEN_STATUSES: AiStatus[] = ['pending', 'running']

export type LeadSummary = { resumo: string; pontos: string[]; temperatura: 'frio' | 'morno' | 'quente'; lacunas: string[] }

export type NextActionKind = 'call' | 'email' | 'whatsapp' | 'meeting' | 'task' | 'move_stage' | 'discard' | 'wait'
export type NextAction = {
  acao: NextActionKind
  titulo: string
  motivo: string
  quando: 'hoje' | 'amanha' | 'esta_semana'
  rascunho: string | null
  etapa_sugerida: string | null
}

export type Qualification = {
  criterios: Array<{ criterio: 'orcamento' | 'autoridade' | 'necessidade' | 'prazo'; situacao: 'atende' | 'parcial' | 'nao_atende' | 'desconhecido'; evidencia: string }>
  nota: number
  resumo: string
  perguntas: string[]
}

export type AiSettings = {
  enabled: boolean
  enabled_at: string | null
  enabled_by: { id: string; name: string } | null
  monthly_credit_limit: number
  monthly_credit_max: number
  user_daily_limit: number
  provider: string
  model: string
}

export type AiUsage = {
  month: string
  credits_used: number
  /** Nulos para quem vê só o próprio consumo. */
  credits_reserved: number | null
  credit_limit: number | null
  by_feature: Array<{ feature: AiFeature; requests: number; credits: number; rated: number; useful_rate: number | null; applied_rate: number | null }>
  by_user: Array<{ user: { id: string; name: string } | null; requests: number; credits: number }>
  me: { requests_today: number; daily_limit: number } | null
}

export const aiFeatureLabels: Record<AiFeature, string> = {
  lead_summary: 'Resumo do lead',
  next_action: 'Próxima ação',
  qualification: 'Qualificação',
  conversation_analysis: 'Análise de conversa',
  reply_draft: 'Sugestão de resposta',
  cadence_step_draft: 'E-mail de cadência',
  meeting_prep: 'Preparação de reunião',
  team_insights: 'Insights da equipe',
}

export const aiStatusLabels: Record<AiStatus, string> = {
  pending: 'Na fila', running: 'Gerando', succeeded: 'Pronto', failed: 'Falhou', refused: 'Recusado',
}

export type TeamInsightItem = { texto: string; indicador: string }
export type TeamInsights = { destaques: TeamInsightItem[]; atencao: TeamInsightItem[]; recomendacoes: TeamInsightItem[] }
