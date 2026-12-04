import { useRef, useState, type FormEvent } from 'react'
import { Link, useNavigate, useSearchParams } from 'react-router'
import { Alert, Button, Card, PageHeader } from '@/components/ui'
import { useUploadImport } from '@/features/crm/api'
import { importKindLabels } from '@/features/crm/labels'
import { ApiError } from '@/lib/api'
import type { ImportKind } from '@/lib/types'

const hints: Record<ImportKind, string> = {
  companies: 'Uma linha por empresa. Coluna obrigatória: nome. Duplicados são identificados por CNPJ, domínio ou nome.',
  contacts: 'Uma linha por pessoa. Coluna obrigatória: nome. Duplicados são identificados por e-mail. A empresa pode vir na mesma linha.',
  leads: 'Uma linha por lead, com contato e/ou empresa. Cria o que não existir e evita leads repetidos em andamento para o mesmo contato.',
}

/** Passo 1: tipo e arquivo. O mapeamento vem na tela da importação. */
export function ImportUploadPage() {
  const [params] = useSearchParams()
  const initial = params.get('tipo') as ImportKind | null
  const [kind, setKind] = useState<ImportKind>(initial && initial in importKindLabels ? initial : 'leads')
  const [file, setFile] = useState<File | null>(null)
  const [error, setError] = useState<string | null>(null)
  // Mesmo pedido reenviado (duplo clique, rede instável) não cria outra importação.
  const idempotencyKey = useRef(crypto.randomUUID())
  const upload = useUploadImport()
  const navigate = useNavigate()

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    setError(null)
    if (!file) return setError('Escolha um arquivo .csv ou .xlsx.')
    if (file.size > 10 * 1024 * 1024) return setError('O arquivo passa de 10 MB. Divida a planilha em partes.')
    try {
      const created = await upload.mutateAsync({ kind, file, idempotencyKey: idempotencyKey.current })
      navigate(`/dados/importacoes/${created.id}`)
    } catch (err) {
      idempotencyKey.current = crypto.randomUUID()
      setError(err instanceof ApiError ? err.message : 'Erro inesperado.')
    }
  }

  return (
    <div className="mx-auto max-w-2xl">
      <PageHeader title="Nova importação" description={<Link to="/dados" className="hover:underline">← Importar e exportar</Link>} />
      <Card>
        <form onSubmit={submit} className="space-y-5 p-5">
          {error && <Alert tone="error">{error}</Alert>}
          <fieldset>
            <legend className="mb-2 text-sm font-medium text-slate-700">O que você vai importar?</legend>
            <div className="grid gap-2 sm:grid-cols-3">
              {(Object.keys(importKindLabels) as ImportKind[]).map((value) => (
                <label key={value} className={`flex cursor-pointer items-center gap-2 rounded-lg px-3 py-2.5 text-sm ring-1 ring-inset ${kind === value ? 'bg-brand-50 font-medium text-brand-700 ring-brand-300' : 'ring-slate-300 hover:bg-slate-50'}`}>
                  <input type="radio" name="kind" value={value} checked={kind === value} onChange={() => setKind(value)} className="text-brand-600" />
                  {importKindLabels[value]}
                </label>
              ))}
            </div>
            <p className="mt-2 text-xs text-slate-500">{hints[kind]}</p>
          </fieldset>
          <div className="space-y-1.5">
            <label htmlFor="import-file" className="block text-sm font-medium text-slate-700">Arquivo</label>
            <input id="import-file" type="file" accept=".csv,.xlsx,.txt" onChange={(event) => setFile(event.target.files?.[0] ?? null)}
              className="block w-full text-sm text-slate-700 file:mr-3 file:rounded-lg file:border-0 file:bg-slate-100 file:px-3 file:py-2 file:text-sm file:font-medium hover:file:bg-slate-200" />
            <p className="text-xs text-slate-500">CSV (vírgula ou ponto e vírgula, UTF-8 ou do Excel) ou XLSX (primeira aba). Até 10 MB e 50 mil linhas. A primeira linha deve ser o cabeçalho.</p>
          </div>
          <div className="flex justify-end"><Button type="submit" loading={upload.isPending}>Enviar e mapear colunas</Button></div>
        </form>
      </Card>
    </div>
  )
}
