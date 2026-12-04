import { Link } from 'react-router'
import { SearchX } from 'lucide-react'
import { EmptyState } from '@/components/ui'

export function NotFoundPage() {
  return (
    <EmptyState
      icon={SearchX}
      title="Página não encontrada"
      description="O endereço pode estar errado ou a página foi removida."
      action={<Link to="/" className="text-sm font-medium text-brand-600 hover:underline">Voltar ao dashboard</Link>}
    />
  )
}
