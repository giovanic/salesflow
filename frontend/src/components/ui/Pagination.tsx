import type { Pagination as PaginationMeta } from '@/lib/api'
import { Button } from './Button'

/** Rodapé de paginação das listas (mesmo markup da lista de membros). */
export function Pagination({ meta, onPage, noun }: { meta?: PaginationMeta; onPage: (page: number) => void; noun: string }) {
  if (!meta || meta.total_pages <= 1) return null
  return (
    <div className="flex items-center justify-between border-t border-slate-200 px-5 py-3 text-sm text-slate-500">
      <span>Página {meta.page} de {meta.total_pages} · {meta.total} {noun}</span>
      <div className="flex gap-2">
        <Button size="sm" variant="secondary" disabled={meta.page <= 1} onClick={() => onPage(meta.page - 1)}>Anterior</Button>
        <Button size="sm" variant="secondary" disabled={meta.page >= meta.total_pages} onClick={() => onPage(meta.page + 1)}>Próxima</Button>
      </div>
    </div>
  )
}
