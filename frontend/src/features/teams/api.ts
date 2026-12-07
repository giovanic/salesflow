import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { meQueryKey } from '@/features/auth/session'
import { api, toQuery } from '@/lib/api'
import type { Goal, Metric, MetricKey, Team } from '@/lib/types'
import type { GoalPeriod } from './periods'

/** Equipes mudam a distribuição automática (exposta em /me) e o progresso das metas. */
const TEAM_KEYS = ['teams', 'goals', 'analytics', meQueryKey[0]]

function useInvalidating<TVariables, TResult>(mutationFn: (variables: TVariables) => Promise<TResult>, invalidate = TEAM_KEYS) {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn,
    onSuccess: () => Promise.all(invalidate.map((key) => queryClient.invalidateQueries({ queryKey: [key] }))),
  })
}

export const useTeams = (enabled = true) => useQuery({ queryKey: ['teams'], queryFn: () => api.get<Team[]>('/teams'), enabled })

export type TeamInput = {
  id?: string
  name?: string
  description?: string | null
  manager_id?: string | null
  auto_assign?: boolean
  default?: boolean
  members?: Array<{ user_id: string; receives_leads: boolean }>
}

export const useSaveTeam = () =>
  useInvalidating(({ id, ...input }: TeamInput) => (id ? api.patch<Team>(`/teams/${id}`, input) : api.post<Team>('/teams', input)))
export const useDeleteTeam = () => useInvalidating((id: string) => api.delete(`/teams/${id}`))

export const useMetrics = () =>
  useQuery({ queryKey: ['analytics', 'metrics'], queryFn: () => api.get<Metric[]>('/analytics/metrics'), staleTime: Infinity })

export const useGoals = (period: GoalPeriod, startsOn: string, enabled = true) =>
  useQuery({
    queryKey: ['goals', period, startsOn],
    queryFn: () => api.get<Goal[]>(`/goals${toQuery({ period, starts_on: startsOn })}`),
    enabled,
  })

export type GoalInput = {
  metric: MetricKey
  period: GoalPeriod
  starts_on: string
  target: number
  user_id?: string
  team_id?: string
}

export const useSaveGoal = () =>
  useInvalidating((input: GoalInput & { id?: string }) =>
    input.id ? api.patch<Goal>(`/goals/${input.id}`, { target: input.target }) : api.post<Goal>('/goals', input))
export const useDeleteGoal = () => useInvalidating((id: string) => api.delete(`/goals/${id}`))
export const useCopyGoals = () =>
  useInvalidating((input: { period: GoalPeriod; starts_on: string }) => api.post<{ copied: number }>('/goals/copy_previous', input))
