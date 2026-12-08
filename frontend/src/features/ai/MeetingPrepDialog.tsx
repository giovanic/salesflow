import { useState } from 'react'
import { Button, Dialog } from '@/components/ui'
import type { Meeting } from '@/lib/types'
import { AiPanel } from './AiPanel'
import { useAiAvailable } from './available'
import { List } from './results/LeadSummaryResult'

type Prep = { contexto: string; dores: string[]; historico: string[]; perguntas: string[]; riscos: string[]; objetivo_sugerido: string }

/** Botão "Preparar reunião" (reuniões agendadas, com o Copilot disponível) e o diálogo com a preparação. */
export function PrepareMeetingButton({ meeting }: { meeting: Pick<Meeting, 'id' | 'status' | 'lead'> }) {
  const available = useAiAvailable()
  const [open, setOpen] = useState(false)
  if (!available || meeting.status !== 'scheduled') return null

  return (
    <>
      <Button size="sm" variant="ghost" onClick={() => setOpen(true)}>Preparar reunião</Button>
      {open && <MeetingPrepDialog meetingId={meeting.id} leadName={meeting.lead.name} onClose={() => setOpen(false)} />}
    </>
  )
}

export function MeetingPrepDialog({ meetingId, leadName, onClose }: { meetingId: string; leadName: string; onClose: () => void }) {
  return (
    <Dialog open onClose={onClose} title="Preparar reunião" description={leadName}
      footer={<Button variant="secondary" onClick={onClose}>Fechar</Button>}>
      <div className="-mx-5 -my-4">
        <AiPanel<Prep> feature="meeting_prep" subject={{ meeting_id: meetingId }} generateLabel="Preparar com IA">
          {(prep) => (
            <div className="space-y-3 text-sm">
              <p className="text-slate-700">{prep.contexto}</p>
              <List title="Dores" items={prep.dores} />
              <List title="O que já aconteceu" items={prep.historico} />
              <List title="Perguntas para fazer" items={prep.perguntas} />
              <List title="Riscos" items={prep.riscos} />
              <p className="text-slate-700"><span className="text-xs font-medium text-slate-500">Objetivo sugerido: </span>{prep.objetivo_sugerido}</p>
            </div>
          )}
        </AiPanel>
      </div>
    </Dialog>
  )
}
