import { keepPreviousData, useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { api, toQuery } from '@/lib/api'
import type { ConsentChannel, PrivacyIncident, PrivacyMatch, PrivacyRequest, RetentionSettings, Suppression } from '@/lib/types'

const KEY = ['suppressions']

function useInvalidating<TVariables, TResult>(mutationFn: (variables: TVariables) => Promise<TResult>) {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn,
    onSuccess: () => Promise.all([KEY, ['contact']].map((queryKey) => queryClient.invalidateQueries({ queryKey }))),
  })
}

export const useSuppressions = (filters: { q?: string; page: number }) =>
  useQuery({
    queryKey: [...KEY, filters],
    queryFn: () => api.list<Suppression>(`/suppressions${toQuery({ q: filters.q, page: filters.page, per_page: 50 })}`),
    placeholderData: keepPreviousData,
  })

export const useAddSuppression = () =>
  useInvalidating((input: { channel: ConsentChannel; address: string; notes: string | null }) =>
    api.post<Suppression>('/suppressions', input))

/** Remover exige motivo (vai para a auditoria). */
export const useRemoveSuppression = () =>
  useInvalidating(({ id, reason }: { id: string; reason: string }) => api.delete(`/suppressions/${id}${toQuery({ reason })}`))

// --- Solicitações de titulares --------------------------------------------------------------

const REQUESTS = ['privacy_requests']
const REPORT_POLL_MS = 1500

export const usePrivacyRequests = (filters: { status?: string; kind?: string; overdue?: string; page: number }) =>
  useQuery({
    queryKey: [...REQUESTS, filters],
    queryFn: () => api.list<PrivacyRequest>(`/privacy_requests${toQuery(filters)}`),
    placeholderData: keepPreviousData,
  })

/** `staleReport` é a validade do relatório antes do pedido (null se não havia): consulta de novo até ela mudar. */
export const usePrivacyRequest = (id: string, staleReport?: string | null) =>
  useQuery({
    queryKey: ['privacy_request', id],
    queryFn: () => api.get<PrivacyRequest>(`/privacy_requests/${id}`),
    refetchInterval: (query) => (staleReport !== undefined && query.state.data?.report_expires_at === staleReport ? REPORT_POLL_MS : false),
  })

export const usePrivacyMatches = (id: string, enabled: boolean) =>
  useQuery({
    queryKey: ['privacy_request', id, 'matches'],
    queryFn: () => api.get<{ contacts: PrivacyMatch[]; suppressions_count: number }>(`/privacy_requests/${id}/matches`),
    enabled,
  })

export type PrivacyRequestInput = {
  kind: PrivacyRequest['kind']
  subject_name: string
  subject_email: string | null
  subject_phone: string | null
  received_at: string
  received_via: PrivacyRequest['received_via']
  notes: string | null
}

/** Anonimizar ou bloquear muda contato, leads, conversas, descadastros e o contador do menu: tudo é consultado de novo. */
function useRequestMutation<TVariables, TResult>(mutationFn: (variables: TVariables) => Promise<TResult>) {
  const queryClient = useQueryClient()
  return useMutation({ mutationFn, onSuccess: () => queryClient.invalidateQueries() })
}

export const useCreatePrivacyRequest = () =>
  useRequestMutation((input: PrivacyRequestInput) => api.post<PrivacyRequest>('/privacy_requests', input))

/** Ações da página da solicitação: `POST /privacy_requests/:id/:action`. */
export const usePrivacyRequestAction = <TResult = PrivacyRequest>(id: string, action: string) =>
  useRequestMutation((body?: Record<string, unknown>) => api.post<TResult>(`/privacy_requests/${id}/${action}`, body))

export const useSelectContacts = (id: string) =>
  useRequestMutation((contactIds: string[]) => api.put<PrivacyRequest>(`/privacy_requests/${id}/contacts`, { contact_ids: contactIds }))

// --- Incidentes e retenção ------------------------------------------------------------------

const INCIDENTS = ['privacy_incidents']

export const usePrivacyIncidents = (page: number) =>
  useQuery({
    queryKey: [...INCIDENTS, page],
    queryFn: () => api.list<PrivacyIncident>(`/privacy_incidents${toQuery({ page })}`),
    placeholderData: keepPreviousData,
  })

export type PrivacyIncidentInput = Omit<PrivacyIncident,
  'id' | 'notification_due_on' | 'notification_pending' | 'closed_at' | 'created_by' | 'created_at'>

export function useSavePrivacyIncident() {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn: ({ id, ...input }: PrivacyIncidentInput & { id?: string }) =>
      id ? api.put<PrivacyIncident>(`/privacy_incidents/${id}`, input) : api.post<PrivacyIncident>('/privacy_incidents', input),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: INCIDENTS }),
  })
}

export type RetentionInput = Pick<RetentionSettings, 'ai_results_days' | 'message_bodies_months' | 'inactive_contacts_months'>

const RETENTION = ['retention_settings']

/** Com `draft`, a prévia é a dos valores ainda não salvos. */
export const useRetentionSettings = (draft?: Record<string, string>) =>
  useQuery({
    queryKey: [...RETENTION, draft ?? null],
    queryFn: () => api.get<RetentionSettings>(`/retention_settings${draft ? `?${new URLSearchParams(draft)}` : ''}`),
    placeholderData: keepPreviousData,
  })

export function useUpdateRetention() {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn: (input: RetentionInput & { accept?: true }) => api.put<RetentionSettings>('/retention_settings', input),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: RETENTION }),
  })
}

export const channelLabels: Record<ConsentChannel, string> = { email: 'E-mail', whatsapp: 'WhatsApp', phone: 'Telefone' }

export const suppressionReasons: Record<Suppression['reason'], string> = {
  unsubscribed: 'Descadastro pelo link',
  bounced: 'E-mail devolvido (bounce)',
  complained: 'Marcou como spam',
  manual: 'Incluído manualmente',
  whatsapp_opt_out: 'Pediu para sair pelo WhatsApp',
  erasure: 'Exclusão a pedido do titular',
}
