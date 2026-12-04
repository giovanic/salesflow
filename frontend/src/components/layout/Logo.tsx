import { cn } from '@/lib/cn'

export function Logo({ className, inverted = false }: { className?: string; inverted?: boolean }) {
  return (
    <span className={cn('inline-flex items-center gap-2 font-semibold tracking-tight', className)}>
      <img src="/favicon.svg" alt="" className="size-7" />
      <span className={inverted ? 'text-white' : 'text-slate-900'}>SalesFlow</span>
    </span>
  )
}
