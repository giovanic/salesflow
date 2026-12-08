import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { api } from '@/lib/api'
import type { ChannelAccount, ChannelKind, ChannelProvider } from '@/lib/types'

const KEY = ['channel_accounts']

function useInvalidating<TVariables, TResult>(mutationFn: (variables: TVariables) => Promise<TResult>) {
  const queryClient = useQueryClient()
  return useMutation({ mutationFn, onSuccess: () => queryClient.invalidateQueries({ queryKey: KEY }) })
}

export const useChannelAccounts = (enabled = true) =>
  useQuery({ queryKey: KEY, queryFn: () => api.get<ChannelAccount[]>('/channel_accounts'), enabled })

/** Senhas e tokens só vão quando preenchidos: editar sem eles mantém os atuais. */
export type ChannelAccountInput = {
  id?: string
  channel?: ChannelKind
  provider?: ChannelProvider
  name: string
  default: boolean
  daily_limit?: number
  settings: Record<string, string | number | null>
  smtp_password?: string
  imap_password?: string
  access_token?: string
  app_secret?: string
}

export const useSaveChannelAccount = () =>
  useInvalidating(({ id, ...input }: ChannelAccountInput) =>
    id ? api.patch<ChannelAccount>(`/channel_accounts/${id}`, input) : api.post<ChannelAccount>('/channel_accounts', input))

export const useDeleteChannelAccount = () => useInvalidating((id: string) => api.delete(`/channel_accounts/${id}`))
export const useTestChannelAccount = () =>
  useInvalidating((id: string) => api.post<ChannelAccount>(`/channel_accounts/${id}/test`))
export const useSyncTemplates = () =>
  useInvalidating((id: string) => api.post<ChannelAccount>(`/channel_accounts/${id}/sync_templates`))

export const providerLabels: Record<ChannelProvider, string> = {
  sandbox: 'Sandbox (testes, não envia de verdade)',
  smtp_imap: 'SMTP + IMAP',
  whatsapp_cloud: 'WhatsApp Cloud API (Meta)',
}

export const accountStatus: Record<ChannelAccount['status'], { label: string; tone: 'success' | 'danger' | 'neutral' }> = {
  active: { label: 'Ativa', tone: 'success' },
  error: { label: 'Com erro', tone: 'danger' },
  disabled: { label: 'Desativada', tone: 'neutral' },
}

/** Mantém só os campos com valor (strings vazias não sobrescrevem segredos). */
export const filledSecrets = (secrets: Record<string, string>) =>
  Object.fromEntries(Object.entries(secrets).filter(([, value]) => value.trim() !== ''))
