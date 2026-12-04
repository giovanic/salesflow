import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { api, toQuery } from '@/lib/api'
import type { Invitation, Membership, PermissionGroup, Role } from '@/lib/types'

export const keys = {
  memberships: (page: number) => ['memberships', page] as const,
  invitations: ['invitations'] as const,
  roles: ['roles'] as const,
  permissions: ['permissions'] as const,
}

export const useMemberships = (page: number) =>
  useQuery({ queryKey: keys.memberships(page), queryFn: () => api.list<Membership>(`/memberships${toQuery({ page, per_page: 25 })}`) })

export const useInvitations = (enabled = true) =>
  useQuery({ queryKey: keys.invitations, queryFn: () => api.list<Invitation>('/invitations?per_page=100'), enabled })

export const useRoles = () => useQuery({ queryKey: keys.roles, queryFn: () => api.get<Role[]>('/roles') })

export const usePermissionCatalog = () =>
  useQuery({ queryKey: keys.permissions, queryFn: () => api.get<PermissionGroup[]>('/permissions'), staleTime: Infinity })

function useInvalidating<TVariables, TResult>(mutationFn: (variables: TVariables) => Promise<TResult>, invalidate: string[]) {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn,
    onSuccess: () => Promise.all(invalidate.map((key) => queryClient.invalidateQueries({ queryKey: [key] }))),
  })
}

export const useInvite = () =>
  useInvalidating((input: { email: string; role_id: string }) => api.post<Invitation>('/invitations', input), ['invitations'])
export const useResendInvitation = () => useInvalidating((id: string) => api.post(`/invitations/${id}/resend`), ['invitations'])
export const useRevokeInvitation = () => useInvalidating((id: string) => api.delete(`/invitations/${id}`), ['invitations'])
export const useUpdateMembership = () =>
  useInvalidating(
    ({ id, ...input }: { id: string; role_id?: string; status?: string }) => api.patch<Membership>(`/memberships/${id}`, input),
    ['memberships', 'roles'],
  )
export const useRemoveMembership = () => useInvalidating((id: string) => api.delete(`/memberships/${id}`), ['memberships', 'roles'])

export const useSaveRole = () =>
  useInvalidating(
    ({ id, ...input }: { id?: string; name: string; description?: string; permissions: string[] }) =>
      id ? api.patch<Role>(`/roles/${id}`, input) : api.post<Role>('/roles', input),
    ['roles'],
  )
export const useDeleteRole = () => useInvalidating((id: string) => api.delete(`/roles/${id}`), ['roles'])
