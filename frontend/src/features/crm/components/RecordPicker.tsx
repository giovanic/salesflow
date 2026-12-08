import { useId, useState } from 'react'
import { X } from 'lucide-react'
import { InputField } from '@/components/ui'
import { useDebouncedValue } from '@/lib/hooks/useDebouncedValue'
import { useCompanies, useContacts, useLeads } from '../api'

export type PickedRecord = { id: string; name: string }

/** Busca e escolhe uma empresa, contato ou lead existente (a partir de 2 letras). */
export function RecordPicker({ kind, label, value, onChange, hint }: {
  kind: 'companies' | 'contacts' | 'leads'
  label: string
  value: PickedRecord | null
  onChange: (record: PickedRecord | null) => void
  hint?: string
}) {
  const [text, setText] = useState('')
  const query = useDebouncedValue(text.trim())
  const listId = useId()
  const searching = query.length >= 2
  const companies = useCompanies({ q: query, per_page: 8, sort: 'name' }, kind === 'companies' && searching)
  const contacts = useContacts({ q: query, per_page: 8, sort: 'name' }, kind === 'contacts' && searching)
  const leads = useLeads({ q: query, per_page: 8 }, kind === 'leads' && searching)
  const results = kind === 'companies'
    ? (companies.data?.data ?? []).map((company) => ({ id: company.id, name: company.name, detail: company.domain }))
    : kind === 'contacts'
      ? (contacts.data?.data ?? []).map((contact) => ({ id: contact.id, name: contact.name, detail: contact.email ?? contact.company?.name }))
      : (leads.data?.data ?? []).map((lead) => ({ id: lead.id, name: lead.name, detail: lead.stage.name }))
  const loading = { companies: companies.isFetching, contacts: contacts.isFetching, leads: leads.isFetching }[kind]

  if (value) {
    return (
      <div className="space-y-1.5">
        <p className="text-sm font-medium text-slate-700">{label}</p>
        <div className="flex items-center justify-between rounded-lg bg-slate-50 px-3 py-2 text-sm ring-1 ring-slate-200 ring-inset">
          <span className="font-medium text-slate-900">{value.name}</span>
          <button type="button" className="text-slate-400 hover:text-slate-700" aria-label={`Remover ${label.toLowerCase()}`} onClick={() => onChange(null)}>
            <X className="size-4" />
          </button>
        </div>
      </div>
    )
  }

  return (
    <div className="relative">
      <InputField
        label={label}
        value={text}
        onChange={(event) => setText(event.target.value)}
        placeholder="Buscar pelo nome…"
        hint={hint}
        role="combobox"
        aria-expanded={searching}
        aria-controls={listId}
        autoComplete="off"
      />
      {searching && (
        <ul id={listId} role="listbox" className="absolute z-10 mt-1 max-h-60 w-full overflow-y-auto rounded-lg bg-white py-1 shadow-lg ring-1 ring-slate-200">
          {results.length === 0 ? (
            <li className="px-3 py-2 text-sm text-slate-500">{loading ? 'Buscando…' : 'Nenhum resultado'}</li>
          ) : (
            results.map((result) => (
              <li key={result.id} role="option" aria-selected={false}>
                <button
                  type="button"
                  className="flex w-full flex-col px-3 py-2 text-left text-sm hover:bg-slate-50"
                  onClick={() => {
                    onChange({ id: result.id, name: result.name })
                    setText('')
                  }}
                >
                  <span className="font-medium text-slate-900">{result.name}</span>
                  {result.detail && <span className="text-xs text-slate-500">{result.detail}</span>}
                </button>
              </li>
            ))
          )}
        </ul>
      )}
    </div>
  )
}
