import { useQuery } from '@tanstack/react-query'
import { api, toQuery } from '@/lib/api'
import type { AnalyticsSummary, ProductivityRow } from '@/lib/types'

export type ReportQuery = { from: string; to: string; team_id?: string; user_id?: string }

export const useAnalyticsSummary = (filters: ReportQuery) =>
  useQuery({ queryKey: ['analytics', 'summary', filters], queryFn: () => api.get<AnalyticsSummary>(`/analytics/summary${toQuery(filters)}`) })

export const useProductivity = (filters: ReportQuery) =>
  useQuery({ queryKey: ['analytics', 'productivity', filters], queryFn: () => api.get<ProductivityRow[]>(`/analytics/productivity${toQuery(filters)}`) })
