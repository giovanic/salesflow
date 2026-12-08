import { keepPreviousData, useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { api, toQuery } from '@/lib/api'
import type { AddLeadsResult, CadenceEnrollment, Campaign, CampaignStats, CampaignStatus, Conversation, EnrollmentStatus } from '@/lib/types'

/** Mexer em campanha ou inscrição muda resultados, a ficha do lead e o histórico. */
const KEYS = ['campaigns', 'cadence_enrollments', 'cadences', 'history', 'activities', 'lead']

function useInvalidating<TVariables, TResult>(mutationFn: (variables: TVariables) => Promise<TResult>) {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn,
    onSuccess: () => Promise.all(KEYS.map((key) => queryClient.invalidateQueries({ queryKey: [key] }))),
  })
}

export const useCampaigns = (filters: { status?: string; page?: number; per_page?: number } = {}) =>
  useQuery({
    queryKey: ['campaigns', filters],
    queryFn: () => api.list<Campaign>(`/campaigns${toQuery(filters)}`),
    placeholderData: keepPreviousData,
  })

export const useCampaign = (id: string) => useQuery({ queryKey: ['campaigns', 'detail', id], queryFn: () => api.get<Campaign>(`/campaigns/${id}`) })
export const useCampaignStats = (id: string) =>
  useQuery({ queryKey: ['campaigns', 'stats', id], queryFn: () => api.get<CampaignStats>(`/campaigns/${id}/stats`) })

export type CampaignInput = { id?: string; name: string; description: string | null; cadence_id?: string }

export const useSaveCampaign = () =>
  useInvalidating(({ id, ...input }: CampaignInput) =>
    id ? api.patch<Campaign>(`/campaigns/${id}`, input) : api.post<Campaign>('/campaigns', input))

export const useChangeCampaignStatus = () =>
  useInvalidating(({ id, status }: { id: string; status: CampaignStatus }) => api.post<Campaign>(`/campaigns/${id}/status`, { status }))

/** Prévia: não grava nada, então não invalida. */
export const usePreviewLeads = () =>
  useMutation({
    mutationFn: ({ id, leadIds }: { id: string; leadIds: string[] }) =>
      api.post<AddLeadsResult>(`/campaigns/${id}/preview_leads`, { lead_ids: leadIds }),
  })

export const useAddLeads = () =>
  useInvalidating(({ id, leadIds }: { id: string; leadIds: string[] }) =>
    api.post<AddLeadsResult>(`/campaigns/${id}/add_leads`, { lead_ids: leadIds }))

export const useEnrollments = (filters: { campaign_id?: string; lead_id?: string; status?: string; page?: number; per_page?: number }) =>
  useQuery({
    queryKey: ['cadence_enrollments', filters],
    queryFn: () => api.list<CadenceEnrollment>(`/cadence_enrollments${toQuery(filters)}`),
    placeholderData: keepPreviousData,
  })

export const useChangeEnrollmentStatus = () =>
  useInvalidating(({ id, status }: { id: string; status: EnrollmentStatus }) =>
    api.post<CadenceEnrollment>(`/cadence_enrollments/${id}/status`, { status }))

export type CallOutcome = 'answered' | 'no_answer' | 'voicemail' | 'wrong_number' | 'do_not_call'

export const useLogCall = () =>
  useInvalidating(({ leadId, ...input }: { leadId: string; outcome: CallOutcome; notes: string | null; task_id?: string }) =>
    api.post(`/leads/${leadId}/calls`, input))

export const useContactConversations = (contactId: string | undefined, enabled = true) =>
  useQuery({
    queryKey: ['conversations', 'contact', contactId],
    queryFn: () => api.list<Conversation>(`/conversations${toQuery({ contact_id: contactId, per_page: 10 })}`),
    enabled: enabled && Boolean(contactId),
  })
