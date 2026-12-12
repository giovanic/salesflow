import { NavLink, Outlet } from 'react-router'
import { PageHeader } from '@/components/ui'
import { permissionList, settingsNavigation } from '@/app/navigation'
import { useSession } from '@/features/auth/session'
import { cn } from '@/lib/cn'

export function SettingsLayout() {
  const { canAny, organization } = useSession()
  const pending = organization?.privacy_requests_pending ?? 0
  const items = settingsNavigation.filter((item) => !item.permission || canAny(permissionList(item.permission)))

  return (
    <div>
      <PageHeader title="Configurações" />
      <div className="grid gap-6 lg:grid-cols-[14rem_1fr]">
        <nav aria-label="Configurações" className="min-w-0">
          <ul className="relative flex gap-1 overflow-x-auto lg:flex-col">
            {items.map((item) => (
              <li key={item.to}>
                <NavLink
                  to={item.to}
                  className={({ isActive }) =>
                    cn('flex items-center gap-2 rounded-lg px-3 py-2 text-sm font-medium whitespace-nowrap',
                      isActive ? 'bg-white text-brand-700 shadow-sm ring-1 ring-slate-200' : 'text-slate-600 hover:bg-white/60')
                  }
                >
                  <item.icon className="size-4" aria-hidden="true" />
                  {item.label}
                  {item.to === '/configuracoes/privacidade' && pending > 0 && (
                    <span className="ml-auto rounded-full bg-brand-600 px-1.5 py-0.5 text-xs font-semibold tabular-nums text-white">
                      <span aria-hidden="true">{pending}</span><span className="sr-only">{pending === 1 ? '1 solicitação a atender' : `${pending} solicitações a atender`}</span>
                    </span>
                  )}
                </NavLink>
              </li>
            ))}
          </ul>
        </nav>
        <div className="min-w-0"><Outlet /></div>
      </div>
    </div>
  )
}
