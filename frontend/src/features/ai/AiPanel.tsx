import { useState, type ReactNode } from 'react'
import { Alert, Button, Spinner } from '@/components/ui'
import { formatRelative } from '@/lib/format'
import { useAiRequest, useCreateAiRequest, useLatestAiRequest } from './api'
import { AiFeedback } from './AiFeedback'
import { aiErrorFromException, aiErrorMessage } from './errors'
import { OPEN_STATUSES, type AiFeature, type AiRequest, type AiSubject } from './types'

/**
 * Um recurso de IA sobre um registro: mostra o último pedido da pessoa, gera de novo, acompanha a execução
 * (a API processa em segundo plano) e, com o resultado, entrega ao `children` e mostra o aviso e o feedback.
 */
export function AiPanel<R>({ feature, subject, params, generateLabel, children }: {
  feature: AiFeature
  subject: AiSubject
  params?: Record<string, unknown>
  generateLabel: string
  children: (result: R, request: AiRequest<R>) => ReactNode
}) {
  const latest = useLatestAiRequest({ feature, ...subject })
  const [requestId, setRequestId] = useState<string>()
  const current = useAiRequest(requestId ?? latest.data?.id)
  const create = useCreateAiRequest()
  const request = (current.data ?? (requestId ? undefined : latest.data)) as AiRequest<R> | null | undefined
  const running = Boolean(request && OPEN_STATUSES.includes(request.status))

  const generate = async () => {
    try {
      const created = await create.mutateAsync({ feature, ...subject, ...(params ? { params } : {}), force: Boolean(request) })
      setRequestId(created.id)
    } catch {
      // a mensagem vem de create.error
    }
  }

  const error = create.isError
    ? aiErrorFromException(create.error)
    : request && (request.status === 'failed' || request.status === 'refused') ? aiErrorMessage(request.error_code) : null

  return (
    <div className="space-y-3 px-5 py-4">
      {latest.isPending ? (
        <p className="text-sm text-slate-500">Carregando…</p>
      ) : running || create.isPending ? (
        <div className="text-brand-600"><Spinner label="Gerando…" /></div>
      ) : (
        <>
          {error && <Alert tone="error">{error}</Alert>}
          {request?.status === 'succeeded' && request.result && (
            <>
              {children(request.result, request)}
              <p className="text-xs text-slate-400">
                Sugestão da IA — confira antes de usar · gerada {formatRelative(request.created_at)}
                {request.reused && ' · reaproveitada'}
              </p>
              <AiFeedback request={request as AiRequest} />
            </>
          )}
          <div>
            <Button size="sm" variant={request ? 'secondary' : 'primary'} onClick={() => void generate()}>
              {request ? 'Gerar de novo' : generateLabel}
            </Button>
          </div>
        </>
      )}
    </div>
  )
}
