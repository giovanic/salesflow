import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { api, toQuery } from '@/lib/api'
import type { Cadence, CadencePreviewStep, CadenceStep, WhatsappTemplate } from '@/lib/types'

const KEY = ['cadences']

function useInvalidating<TVariables, TResult>(mutationFn: (variables: TVariables) => Promise<TResult>) {
  const queryClient = useQueryClient()
  return useMutation({ mutationFn, onSuccess: () => queryClient.invalidateQueries({ queryKey: KEY }) })
}

export const useCadences = (filters: { status?: string } = {}, enabled = true) =>
  useQuery({ queryKey: [...KEY, filters], queryFn: () => api.get<Cadence[]>(`/cadences${toQuery(filters)}`), enabled })

export const useCadence = (id: string, enabled = true) =>
  useQuery({ queryKey: [...KEY, 'detail', id], queryFn: () => api.get<Cadence>(`/cadences/${id}`), enabled })

export type CadenceInput = Pick<Cadence, 'name' | 'description' | 'status' | 'send_days' | 'send_start_minute' | 'send_end_minute' | 'stop_on_meeting'> & {
  id?: string
  steps?: CadenceStep[]
}

export const useSaveCadence = () =>
  useInvalidating(({ id, ...input }: CadenceInput) =>
    id ? api.patch<Cadence>(`/cadences/${id}`, input) : api.post<Cadence>('/cadences', input))

export const useDuplicateCadence = () => useInvalidating((id: string) => api.post<Cadence>(`/cadences/${id}/duplicate`))
export const useDeleteCadence = () => useInvalidating((id: string) => api.delete(`/cadences/${id}`))

export const usePreviewCadence = () =>
  useMutation({
    mutationFn: ({ id, leadId }: { id: string; leadId: string }) =>
      api.post<CadencePreviewStep[]>(`/cadences/${id}/preview`, { lead_id: leadId }),
  })

export const useWhatsappTemplates = (enabled = true) =>
  useQuery({ queryKey: ['whatsapp_templates'], queryFn: () => api.get<WhatsappTemplate[]>('/whatsapp_templates'), enabled })
