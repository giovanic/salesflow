import type { HTMLAttributes, TdHTMLAttributes, ThHTMLAttributes } from 'react'
import { cn } from '@/lib/cn'

export function Table({ className, ...props }: HTMLAttributes<HTMLTableElement>) {
  return (
    <div className="relative overflow-x-auto">
      <table className={cn('min-w-full divide-y divide-slate-200 text-sm', className)} {...props} />
    </div>
  )
}

export function Th({ className, ...props }: ThHTMLAttributes<HTMLTableCellElement>) {
  return <th scope="col" className={cn('px-5 py-2.5 text-left text-xs font-medium tracking-wide text-slate-500 uppercase', className)} {...props} />
}

export function Td({ className, ...props }: TdHTMLAttributes<HTMLTableCellElement>) {
  // As duas classes juntas não funcionam: no CSS gerado, `nowrap` vem depois e ganha.
  const wrap = className?.includes('whitespace-normal')
  return <td className={cn('px-5 py-3 text-slate-700', !wrap && 'whitespace-nowrap', className)} {...props} />
}
