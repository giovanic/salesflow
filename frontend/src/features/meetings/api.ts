import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { api, toQuery } from '@/lib/api'
import type { Meeting, MeetingStatus } from '@/lib/types'

export type MeetingFilters = {
  upcoming?: 1
  status?: string
  from?: string
  to?: string
  booked_by_id?: string
  assigned_to_id?: string
  lead_id?: string
  page?: number
  per_page?: number
}

export const useMeetings = (filters: MeetingFilters, enabled = true) =>
  useQuery({ queryKey: ['meetings', filters], queryFn: () => api.list<Meeting>(`/meetings${toQuery(filters)}`), enabled })

export type MeetingInput = {
  id?: string
  lead_id?: string
  assigned_to_id?: string
  scheduled_at?: string
  duration_minutes?: number
  location?: string | null
  notes?: string | null
}

export type StatusInput = { id: string; status: Exclude<MeetingStatus, 'scheduled'>; outcome?: string; canceled_reason?: string }

// Reunião mexe no histórico do lead, nos indicadores e no acesso do executivo ao lead.
const AFFECTED = ['meetings', 'lead', 'leads', 'history', 'analytics', 'goals']

function useMeetingMutation<T>(mutationFn: (input: T) => Promise<Meeting>) {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn,
    onSuccess: () => Promise.all(AFFECTED.map((key) => queryClient.invalidateQueries({ queryKey: [key] }))),
  })
}

export const useSaveMeeting = () =>
  useMeetingMutation(({ id, ...input }: MeetingInput) => (id ? api.patch<Meeting>(`/meetings/${id}`, input) : api.post<Meeting>('/meetings', input)))

export const useChangeMeetingStatus = () =>
  useMeetingMutation(({ id, ...input }: StatusInput) => api.post<Meeting>(`/meetings/${id}/status`, input))
