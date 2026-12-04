import type { ReactNode } from 'react'

/** Par rótulo/valor das fichas de detalhe. Valores vazios aparecem como "—". */
export function DetailField({ label, children }: { label: string; children: ReactNode }) {
  const empty = children === null || children === undefined || children === ''
  return (
    <div>
      <dt className="text-xs font-medium text-slate-500">{label}</dt>
      <dd className="mt-0.5 text-sm break-words text-slate-900">{empty ? '—' : children}</dd>
    </div>
  )
}

export function ExternalLink({ href }: { href: string | null }) {
  if (!href) return '—'
  return <a href={href} target="_blank" rel="noopener noreferrer" className="text-brand-700 hover:underline">{href.replace(/^https?:\/\//, '')}</a>
}
