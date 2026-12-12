import { useState } from 'react'
import { useForm, useWatch } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { z } from 'zod'
import { Alert, Button, Dialog, InputField, SelectField, TextareaField } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { isoToZonedInput, zonedInputToIso } from '@/features/meetings/time'
import { applyServerErrors } from '@/lib/forms'
import type { IncidentCategory, IncidentRisk, IncidentStatus, PrivacyIncident } from '@/lib/types'
import { toast } from '@/stores/toast'
import { useSavePrivacyIncident } from './api'
import { incidentCategories, incidentRisks, incidentStatuses, options } from './labels'

const schema = z.object({
  title: z.string().trim().min(1, 'Dê um título ao incidente').max(160),
  detected_at: z.string().min(1, 'Informe quando foi detectado'),
  occurred_at: z.string(),
  description: z.string().trim().min(1, 'Descreva o que aconteceu').max(10_000),
  data_categories: z.array(z.string()),
  affected_subjects: z.string().refine((value) => !value || /^\d+$/.test(value), 'Informe um número inteiro'),
  risk_level: z.string(),
  containment: z.string().max(10_000),
  status: z.string(),
  anpd_notified_at: z.string(),
  subjects_notified_at: z.string(),
})
type Values = z.infer<typeof schema>
const FIELDS = Object.keys(schema.shape) as Array<keyof Values>

export function IncidentFormDialog({ incident, onClose }: { incident?: PrivacyIncident; onClose: () => void }) {
  const { organization } = useSession()
  const timeZone = organization?.timezone ?? 'America/Sao_Paulo'
  const save = useSavePrivacyIncident()
  const [formError, setFormError] = useState<string | null>(null)
  const [now] = useState(() => new Date().toISOString())
  const toInput = (iso: string | null | undefined) => (iso ? isoToZonedInput(iso, timeZone) : '')
  const toIso = (value: string) => (value ? zonedInputToIso(value, timeZone) : null)
  const { register, handleSubmit, setError, control, formState: { errors } } = useForm<Values>({
    resolver: zodResolver(schema),
    defaultValues: {
      title: incident?.title ?? '', detected_at: toInput(incident?.detected_at ?? now), occurred_at: toInput(incident?.occurred_at),
      description: incident?.description ?? '', data_categories: incident?.data_categories ?? [],
      affected_subjects: incident?.affected_subjects?.toString() ?? '', risk_level: incident?.risk_level ?? 'low',
      containment: incident?.containment ?? '', status: incident?.status ?? 'open',
      anpd_notified_at: toInput(incident?.anpd_notified_at), subjects_notified_at: toInput(incident?.subjects_notified_at),
    },
  })
  const relevant = useWatch({ control, name: 'risk_level' }) === 'relevant'

  const onSubmit = handleSubmit(async (values) => {
    setFormError(null)
    try {
      await save.mutateAsync({
        id: incident?.id, title: values.title, description: values.description, containment: values.containment.trim() || null,
        // O minuto do campo perderia os segundos de quem não mexeu na data.
        detected_at: incident && values.detected_at === toInput(incident.detected_at) ? incident.detected_at : toIso(values.detected_at)!,
        occurred_at: toIso(values.occurred_at), data_categories: values.data_categories as IncidentCategory[],
        affected_subjects: values.affected_subjects ? Number(values.affected_subjects) : null,
        risk_level: values.risk_level as IncidentRisk, status: values.status as IncidentStatus,
        anpd_notified_at: toIso(values.anpd_notified_at), subjects_notified_at: toIso(values.subjects_notified_at),
      })
      toast.success(incident ? 'Incidente atualizado' : 'Incidente registrado')
      onClose()
    } catch (error) {
      setFormError(applyServerErrors(error, setError, FIELDS))
    }
  })

  return (
    <Dialog open onClose={onClose} title={incident ? 'Editar incidente' : 'Registrar incidente'}
      description="Cada mudança fica na auditoria, como prova do que foi feito e quando."
      footer={<><Button variant="secondary" onClick={onClose}>Cancelar</Button><Button type="submit" form="incident-form" loading={save.isPending}>Salvar</Button></>}>
      <form id="incident-form" onSubmit={onSubmit} noValidate className="max-h-[65vh] space-y-3 overflow-y-auto pr-1">
        {formError && <Alert tone="error">{formError}</Alert>}
        <InputField label="Título" error={errors.title?.message} {...register('title')} />
        <div className="grid gap-3 sm:grid-cols-2">
          <InputField label="Detectado em" type="datetime-local" error={errors.detected_at?.message} {...register('detected_at')} />
          <InputField label="Ocorrido em (se souber)" type="datetime-local" error={errors.occurred_at?.message} {...register('occurred_at')} />
        </div>
        <TextareaField label="O que aconteceu" error={errors.description?.message} {...register('description')} />
        <fieldset>
          <legend className="text-sm font-medium text-slate-700">Dados envolvidos</legend>
          <div className="mt-1.5 grid gap-1.5 sm:grid-cols-2">
            {options(incidentCategories).map((category) => (
              <label key={category.value} className="flex items-center gap-2 text-sm text-slate-700">
                <input type="checkbox" value={category.value} className="rounded border-slate-300 text-brand-600" {...register('data_categories')} />
                {category.label}
              </label>
            ))}
          </div>
        </fieldset>
        <div className="grid gap-3 sm:grid-cols-2">
          <InputField label="Pessoas afetadas (estimativa)" inputMode="numeric" error={errors.affected_subjects?.message} {...register('affected_subjects')} />
          <SelectField label="Risco aos titulares" options={options(incidentRisks)} error={errors.risk_level?.message} {...register('risk_level')} />
        </div>
        {relevant ? (
          <>
            <Alert>Risco relevante: comunique a ANPD e os titulares em até 3 dias úteis depois da detecção e marque aqui as datas.</Alert>
            <div className="grid gap-3 sm:grid-cols-2">
              <InputField label="ANPD comunicada em" type="datetime-local" error={errors.anpd_notified_at?.message} {...register('anpd_notified_at')} />
              <InputField label="Titulares comunicados em" type="datetime-local" error={errors.subjects_notified_at?.message} {...register('subjects_notified_at')} />
            </div>
          </>
        ) : (
          <p className="text-xs text-slate-500">Risco baixo: o registro é obrigatório, mas a comunicação não é exigida.</p>
        )}
        <TextareaField label="O que foi feito para conter" error={errors.containment?.message} {...register('containment')} />
        <SelectField label="Situação" options={options(incidentStatuses)} error={errors.status?.message} {...register('status')} />
      </form>
    </Dialog>
  )
}
