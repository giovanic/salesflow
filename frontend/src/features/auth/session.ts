import { useMutation, useQuery, useQueryClient, type QueryClient } from '@tanstack/react-query'
import { api, ApiError } from '@/lib/api'
import type { Me } from '@/lib/types'

export const meQueryKey = ['me'] as const

async function fetchMe(): Promise<Me | null> {
  try {
    return await api.get<Me>('/me')
  } catch (error) {
    if (error instanceof ApiError && error.status === 401) return null
    throw error
  }
}

/** Estado da sessão vindo do servidor: fonte única de verdade para usuário, organização e permissões. */
export function useMe() {
  return useQuery({ queryKey: meQueryKey, queryFn: fetchMe, retry: false, staleTime: 60_000 })
}

export function useSession() {
  const { data: me } = useMe()
  const permissions = new Set(me?.membership?.permissions ?? [])
  return {
    me: me ?? null,
    user: me?.user ?? null,
    organization: me?.current_organization ?? null,
    membership: me?.membership ?? null,
    can: (permission: string) => permissions.has(permission),
    canAny: (list: string[]) => list.some((permission) => permissions.has(permission)),
  }
}

/**
 * Troca de usuário ou de organização: descarta todo cache de dados da organização anterior
 * para nunca exibir dados de um tenant no contexto de outro.
 */
export function replaceSession(queryClient: QueryClient, me: Me | null) {
  queryClient.removeQueries({ predicate: (query) => query.queryKey[0] !== meQueryKey[0] })
  queryClient.setQueryData(meQueryKey, me)
}

function useSessionMutation<TVariables>(mutationFn: (variables: TVariables) => Promise<Me>) {
  const queryClient = useQueryClient()
  return useMutation({ mutationFn, onSuccess: (me) => replaceSession(queryClient, me) })
}

export type SignInInput = { email: string; password: string }
export type SignUpInput = { name: string; email: string; password: string }
export type OrganizationInput = {
  name: string
  segment?: string
  company_size?: string
  document?: string
  timezone?: string
}

export const useSignIn = () => useSessionMutation((input: SignInInput) => api.post<Me>('/auth/sign_in', input))
export const useSignUp = () => useSessionMutation((input: SignUpInput) => api.post<Me>('/auth/sign_up', input))
export const useSwitchOrganization = () =>
  useSessionMutation((organizationId: string) => api.put<Me>('/session', { organization_id: organizationId }))
export const useCreateOrganization = () =>
  useSessionMutation((input: OrganizationInput) => api.post<Me>('/organizations', input))
export const useAcceptInvitation = () =>
  useSessionMutation((token: string) => api.post<Me>(`/invitation_tokens/${encodeURIComponent(token)}/accept`))

export function useSignOut() {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn: () => api.delete('/auth/sign_out'),
    onSettled: () => replaceSession(queryClient, null),
  })
}
