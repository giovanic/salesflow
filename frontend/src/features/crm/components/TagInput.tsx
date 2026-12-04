import { useId, useState, type KeyboardEvent } from 'react'
import { X } from 'lucide-react'
import { useTags } from '../api'

/** Tags por nome: Enter ou vírgula adiciona, sugestões das tags já usadas na organização. */
export function TagInput({ value, onChange, label = 'Tags' }: { value: string[]; onChange: (tags: string[]) => void; label?: string }) {
  const tags = useTags()
  const [text, setText] = useState('')
  const inputId = useId()
  const listId = useId()

  const add = (raw: string) => {
    const name = raw.trim().replace(/,$/, '').trim()
    setText('')
    if (!name || value.some((tag) => tag.toLowerCase() === name.toLowerCase())) return
    onChange([...value, name])
  }

  const onKeyDown = (event: KeyboardEvent<HTMLInputElement>) => {
    if (event.key === 'Enter' || event.key === ',') {
      event.preventDefault()
      add(text)
    } else if (event.key === 'Backspace' && !text && value.length > 0) {
      onChange(value.slice(0, -1))
    }
  }

  return (
    <div className="space-y-1.5">
      <label htmlFor={inputId} className="block text-sm font-medium text-slate-700">{label}</label>
      <div className="flex flex-wrap items-center gap-1.5 rounded-lg bg-white px-2 py-1.5 ring-1 ring-slate-300 ring-inset focus-within:ring-2 focus-within:ring-brand-600">
        {value.map((tag) => (
          <span key={tag} className="inline-flex items-center gap-1 rounded-md bg-slate-100 px-2 py-0.5 text-xs font-medium text-slate-700">
            {tag}
            <button type="button" aria-label={`Remover tag ${tag}`} className="text-slate-400 hover:text-slate-700" onClick={() => onChange(value.filter((item) => item !== tag))}>
              <X className="size-3" />
            </button>
          </span>
        ))}
        <input
          id={inputId}
          list={listId}
          value={text}
          onChange={(event) => setText(event.target.value)}
          onKeyDown={onKeyDown}
          onBlur={() => add(text)}
          placeholder={value.length === 0 ? 'Digite e pressione Enter' : ''}
          className="min-w-28 flex-1 border-0 bg-transparent p-1 text-sm focus:ring-0 focus:outline-none"
        />
        <datalist id={listId}>
          {tags.data?.filter((tag) => !value.includes(tag.name)).map((tag) => <option key={tag.id} value={tag.name} />)}
        </datalist>
      </div>
    </div>
  )
}
