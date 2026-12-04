import { useEffect, useEffectEvent, useState } from 'react'
import { useSearchParams } from 'react-router'
import { useDebouncedValue } from '@/lib/hooks/useDebouncedValue'

/** Filtros de lista guardados na URL (voltar, recarregar e compartilhar mantêm a busca). */
export function useUrlFilters<K extends string>(keys: readonly K[]) {
  const [params, setParams] = useSearchParams()
  const filters = Object.fromEntries(keys.map((key) => [key, params.get(key) ?? ''])) as Record<K | 'page', string>
  filters.page = params.get('page') ?? '1'

  // Várias chaves numa só navegação: chamadas seguidas de `set` no mesmo clique não se somam.
  const update = (values: Partial<Record<K | 'page', string>>) => {
    setParams((current) => {
      const next = new URLSearchParams(current)
      for (const [key, value] of Object.entries(values) as Array<[string, string]>) {
        if (value) next.set(key, value)
        else next.delete(key)
      }
      if (!('page' in values)) next.delete('page')
      return next
    }, { replace: true })
  }
  const set = (key: K | 'page', value: string) => update({ [key]: value } as Partial<Record<K | 'page', string>>)
  return [filters, set, update] as const
}

/** Texto de busca: responde na hora no campo e vai para a URL (e para a API) após uma pausa na digitação. */
export function useSearchText(current: string, onDebounced: (value: string) => void) {
  const [text, setText] = useState(current)
  const debounced = useDebouncedValue(text.trim())
  const publish = useEffectEvent((value: string) => {
    if (value !== current) onDebounced(value)
  })
  useEffect(() => publish(debounced), [debounced])
  return [text, setText] as const
}
