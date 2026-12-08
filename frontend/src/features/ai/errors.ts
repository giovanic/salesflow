import { ApiError } from '@/lib/api'
import { formatDate } from '@/lib/format'

const messages: Record<string, string> = {
  ai_disabled: 'A IA está desligada nesta organização. Quem administra pode ligá-la em Configurações › IA.',
  forbidden: 'Você não tem acesso a este registro ou a este recurso de IA.',
  provider_unavailable: 'O serviço de IA está indisponível no momento. Tente de novo em alguns minutos.',
  provider_misconfigured: 'O serviço de IA está indisponível no momento. Tente de novo em alguns minutos.',
  invalid_output: 'A IA devolveu uma resposta fora do formato esperado. Tente gerar de novo.',
  refused: 'A IA não conseguiu responder a este pedido.',
  timeout: 'A IA demorou demais para responder. Tente gerar de novo.',
  whatsapp_window_closed: 'A janela de 24 h do WhatsApp está fechada: só dá para responder com um modelo aprovado.',
  rate_limited: 'Muitos pedidos seguidos. Aguarde um minuto e tente de novo.',
}

/** Mensagem em português para um código de erro da IA (pedido que falhou ou erro da API ao pedir). */
export function aiErrorMessage(code: string | null | undefined, details?: Record<string, unknown>): string {
  if (code === 'ai_limit_reached') {
    const base = details?.limit === 'daily' ? 'Você atingiu o limite diário de pedidos à IA' : 'O limite de IA da organização neste mês acabou'
    return typeof details?.resets_at === 'string' ? `${base} — renova em ${formatDate(details.resets_at)}.` : `${base}.`
  }
  return (code && messages[code]) ?? 'Não foi possível gerar a sugestão. Tente de novo.'
}

export function aiErrorFromException(error: unknown): string {
  if (error instanceof ApiError) {
    if (error.code === 'validation_failed') return error.message
    return error.code in messages || error.code === 'ai_limit_reached' ? aiErrorMessage(error.code, error.details) : error.message
  }
  return 'Erro inesperado.'
}
