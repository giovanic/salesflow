import { useEffect, useState } from 'react'
import { ChevronLeft } from 'lucide-react'
import { Button, Dialog } from '@/components/ui'
import { cn } from '@/lib/cn'
import type { Tutorial } from './content'

/** Tutorial de uma tela, em passos: bolinhas de progresso, cartões com ícone e Anterior · N/T · Próximo. */
export function TutorialDialog({ tutorial, onClose }: { tutorial: Tutorial; onClose: () => void }) {
  const [index, setIndex] = useState(0)
  const total = tutorial.steps.length
  const step = tutorial.steps[index]
  const last = index === total - 1

  // Setas do teclado também passam os passos.
  useEffect(() => {
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'ArrowRight') setIndex((current) => Math.min(current + 1, total - 1))
      if (event.key === 'ArrowLeft') setIndex((current) => Math.max(current - 1, 0))
    }
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  }, [total])

  return (
    <Dialog open onClose={onClose} title={`Como usar: ${tutorial.title}`}
      footer={
        <div className="flex w-full items-center justify-between">
          <Button variant="ghost" disabled={index === 0} onClick={() => setIndex(index - 1)}>
            <ChevronLeft className="size-4" aria-hidden="true" />Anterior
          </Button>
          <span className="text-sm text-slate-500 tabular-nums">{index + 1}/{total}</span>
          {last
            ? <Button onClick={onClose}>Concluir</Button>
            : <Button onClick={() => setIndex(index + 1)}>Próximo</Button>}
        </div>
      }>
      <div className="mb-5 flex justify-center gap-1.5" aria-hidden="true">
        {tutorial.steps.map((item, position) => (
          <span key={item.title} className={cn('h-1.5 rounded-full transition-all',
            position === index ? 'w-6 bg-brand-600' : 'w-1.5 bg-slate-200')} />
        ))}
      </div>
      <h3 className="text-base font-semibold text-slate-900">{step.title}</h3>
      {step.items && (
        <ul className="mt-3 space-y-2">
          {step.items.map(({ icon: Icon, text }) => (
            <li key={text} className="flex items-center gap-3 rounded-lg bg-slate-50 px-3 py-2.5 text-sm text-slate-700 ring-1 ring-slate-200">
              <span className="flex size-8 shrink-0 items-center justify-center rounded-full bg-brand-50 text-brand-600">
                <Icon className="size-4" aria-hidden="true" />
              </span>
              {text}
            </li>
          ))}
        </ul>
      )}
      {step.tags && <p className="mt-4 text-center text-xs tracking-wider text-slate-400 uppercase">{step.tags.join(' · ')}</p>}
      {step.text && <p className="mt-4 text-sm text-slate-600">{step.text}</p>}
    </Dialog>
  )
}
