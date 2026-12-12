import { useState } from 'react'
import { Alert, Button, InputField, SelectField, TextareaField } from '@/components/ui'
import { useAiAvailable } from '@/features/ai/available'
import { ReplyDraft } from '@/features/ai/ReplyDraft'
import { useWhatsappTemplates } from '@/features/cadences/api'
import { ApiError } from '@/lib/api'
import type { Conversation } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useReply } from './api'

/**
 * Resposta na conversa. E-mail e WhatsApp dentro da janela de 24 h: texto livre. WhatsApp fora da janela:
 * só modelo aprovado (regra da Meta), com os parâmetros do modelo.
 */
export function ReplyBox({ conversation }: { conversation: Conversation }) {
  const reply = useReply(conversation.id)
  const templateOnly = conversation.channel === 'whatsapp' && conversation.whatsapp_window_open === false
  const templates = useWhatsappTemplates(templateOnly)
  const aiAvailable = useAiAvailable()
  const [body, setBody] = useState('')
  const [templateName, setTemplateName] = useState('')
  const [params, setParams] = useState<string[]>([])
  const [error, setError] = useState<string | null>(null)
  const template = templates.data?.find((item) => item.name === templateName)
  const paramsCount = template?.params_count ?? 0

  if (!conversation.can_reply) {
    return <p className="border-t border-slate-200 px-5 py-3 text-sm text-slate-500">Você pode ler esta conversa, mas não responder.</p>
  }

  const send = async () => {
    setError(null)
    if (templateOnly && !template) return setError('Escolha o modelo aprovado.')
    if (!templateOnly && !body.trim()) return setError('Escreva a mensagem.')
    try {
      await reply.mutateAsync(templateOnly && template
        ? { template_name: template.name, template_language: template.language, template_params: Array.from({ length: paramsCount }, (_, index) => params[index] ?? '') }
        : { body: body.trim() })
      setBody('')
      setTemplateName('')
      setParams([])
      toast.success('Mensagem enviada para a fila')
    } catch (err) {
      setError(err instanceof ApiError ? err.message : 'Erro inesperado. Tente novamente.')
    }
  }

  return (
    <div className="space-y-3 border-t border-slate-200 px-5 py-4">
      {error && <Alert tone="error">{error}</Alert>}
      {templateOnly ? (
        <>
          <Alert tone="info">Passaram 24 horas desde a última mensagem do contato. No WhatsApp, a conversa só pode ser retomada com um modelo aprovado.</Alert>
          {templates.data && templates.data.length === 0 && (
            <Alert tone="info">Nenhum modelo aprovado sincronizado. Sincronize os modelos em Integrações.</Alert>
          )}
          <SelectField label="Modelo aprovado" placeholder="Escolha…" value={templateName}
            onChange={(event) => { setTemplateName(event.target.value); setParams([]) }}
            options={(templates.data ?? []).map((item) => ({ value: item.name, label: item.name }))} />
          {template?.body && <p className="rounded-lg bg-slate-50 px-3 py-2 text-sm text-slate-600">{template.body}</p>}
          {Array.from({ length: paramsCount }, (_, index) => (
            <InputField key={index} label={`Parâmetro {{${index + 1}}}`} value={params[index] ?? ''}
              onChange={(event) => {
                const next = [...params]
                next[index] = event.target.value
                setParams(next)
              }} />
          ))}
        </>
      ) : (
        <>
          {aiAvailable && <ReplyDraft conversationId={conversation.id} onUse={setBody} />}
          <TextareaField label="Mensagem" rows={3} maxLength={conversation.channel === 'whatsapp' ? 4096 : 20000} value={body}
            hint={conversation.channel === 'email' ? 'Vai no mesmo fio do e-mail, com a assinatura e o rodapé de descadastro.' : undefined}
            onChange={(event) => setBody(event.target.value)} />
        </>
      )}
      <div className="flex justify-end">
        <Button loading={reply.isPending} onClick={send}>Enviar</Button>
      </div>
    </div>
  )
}
