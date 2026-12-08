import { keepPreviousData, useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { api, toQuery } from '@/lib/api'
import type { ConsentChannel, Suppression } from '@/lib/types'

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

export const channelLabels: Record<ConsentChannel, string> = { email: 'E-mail', whatsapp: 'WhatsApp', phone: 'Telefone' }

export const suppressionReasons: Record<Suppression['reason'], string> = {
  unsubscribed: 'Descadastro pelo link',
  bounced: 'E-mail devolvido (bounce)',
  complained: 'Marcou como spam',
  manual: 'Incluído manualmente',
  whatsapp_opt_out: 'Pediu para sair pelo WhatsApp',
}
