import { InputField } from '@/components/ui'
import { minutesToTime, timeToMinutes, weekdays } from './labels'

export type SendWindow = { send_days: number[]; send_start_minute: number; send_end_minute: number }

/** Dias da semana e horário em que e-mails e WhatsApp saem (fuso da organização). */
export function SendWindowFields({ value, onChange, disabled }: { value: SendWindow; onChange: (value: SendWindow) => void; disabled?: boolean }) {
  const toggleDay = (day: number) =>
    onChange({ ...value, send_days: value.send_days.includes(day) ? value.send_days.filter((item) => item !== day) : [...value.send_days, day].sort() })

  return (
    <fieldset className="space-y-3" disabled={disabled}>
      <legend className="mb-1.5 text-sm font-medium text-slate-700">Janela de envio</legend>
      <div className="flex flex-wrap gap-2">
        {weekdays.map((label, day) => (
          <label key={label} className="flex items-center gap-1.5 rounded-lg px-2.5 py-1.5 text-sm ring-1 ring-slate-200">
            <input type="checkbox" checked={value.send_days.includes(day)} onChange={() => toggleDay(day)} />
            {label}
          </label>
        ))}
      </div>
      <div className="grid grid-cols-2 gap-3">
        <InputField label="Das" type="time" value={minutesToTime(value.send_start_minute)}
          onChange={(event) => onChange({ ...value, send_start_minute: timeToMinutes(event.target.value) })} />
        <InputField label="Até" type="time" value={value.send_end_minute === 1440 ? '23:59' : minutesToTime(value.send_end_minute)}
          onChange={(event) => onChange({ ...value, send_end_minute: Math.max(timeToMinutes(event.target.value), 1) })} />
      </div>
      <p className="text-xs text-slate-500">Ligações e tarefas são criadas a qualquer hora, com prazo no próximo horário da janela.</p>
    </fieldset>
  )
}
