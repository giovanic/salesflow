import { NavLink } from 'react-router'
import { navigation, permissionList } from '@/app/navigation'
import { useSession } from '@/features/auth/session'
import { cn } from '@/lib/cn'
import { Logo } from './Logo'

export function Sidebar({ onNavigate }: { onNavigate?: () => void }) {
  const { canAny, me } = useSession()
  const items = navigation.filter((item) => !item.permission || canAny(permissionList(item.permission)))

  return (
    <nav aria-label="Principal" className="flex h-full flex-col bg-slate-900 px-3 py-4">
      <div className="px-2 pb-6">
        <Logo inverted />
      </div>
      <ul className="flex-1 space-y-0.5 overflow-y-auto">
        {items.map((item) => (
          <li key={item.to}>
            <NavLink
              to={item.to}
              end={item.to === '/'}
              onClick={onNavigate}
              className={({ isActive }) =>
                cn(
                  'group flex items-center gap-3 rounded-lg px-3 py-2 text-sm font-medium transition-colors',
                  isActive ? 'bg-slate-800 text-white' : 'text-slate-300 hover:bg-slate-800/60 hover:text-white',
                )
              }
            >
              <item.icon className="size-4 shrink-0" aria-hidden="true" />
              <span className="flex-1 truncate">{item.label}</span>
              {item.counter && Number(me?.[item.counter]) > 0 && (
                <span className="rounded-full bg-brand-600 px-1.5 py-0.5 text-xs font-semibold tabular-nums text-white">
                  <span aria-hidden="true">{me?.[item.counter]}</span><span className="sr-only">{Number(me?.[item.counter]) === 1 ? '1 conversa não lida' : `${me?.[item.counter]} conversas não lidas`}</span>
                </span>
              )}
              {item.sprint && (
                <span className="size-1.5 rounded-full bg-slate-600" title={`Em breve (Sprint ${item.sprint})`}>
                  <span className="sr-only">em breve</span>
                </span>
              )}
            </NavLink>
          </li>
        ))}
      </ul>
    </nav>
  )
}
