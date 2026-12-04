import { CheckCircle2, AlertCircle, X } from 'lucide-react'
import { useToastStore } from '@/stores/toast'
import { cn } from '@/lib/cn'

/** Feedback de ações (sucesso/erro). Região viva para leitores de tela. */
export function Toaster() {
  const { toasts, dismiss } = useToastStore()
  return (
    <div aria-live="polite" className="pointer-events-none fixed inset-x-0 bottom-4 z-50 flex flex-col items-center gap-2 px-4 sm:items-end">
      {toasts.map((toast) => (
        <div
          key={toast.id}
          role="status"
          className={cn(
            'pointer-events-auto flex w-full max-w-sm items-start gap-3 rounded-lg bg-white p-3 text-sm shadow-lg ring-1',
            toast.tone === 'error' ? 'ring-red-200' : 'ring-slate-200',
          )}
        >
          {toast.tone === 'error' ? (
            <AlertCircle className="mt-0.5 size-4 text-red-600" aria-hidden="true" />
          ) : (
            <CheckCircle2 className="mt-0.5 size-4 text-emerald-600" aria-hidden="true" />
          )}
          <p className="flex-1 text-slate-800">{toast.message}</p>
          <button type="button" onClick={() => dismiss(toast.id)} aria-label="Fechar aviso" className="text-slate-400 hover:text-slate-600">
            <X className="size-4" />
          </button>
        </div>
      ))}
    </div>
  )
}
