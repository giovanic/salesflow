import { useState } from 'react'
import { ApiError } from '@/lib/api'
import type { Lead, PipelineStage, StageRef } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useSaveLead } from './api'

/** Mover lead de etapa; etapas de descarte pedem o motivo antes (ver LostReasonDialog). */
export function useMoveLead() {
  const save = useSaveLead()
  const [pending, setPending] = useState<{ lead: Pick<Lead, 'id'>; stage: StageRef } | null>(null)
  const [error, setError] = useState<string | null>(null)

  const submit = async (lead: Pick<Lead, 'id'>, stage: StageRef, lostReason?: string) => {
    try {
      await save.mutateAsync({ id: lead.id, pipeline_stage_id: stage.id, ...(lostReason ? { lost_reason: lostReason } : {}) })
      toast.success(`Lead movido para ${stage.name}`)
      setPending(null)
      setError(null)
    } catch (err) {
      const message = err instanceof ApiError ? err.message : 'Erro inesperado.'
      if (pending) setError(message)
      else toast.error(message)
    }
  }

  const move = (lead: Pick<Lead, 'id'> & { stage?: StageRef }, stage: StageRef | PipelineStage) => {
    if (lead.stage?.id === stage.id) return
    if (stage.kind === 'lost') {
      setError(null)
      setPending({ lead, stage })
    } else {
      void submit(lead, stage)
    }
  }

  return {
    move,
    pending,
    error,
    saving: save.isPending,
    confirmLost: (reason: string) => pending && submit(pending.lead, pending.stage, reason),
    cancel: () => setPending(null),
  }
}
