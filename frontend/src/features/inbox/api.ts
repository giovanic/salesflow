import { keepPreviousData, useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { meQueryKey } from '@/features/auth/session'
import { api, toQuery } from '@/lib/api'
import type { Conversation, Message } from '@/lib/types'

/** Novas mensagens chegam por webhook: a caixa de entrada consulta de novo a cada 30 s. */
const REFRESH_MS = 30_000

export type InboxFilters = { scope?: string; channel?: string; status?: string; unread?: string; page?: number; per_page?: number }

export type ReplyInput =
  | { body: string }
  | { template_name: string; template_language: string; template_params: string[] }

export const useConversations = (filters: InboxFilters) =>
  useQuery({
    queryKey: ['conversations', filters],
    queryFn: () => api.list<Conversation>(`/conversations${toQuery(filters)}`),
    placeholderData: keepPreviousData,
    refetchInterval: REFRESH_MS,
  })

/** Abrir a conversa zera as não lidas no servidor: a lista e o contador do menu são atualizados. */
export function useConversation(id: string | undefined) {
  const queryClient = useQueryClient()
  return useQuery({
    queryKey: ['conversation', id],
    queryFn: async () => {
      const conversation = await api.get<Conversation>(`/conversations/${id}`)
      void queryClient.invalidateQueries({ queryKey: ['conversations'] })
      void queryClient.invalidateQueries({ queryKey: meQueryKey })
      return conversation
    },
    enabled: Boolean(id),
    refetchInterval: REFRESH_MS,
  })
}

function useConversationMutation<TVariables, TResult>(id: string, mutationFn: (variables: TVariables) => Promise<TResult>) {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn,
    onSuccess: () => Promise.all([
      queryClient.invalidateQueries({ queryKey: ['conversation', id] }),
      queryClient.invalidateQueries({ queryKey: ['conversations'] }),
    ]),
  })
}

export const useReply = (id: string) =>
  useConversationMutation(id, (input: ReplyInput) => api.post<Message>(`/conversations/${id}/reply`, input))

export const useChangeConversationStatus = (id: string) =>
  useConversationMutation(id, (status: Conversation['status']) => api.post<Conversation>(`/conversations/${id}/status`, { status }))

export const useSimulate = (id: string) =>
  useConversationMutation(id, (input: { event: 'reply' | 'delivered' | 'failed'; body?: string }) =>
    api.post<Conversation>(`/conversations/${id}/simulate`, input))
