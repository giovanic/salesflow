import { Construction } from 'lucide-react'
import { Card, EmptyState, PageHeader } from '@/components/ui'
import type { NavItem } from '@/app/navigation'

/** Módulos do roteiro ainda não implementados: a tela diz isso com clareza, sem dados simulados. */
export function ComingSoonPage({ item }: { item: NavItem }) {
  return (
    <div>
      <PageHeader title={item.label} />
      <Card>
        <EmptyState
          icon={Construction}
          title={`Disponível na Sprint ${item.sprint}`}
          description={item.summary}
        />
      </Card>
    </div>
  )
}
