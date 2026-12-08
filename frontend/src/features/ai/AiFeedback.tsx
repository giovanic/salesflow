import { useState } from 'react'
import { ThumbsDown, ThumbsUp } from 'lucide-react'
import { Button, TextareaField } from '@/components/ui'
import { cn } from '@/lib/cn'
import { toast } from '@/stores/toast'
import { useAiFeedback } from './api'
import { aiErrorFromException } from './errors'
import type { AiRequest } from './types'

/** 👍/👎 da sugestão; no 👎, um comentário opcional. */
export function AiFeedback({ request }: { request: AiRequest }) {
  const feedback = useAiFeedback()
  const [commenting, setCommenting] = useState(false)
  const [comment, setComment] = useState('')

  const send = async (rating: 'useful' | 'not_useful', text?: string) => {
    try {
      await feedback.mutateAsync({ id: request.id, rating, ...(text ? { comment: text } : {}) })
      setCommenting(false)
      toast.success('Obrigado pelo retorno')
    } catch (err) {
      toast.error(aiErrorFromException(err))
    }
  }

  const button = (rating: 'useful' | 'not_useful', label: string, Icon: typeof ThumbsUp) => (
    <button type="button" aria-label={label} aria-pressed={request.feedback === rating}
      className={cn('rounded p-1 hover:bg-slate-100', request.feedback === rating ? 'text-brand-700' : 'text-slate-400')}
      onClick={() => (rating === 'useful' ? void send(rating) : setCommenting(true))}>
      <Icon className="size-4" aria-hidden="true" />
    </button>
  )

  return (
    <div className="space-y-2">
      <div className="flex items-center gap-1">
        {button('useful', 'Útil', ThumbsUp)}
        {button('not_useful', 'Não útil', ThumbsDown)}
      </div>
      {commenting && (
        <div className="space-y-2">
          <TextareaField label="O que faltou? (opcional)" rows={2} maxLength={1000} value={comment} onChange={(event) => setComment(event.target.value)} />
          <div className="flex justify-end gap-2">
            <Button size="sm" variant="ghost" onClick={() => setCommenting(false)}>Cancelar</Button>
            <Button size="sm" loading={feedback.isPending} onClick={() => void send('not_useful', comment.trim())}>Enviar</Button>
          </div>
        </div>
      )}
    </div>
  )
}
