import { NavLink, Outlet } from 'react-router'
import { PageHeader } from '@/components/ui'
import { permissionList, settingsNavigation } from '@/app/navigation'
import { useSession } from '@/features/auth/session'
import { cn } from '@/lib/cn'

export function SettingsLayout() {
  const { canAny } = useSession()
  const items = settingsNavigation.filter((item) => !item.permission || canAny(permissionList(item.permission)))

  return (
    <div>
      <PageHeader title="Configurações" />
      <div className="grid gap-6 lg:grid-cols-[14rem_1fr]">
        <nav aria-label="Configurações">
          <ul className="flex gap-1 overflow-x-auto lg:flex-col">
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
