import { LogOut, Settings } from 'lucide-react'
import { useNavigate } from 'react-router'
import { useSession, useSignOut } from '@/features/auth/session'
import { initials } from '@/lib/format'
import { Popover } from './Popover'

export function UserMenu() {
  const { user, membership } = useSession()
  const signOut = useSignOut()
  const navigate = useNavigate()
  if (!user) return null

  return (
    <Popover
      align="right"
      label="Menu da conta"
      trigger={
        <span className="flex items-center gap-2 rounded-full p-0.5 hover:bg-slate-100">
          <span className="flex size-8 items-center justify-center rounded-full bg-brand-600 text-xs font-semibold text-white" aria-hidden="true">
            {initials(user.name)}
          </span>
        </span>
      }
    >
      {(close) => (
        <div className="w-60 py-1">
          <div className="px-3 py-2">
            <p className="truncate text-sm font-medium text-slate-900">{user.name}</p>
            <p className="truncate text-xs text-slate-500">{user.email}</p>
            {membership && <p className="mt-1 text-xs text-brand-700">{membership.role.name}</p>}
          </div>
          <div className="my-1 border-t border-slate-100" />
          <button type="button" role="menuitem" onClick={() => { close(); navigate('/configuracoes') }} className="flex w-full items-center gap-2 px-3 py-2 text-left text-sm hover:bg-slate-50">
            <Settings className="size-4 text-slate-500" aria-hidden="true" /> Configurações
          </button>
          <button
            type="button"
            role="menuitem"
            onClick={() => signOut.mutate(undefined, { onSettled: () => navigate('/entrar', { replace: true }) })}
            className="flex w-full items-center gap-2 px-3 py-2 text-left text-sm text-red-700 hover:bg-red-50"
          >
            <LogOut className="size-4" aria-hidden="true" /> Sair
          </button>
        </div>
      )}
    </Popover>
  )
}
