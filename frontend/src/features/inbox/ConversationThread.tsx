import { useEffect, useRef, useState } from 'react'
import { Link } from 'react-router'
import { Alert, Badge, Button, PageLoader } from '@/components/ui'
import { useAiAvailable } from '@/features/ai/available'
import { ConversationAnalysis } from '@/features/ai/ConversationAnalysis'
import { useSession } from '@/features/auth/session'
import { stepKinds } from '@/features/cadences/labels'
import { ApiError } from '@/lib/api'
import { cn } from '@/lib/cn'
import { formatDateTime } from '@/lib/format'
import type { Conversation, Message } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useChangeConversationStatus, useConversation, useSimulate } from './api'
import { ReplyBox } from './ReplyBox'

const messageStatuses: Record<Message['status'], { label: string; tone: 'neutral' | 'success' | 'danger' }> = {
  queued: { label: 'Na fila', tone: 'neutral' },
  sending: { label: 'Enviando', tone: 'neutral' },
  sent: { label: 'Enviada', tone: 'neutral' },
  delivered: { label: 'Entregue', tone: 'success' },
  read: { label: 'Lida', tone: 'success' },
  failed: { label: 'Falhou', tone: 'danger' },
  bounced: { label: 'Devolvida', tone: 'danger' },
  canceled: { label: 'Cancelada', tone: 'neutral' },
  received: { label: 'Recebida', tone: 'neutral' },
}

const errorMessage = (error: unknown) => (error instanceof ApiError ? error.message : 'Erro inesperado. Tente novamente.')

export function ConversationThread({ id }: { id: string }) {
  const conversation = useConversation(id)
  const bottom = useRef<HTMLLIElement>(null)
  const count = conversation.data?.messages?.length ?? 0
  useEffect(() => { bottom.current?.scrollIntoView?.({ block: 'end' }) }, [id, count])

  if (conversation.isPending) return <PageLoader />
  if (conversation.isError) return <div className="p-5"><Alert tone="error">Conversa não encontrada.</Alert></div>
  const c = conversation.data

  return (
    <div className="flex h-full flex-col">
      <ThreadHeader conversation={c} />
      <ol className="flex-1 space-y-3 overflow-y-auto bg-slate-50 px-5 py-4" aria-label="Mensagens">
        {(c.messages ?? []).map((message) => <MessageBubble key={message.id} message={message} />)}
        {count === 0 && <li className="text-center text-sm text-slate-500">Nenhuma mensagem ainda.</li>}
        <li ref={bottom} aria-hidden="true" />
      </ol>
      <ReplyBox key={c.id} conversation={c} />
    </div>
  )
}

function ThreadHeader({ conversation }: { conversation: Conversation }) {
  const { can } = useSession()
  const status = useChangeConversationStatus(conversation.id)
  const simulate = useSimulate(conversation.id)
  const sandbox = conversation.channel_account?.sandbox && conversation.can_reply
  const aiAvailable = useAiAvailable()
  const [analyzing, setAnalyzing] = useState(false)

  const run = async (action: () => Promise<unknown>, success: string) => {
    try {
      await action()
      toast.success(success)
    } catch (err) {
      toast.error(errorMessage(err))
    }
  }

  return (
    <div className="space-y-2 border-b border-slate-200 px-5 py-3">
      <div className="flex flex-wrap items-start justify-between gap-2">
        <div className="min-w-0">
          <h2 className="truncate text-base font-semibold text-slate-900">{conversation.contact.name}</h2>
          <p className="text-sm text-slate-500">
            {stepKinds[conversation.channel].label}
            {conversation.channel_account && ` · ${conversation.channel_account.name}`}
            {conversation.subject && ` · ${conversation.subject}`}
          </p>
          {conversation.lead && (
            <Link to={`/leads/${conversation.lead.id}`} className="text-sm font-medium text-brand-700 hover:underline">Abrir o lead</Link>
          )}
        </div>
        <div className="flex items-center gap-2">
          {conversation.status === 'closed' && <Badge>Fechada</Badge>}
          {aiAvailable && (
            <Button size="sm" variant="ghost" aria-expanded={analyzing} onClick={() => setAnalyzing(!analyzing)}>Analisar</Button>
          )}
          {can('inbox.reply') && (conversation.status === 'open' ? (
            <Button size="sm" variant="secondary" loading={status.isPending} onClick={() => run(() => status.mutateAsync('closed'), 'Conversa fechada')}>Fechar</Button>
          ) : (
            <Button size="sm" variant="secondary" loading={status.isPending} onClick={() => run(() => status.mutateAsync('open'), 'Conversa reaberta')}>Reabrir</Button>
          ))}
        </div>
      </div>
      {analyzing && (
        <div className="-mx-5 border-t border-slate-100"><ConversationAnalysis conversationId={conversation.id} contactId={conversation.contact.id} /></div>
      )}
      {sandbox && (
        <div className="flex flex-wrap items-center gap-2 rounded-lg bg-amber-50 px-3 py-2 text-sm text-amber-900">
          <span className="font-medium">Sandbox:</span>
          <Button size="sm" variant="secondary" loading={simulate.isPending}
            onClick={() => run(() => simulate.mutateAsync({ event: 'reply', body: 'Tenho interesse, podemos conversar?' }), 'Resposta simulada')}>Simular resposta</Button>
          <Button size="sm" variant="ghost" onClick={() => run(() => simulate.mutateAsync({ event: 'delivered' }), 'Entrega simulada')}>Simular entrega</Button>
          <Button size="sm" variant="ghost" onClick={() => run(() => simulate.mutateAsync({ event: 'failed' }), 'Falha simulada')}>Simular falha</Button>
        </div>
      )}
    </div>
  )
}

function MessageBubble({ message }: { message: Message }) {
  const outbound = message.direction === 'outbound'
  const status = messageStatuses[message.status]
  const at = message.received_at ?? message.sent_at ?? message.created_at
  return (
    <li className={cn('flex', outbound ? 'justify-end' : 'justify-start')}>
      <div className={cn('max-w-[85%] rounded-xl px-4 py-2.5 text-sm shadow-sm ring-1',
        outbound ? 'bg-brand-50 ring-brand-100' : 'bg-white ring-slate-200')}>
        {message.subject && message.channel === 'email' && <p className="mb-1 font-medium text-slate-900">{message.subject}</p>}
        <p className="whitespace-pre-line text-slate-800">{message.body ?? message.template_name}</p>
        {message.template_name && <p className="mt-1 text-xs text-slate-500">Modelo: {message.template_name}</p>}
        <p className="mt-1.5 flex flex-wrap items-center gap-2 text-xs text-slate-500">
          <span>{formatDateTime(at)}</span>
          {outbound && <span>· {message.sent_by?.name ?? 'Cadência'}</span>}
          {outbound && <Badge tone={status.tone}>{status.label}</Badge>}
        </p>
        {message.error_message && <p className="mt-1 text-xs text-red-700">{message.error_message}</p>}
      </div>
    </li>
  )
}
