import type { ColorToken } from './types'

/** Cores de tags e etapas. Classes literais para o Tailwind encontrá-las no build. */
export const colorClasses: Record<ColorToken, { badge: string; dot: string }> = {
  slate: { badge: 'bg-slate-100 text-slate-700 ring-slate-200', dot: 'bg-slate-400' },
  sky: { badge: 'bg-sky-50 text-sky-700 ring-sky-200', dot: 'bg-sky-500' },
  indigo: { badge: 'bg-indigo-50 text-indigo-700 ring-indigo-200', dot: 'bg-indigo-500' },
  violet: { badge: 'bg-violet-50 text-violet-700 ring-violet-200', dot: 'bg-violet-500' },
  amber: { badge: 'bg-amber-50 text-amber-800 ring-amber-200', dot: 'bg-amber-500' },
  emerald: { badge: 'bg-emerald-50 text-emerald-700 ring-emerald-200', dot: 'bg-emerald-500' },
  rose: { badge: 'bg-rose-50 text-rose-700 ring-rose-200', dot: 'bg-rose-500' },
  orange: { badge: 'bg-orange-50 text-orange-700 ring-orange-200', dot: 'bg-orange-500' },
  teal: { badge: 'bg-teal-50 text-teal-700 ring-teal-200', dot: 'bg-teal-500' },
  pink: { badge: 'bg-pink-50 text-pink-700 ring-pink-200', dot: 'bg-pink-500' },
}

export const colorOptions = (Object.keys(colorClasses) as ColorToken[]).map((value) => ({ value, label: value }))
