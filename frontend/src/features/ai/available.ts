import { useSession } from '@/features/auth/session'

/** A pessoa pode usar o Copilot: tem `ai.use` e a IA está ligada na organização. */
export function useAiAvailable() {
  const { can, organization } = useSession()
  return can('ai.use') && Boolean(organization?.ai_enabled)
}
