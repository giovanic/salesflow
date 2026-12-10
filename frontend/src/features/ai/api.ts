import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { api, toQuery } from '@/lib/api'
import { OPEN_STATUSES, type AiFeature, type AiRequest, type AiSettings, type AiSubject, type AiUsage } from './types'

const POLL_MS = 1500

/** Último pedido da pessoa para o recurso e o registro (ou null). */
export const useLatestAiRequest = (filters: { feature: AiFeature } & AiSubject) =>
  useQuery({
    queryKey: ['ai_requests', 'latest', filters],
    queryFn: () => api.get<AiRequest[]>(`/ai_requests${toQuery({ ...filters, latest: 1 })}`).then((list) => list[0] ?? null),
  })

/** Um pedido; consulta de novo a cada 1,5 s enquanto está na fila ou em execução. */
export const useAiRequest = (id: string | undefined) =>
  useQuery({
    queryKey: ['ai_request', id],
    queryFn: () => api.get<AiRequest>(`/ai_requests/${id}`),
    enabled: Boolean(id),
    refetchInterval: (query) => (query.state.data && OPEN_STATUSES.includes(query.state.data.status) ? POLL_MS : false),
  })

export type CreateAiRequestInput = { feature: AiFeature; params?: Record<string, unknown>; force?: boolean } & AiSubject

function useStoringRequest<T>(mutationFn: (input: T) => Promise<AiRequest>) {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn,
    onSuccess: (request) => {
      queryClient.setQueryData(['ai_request', request.id], request)
      return queryClient.invalidateQueries({ queryKey: ['ai_requests'] })
    },
  })
}

export const useCreateAiRequest = () => useStoringRequest((input: CreateAiRequestInput) => api.post<AiRequest>('/ai_requests', input))

export const useAiFeedback = () =>
  useStoringRequest(({ id, ...input }: { id: string; rating: 'useful' | 'not_useful'; comment?: string }) =>
    api.post<AiRequest>(`/ai_requests/${id}/feedback`, input))

/** Registra que a pessoa usou a sugestão (não muda nada no CRM). */
export const useAiApplied = () =>
  useStoringRequest(({ id, applied_action }: { id: string; applied_action: string }) =>
    api.post<AiRequest>(`/ai_requests/${id}/applied`, { applied_action }))

export const useAiSettings = (enabled = true) =>
  useQuery({ queryKey: ['ai_settings'], queryFn: () => api.get<AiSettings>('/ai_settings'), enabled })

export const useUpdateAiSettings = () => {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn: (input: Partial<Pick<AiSettings, 'enabled' | 'monthly_credit_limit' | 'user_daily_limit'>> & { accept_terms?: boolean }) =>
      api.patch<AiSettings>('/ai_settings', input),
    onSuccess: (settings) => {
      queryClient.setQueryData(['ai_settings'], settings)
      return queryClient.invalidateQueries({ queryKey: ['me'] })
    },
  })
}

export const useAiUsage = (month?: string) =>
  useQuery({ queryKey: ['ai_usage', month], queryFn: () => api.get<AiUsage>(`/ai_usage${toQuery({ month })}`) })

/** Histórico de pedidos (os da pessoa; a política do servidor decide o alcance), do mais recente. */
export const useAiRequests = (filters: { feature?: AiFeature; page: number }) =>
  useQuery({
    queryKey: ['ai_requests', 'list', filters],
    queryFn: () => api.list<AiRequest>(`/ai_requests${toQuery({ ...filters, per_page: 25 })}`),
  })
