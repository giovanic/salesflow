import { useState } from 'react'
import { useLocation } from 'react-router'
import { CircleHelp } from 'lucide-react'
import { findTutorial } from './content'
import { TutorialDialog } from './TutorialDialog'

/** "?" no topo: abre o tutorial da tela aberta. Some nas telas sem tutorial. */
export function TutorialButton() {
  const { pathname } = useLocation()
  const tutorial = findTutorial(pathname)
  const [open, setOpen] = useState(false)
  if (!tutorial) return null

  return (
    <>
      <button type="button" aria-label="Como usar esta tela" title="Como usar esta tela" onClick={() => setOpen(true)}
        className="flex size-8 items-center justify-center rounded-full text-slate-500 ring-1 ring-slate-200 hover:bg-slate-100 hover:text-slate-700">
        <CircleHelp className="size-5" aria-hidden="true" />
      </button>
      {open && <TutorialDialog key={tutorial.path} tutorial={tutorial} onClose={() => setOpen(false)} />}
    </>
  )
}
