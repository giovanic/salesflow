import { Upload } from 'lucide-react'
import { Link } from 'react-router'
import { useSession } from '@/features/auth/session'
import type { ImportKind } from '@/lib/types'

export function ImportButton({ kind }: { kind: ImportKind }) {
  const { can } = useSession()
  if (!can('leads.import')) return null
  return (
    <Link
      to={`/dados/importar?tipo=${kind}`}
      className="inline-flex h-8 items-center gap-1.5 rounded-lg bg-white px-3 text-sm font-medium text-slate-700 ring-1 ring-slate-300 ring-inset hover:bg-slate-50"
    >
      <Upload className="size-4" aria-hidden="true" />Importar
    </Link>
  )
}
