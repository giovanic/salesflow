import { Download } from 'lucide-react'
import { useNavigate } from 'react-router'
import { Button } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { ApiError } from '@/lib/api'
import type { ImportKind } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useCreateExport, type Filters } from '../api'

/** Exporta a lista com os filtros atuais. O arquivo é gerado em segundo plano. */
export function ExportButton({ resource, filters }: { resource: ImportKind; filters: Filters }) {
  const { can } = useSession()
  const create = useCreateExport()
  const navigate = useNavigate()
  if (!can('data.export')) return null

  const onClick = async () => {
    try {
      const cleaned = Object.fromEntries(Object.entries(filters).filter(([key, value]) => value !== '' && value !== undefined && !['page', 'per_page'].includes(key)))
      await create.mutateAsync({ resource, filters: cleaned })
      toast.success('Exportação em preparo. O arquivo aparece aqui quando estiver pronto.')
      navigate('/dados?aba=exportacoes')
    } catch (error) {
      toast.error(error instanceof ApiError ? error.message : 'Não foi possível exportar.')
    }
  }

  return (
    <Button size="sm" variant="secondary" loading={create.isPending} onClick={onClick}>
      <Download className="size-4" aria-hidden="true" />Exportar CSV
    </Button>
  )
}
