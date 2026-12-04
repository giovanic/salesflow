import { Building2, ChevronsUpDown, Plus } from 'lucide-react'
import { useNavigate } from 'react-router'
import { useSession, useSwitchOrganization } from '@/features/auth/session'
import { toast } from '@/stores/toast'
import { Popover } from './Popover'

export function OrganizationSwitcher() {
  const { me, organization } = useSession()
  const switchOrganization = useSwitchOrganization()
  const navigate = useNavigate()
  if (!me || !organization) return null

  const select = async (id: string, close: () => void) => {
    close()
    if (id === organization.id) return
    try {
      const next = await switchOrganization.mutateAsync(id)
      navigate('/')
      toast.success(`Agora em ${next.current_organization?.name}`)
    } catch {
      toast.error('Não foi possível trocar de organização.')
    }
  }

  return (
    <Popover
      label="Trocar organização"
      trigger={
        <span className="flex items-center gap-2 rounded-lg px-2 py-1.5 text-sm font-medium text-slate-800 hover:bg-slate-100">
          <Building2 className="size-4 text-slate-500" aria-hidden="true" />
          <span className="max-w-48 truncate">{organization.name}</span>
          <ChevronsUpDown className="size-3.5 text-slate-400" aria-hidden="true" />
        </span>
      }
    >
      {(close) => (
        <div className="w-64 py-1">
          <p className="px-3 py-1.5 text-xs font-medium text-slate-500">Suas organizações</p>
          {me.organizations.map((item) => (
            <button
              key={item.id}
              type="button"
              role="menuitemradio"
              aria-checked={item.id === organization.id}
              onClick={() => select(item.id, close)}
              className="flex w-full items-center justify-between px-3 py-2 text-left text-sm hover:bg-slate-50"
            >
              <span className="truncate">{item.name}</span>
              <span className="ml-2 text-xs text-slate-400">{item.role.name}</span>
            </button>
          ))}
          <div className="my-1 border-t border-slate-100" />
          <button
            type="button"
            role="menuitem"
            onClick={() => { close(); navigate('/onboarding?nova=1') }}
            className="flex w-full items-center gap-2 px-3 py-2 text-left text-sm text-brand-700 hover:bg-slate-50"
          >
            <Plus className="size-4" aria-hidden="true" /> Nova organização
          </button>
        </div>
      )}
    </Popover>
  )
}
