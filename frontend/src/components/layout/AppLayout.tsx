import { Outlet } from 'react-router'
import { Menu } from 'lucide-react'
import { useUiStore } from '@/stores/ui'
import { Sidebar } from './Sidebar'
import { UserMenu } from './UserMenu'
import { OrganizationSwitcher } from './OrganizationSwitcher'
import { TutorialButton } from '@/features/tutorials/TutorialButton'

export function AppLayout() {
  const { mobileNavOpen, setMobileNavOpen } = useUiStore()

  return (
    <div className="min-h-screen">
      <a href="#conteudo" className="sr-only focus:not-sr-only focus:absolute focus:top-2 focus:left-2 focus:z-50 focus:rounded focus:bg-white focus:px-3 focus:py-2">
        Pular para o conteúdo
      </a>

      {/* Lateral fixa no desktop */}
      <aside className="fixed inset-y-0 left-0 z-30 hidden w-64 lg:block">
        <Sidebar />
      </aside>

      {/* Lateral em gaveta no mobile */}
      {mobileNavOpen && (
        <div className="fixed inset-0 z-40 lg:hidden" role="dialog" aria-modal="true" aria-label="Menu">
          <button type="button" className="absolute inset-0 bg-slate-900/50" aria-label="Fechar menu" onClick={() => setMobileNavOpen(false)} />
          <aside className="relative h-full w-64">
            <Sidebar onNavigate={() => setMobileNavOpen(false)} />
          </aside>
        </div>
      )}

      <div className="lg:pl-64">
        <header className="sticky top-0 z-20 flex h-14 items-center gap-3 border-b border-slate-200 bg-white/90 px-4 backdrop-blur sm:px-6">
          <button type="button" className="rounded-md p-1.5 text-slate-600 hover:bg-slate-100 lg:hidden" aria-label="Abrir menu" onClick={() => setMobileNavOpen(true)}>
            <Menu className="size-5" />
          </button>
          <OrganizationSwitcher />
          <div className="ml-auto flex items-center gap-3">
            <TutorialButton />
            <UserMenu />
          </div>
        </header>
        <main id="conteudo" className="mx-auto max-w-7xl px-4 py-6 sm:px-6 lg:px-8">
          <Outlet />
        </main>
      </div>
    </div>
  )
}
