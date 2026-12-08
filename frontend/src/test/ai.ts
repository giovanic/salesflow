import type { Lead } from '@/lib/types'
import type { AiRequest } from '@/features/ai/types'

export const buildAiRequest = <R = Record<string, unknown>>(overrides: Partial<AiRequest<R>> = {}): AiRequest<R> => ({
  id: 'r1', feature: 'lead_summary', status: 'succeeded', error_code: null, result: null, params: {},
  lead_id: 'l1', conversation_id: null, meeting_id: null, cadence_id: null, reused: false, credits: 0.12,
  feedback: null, feedback_comment: null, applied_at: null, applied_action: null,
  created_at: '2026-12-08T13:00:00Z', finished_at: '2026-12-08T13:00:05Z',
  ...overrides,
})

export const buildLead = (overrides: Partial<Lead> = {}): Lead => ({
  id: 'l1', name: 'Rita Alfa', status: 'open',
  contact: { id: 'c1', name: 'Rita Alfa', email: 'rita@cliente.com.br', phone: '(11) 98888-7777', job_title: 'Diretora' },
  company: null, stage: { id: 's1', name: 'Novo', kind: 'open', color: 'slate' }, owner: { id: 'u1', name: 'Ana Souza' },
  source: null, estimated_value: null, lost_reason: null, notes: null, tags: [], stage_changed_at: '2026-12-01T10:00:00Z',
  last_activity_at: null, can_edit: true, created_at: '2026-12-01T10:00:00Z', updated_at: '2026-12-01T10:00:00Z',
  ...overrides,
})
