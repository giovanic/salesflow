import { keepPreviousData, useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { api, toQuery } from '@/lib/api'
import type {
  Activity, Company, Contact, DataExport, DataImport, HistoryEvent, ImportKind, ImportOptions, Lead, Membership,
  PipelineStage, Tag,
} from '@/lib/types'

export type Filters = Record<string, string | number | undefined>

/** Tudo o que muda quando um registro do CRM é salvo (listas, detalhes, contagens e históricos). */
const CRM_KEYS = ['companies', 'company', 'contacts', 'contact', 'leads', 'lead', 'pipeline_stages', 'history', 'activities', 'tags']

function useInvalidating<TVariables, TResult>(mutationFn: (variables: TVariables) => Promise<TResult>, invalidate = CRM_KEYS) {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn,
    onSuccess: () => Promise.all(invalidate.map((key) => queryClient.invalidateQueries({ queryKey: [key] }))),
  })
}

// --- Empresas, contatos e leads -------------------------------------------------------------

export const useCompanies = (filters: Filters, enabled = true) =>
  useQuery({ queryKey: ['companies', filters], queryFn: () => api.list<Company>(`/companies${toQuery(filters)}`), placeholderData: keepPreviousData, enabled })
export const useCompany = (id: string) => useQuery({ queryKey: ['company', id], queryFn: () => api.get<Company>(`/companies/${id}`) })

export const useContacts = (filters: Filters, enabled = true) =>
  useQuery({ queryKey: ['contacts', filters], queryFn: () => api.list<Contact>(`/contacts${toQuery(filters)}`), placeholderData: keepPreviousData, enabled })
export const useContact = (id: string) => useQuery({ queryKey: ['contact', id], queryFn: () => api.get<Contact>(`/contacts/${id}`) })

export const useLeads = (filters: Filters, enabled = true) =>
  useQuery({ queryKey: ['leads', filters], queryFn: () => api.list<Lead>(`/leads${toQuery(filters)}`), placeholderData: keepPreviousData, enabled })
export const useLead = (id: string) => useQuery({ queryKey: ['lead', id], queryFn: () => api.get<Lead>(`/leads/${id}`) })

export type CompanyInput = Partial<Omit<Company, 'id' | 'tags' | 'created_at' | 'updated_at'>> & { tags?: string[] }
export type ContactInput = Partial<Pick<Contact, 'name' | 'email' | 'phone' | 'job_title' | 'linkedin_url' | 'notes' | 'source' | 'legal_basis'>> & {
  company_id?: string | null
  tags?: string[]
}
export type LeadInput = {
  contact_id?: string | null
  company_id?: string | null
  contact?: ContactInput
  company?: CompanyInput
  pipeline_stage_id?: string
  owner_id?: string | null
  auto_assign?: boolean
  source?: string | null
  estimated_value?: number | null
  lost_reason?: string | null
  notes?: string | null
  tags?: string[]
}

const save = <T,>(resource: string) => ({ id, ...input }: { id?: string } & Record<string, unknown>) =>
  id ? api.patch<T>(`/${resource}/${id}`, input) : api.post<T>(`/${resource}`, input)

export const useSaveCompany = () => useInvalidating((input: CompanyInput & { id?: string }) => save<Company>('companies')(input))
export const useSaveContact = () => useInvalidating((input: ContactInput & { id?: string }) => save<Contact>('contacts')(input))
export const useSaveLead = () => useInvalidating((input: LeadInput & { id?: string }) => save<Lead>('leads')(input))
export const useDeleteRecord = (resource: 'companies' | 'contacts' | 'leads') =>
  useInvalidating((id: string) => api.delete(`/${resource}/${id}`))

// --- Atividades e histórico ----------------------------------------------------------------

export type Target = { lead_id: string } | { contact_id: string } | { company_id: string }

export const useActivities = (target: Target, page = 1) =>
  useQuery({ queryKey: ['activities', target, page], queryFn: () => api.list<Activity>(`/activities${toQuery({ ...target, page, per_page: 50 })}`) })

export type ActivityInput = {
  kind?: Activity['kind']
  subject?: string
  body?: string | null
  outcome?: string | null
  occurred_at?: string
  due_at?: string | null
  completed?: boolean
}
/** Minhas tarefas abertas, das atrasadas para as que vencem depois (dashboard). */
export const useMyOpenTasks = (enabled = true) =>
  useQuery({ queryKey: ['activities', 'mine'], queryFn: () => api.list<Activity>('/activities?mine=true&per_page=6'), enabled })

export const useCreateActivity = () => useInvalidating((input: ActivityInput & Target) => api.post<Activity>('/activities', input))
export const useUpdateActivity = () =>
  useInvalidating(({ id, ...input }: ActivityInput & { id: string }) => api.patch<Activity>(`/activities/${id}`, input))
export const useDeleteActivity = () => useInvalidating((id: string) => api.delete(`/activities/${id}`))

export const useHistory = (resource: 'companies' | 'contacts' | 'leads', id: string, page = 1) =>
  useQuery({ queryKey: ['history', resource, id, page], queryFn: () => api.list<HistoryEvent>(`/${resource}/${id}/history${toQuery({ page, per_page: 50 })}`) })

// --- Pipeline, tags e membros --------------------------------------------------------------

export const usePipelineStages = () =>
  useQuery({ queryKey: ['pipeline_stages'], queryFn: () => api.get<PipelineStage[]>('/pipeline_stages') })
export const useSaveStage = () =>
  useInvalidating(({ id, ...input }: { id?: string; name?: string; kind?: string; color?: string }) =>
    id ? api.patch<PipelineStage>(`/pipeline_stages/${id}`, input) : api.post<PipelineStage>('/pipeline_stages', input))
export const useDeleteStage = () =>
  useInvalidating(({ id, move_to_id }: { id: string; move_to_id?: string }) =>
    api.delete(`/pipeline_stages/${id}${toQuery({ move_to_id })}`))
export const useReorderStages = () => useInvalidating((ids: string[]) => api.put<PipelineStage[]>('/pipeline_stages/reorder', { ids }))

export const useTags = (enabled = true) => useQuery({ queryKey: ['tags'], queryFn: () => api.get<Tag[]>('/tags'), enabled })
export const useSaveTag = () =>
  useInvalidating(({ id, ...input }: { id?: string; name?: string; color?: string }) =>
    id ? api.patch<Tag>(`/tags/${id}`, input) : api.post<Tag>('/tags', input))
export const useDeleteTag = () => useInvalidating((id: string) => api.delete(`/tags/${id}`))

export type AssignResult = { assigned: number; by_owner: Array<{ user_id: string; name: string; count: number }> }

/** Distribuição em lote: a uma pessoa (`owner_id`) ou repartida numa equipe (`team_id`). */
export const useAssignLeads = () =>
  useInvalidating(
    (input: { lead_ids: string[]; owner_id?: string; team_id?: string }) => api.post<AssignResult>('/leads/assignments', input),
    [...CRM_KEYS, 'analytics', 'teams'],
  )

/** Membros ativos, para escolher o responsável de um lead. */
export const useActiveMembers = (enabled = true) =>
  useQuery({
    queryKey: ['memberships', 'active'],
    queryFn: () => api.list<Membership>('/memberships?status=active&per_page=100'),
    select: (result) => result.data.map((membership) => membership.user),
    enabled,
    staleTime: 60_000,
  })

// --- Importação e exportação ---------------------------------------------------------------

export const useImports = (page: number) =>
  useQuery({ queryKey: ['data_imports', page], queryFn: () => api.list<DataImport>(`/data_imports${toQuery({ page })}`) })

/** Acompanha a importação; consulta de 2 em 2 segundos enquanto ela está na fila ou rodando. */
export const useImport = (id: string | undefined) =>
  useQuery({
    queryKey: ['data_import', id],
    queryFn: () => api.get<DataImport>(`/data_imports/${id}`),
    enabled: Boolean(id),
    refetchInterval: (query) => (['queued', 'processing'].includes(query.state.data?.status ?? '') ? 2000 : false),
  })

export function useUploadImport() {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn: ({ kind, file, idempotencyKey }: { kind: ImportKind; file: File; idempotencyKey: string }) => {
      const form = new FormData()
      form.append('kind', kind)
      form.append('file', file)
      return api.upload<DataImport>('/data_imports', form, { 'Idempotency-Key': idempotencyKey })
    },
    onSuccess: (data) => {
      queryClient.setQueryData(['data_import', data.id], data)
      return queryClient.invalidateQueries({ queryKey: ['data_imports'] })
    },
  })
}

export function useConfigureImport() {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn: ({ id, mapping, options }: { id: string; mapping: Array<string | null>; options: ImportOptions }) =>
      api.patch<DataImport>(`/data_imports/${id}`, { mapping, options }),
    onSuccess: (data) => queryClient.setQueryData(['data_import', data.id], (old: DataImport | undefined) => ({ ...old, ...data })),
  })
}

export const useStartImport = () =>
  useInvalidating((id: string) => api.post<DataImport>(`/data_imports/${id}/start`), ['data_import', 'data_imports', ...CRM_KEYS])

export const useExports = (page: number) =>
  useQuery({
    queryKey: ['data_exports', page],
    queryFn: () => api.list<DataExport>(`/data_exports${toQuery({ page })}`),
    refetchInterval: (query) => (query.state.data?.data.some((item) => ['queued', 'processing'].includes(item.status)) ? 2000 : false),
  })

export const useCreateExport = () =>
  useInvalidating((input: { resource: ImportKind; filters: Filters }) => api.post<DataExport>('/data_exports', input), ['data_exports'])
