import { useState } from 'react'
import { Link, useParams } from 'react-router'
import { CheckCircle2 } from 'lucide-react'
import { Alert, Badge, Button, Card, CardHeader, InputField, PageHeader, PageLoader, SelectField, Table, Td, Th } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { useActiveMembers, useConfigureImport, useImport, usePipelineStages, useStartImport } from '@/features/crm/api'
import { TagInput } from '@/features/crm/components/TagInput'
import { AUTO_ASSIGN, autoAssignOption } from '@/features/crm/distribution'
import { importKindLabels, legalBasisOptions } from '@/features/crm/labels'
import { ApiError } from '@/lib/api'
import type { DataImport, ImportOptions, ImportPreviewRow } from '@/lib/types'
import { toast } from '@/stores/toast'
import { importStatus, outcomeLabels } from './labels'

const listPath: Record<DataImport['kind'], string> = { companies: '/empresas', contacts: '/contatos', leads: '/leads' }

export function ImportPage() {
  const { id = '' } = useParams()
  const query = useImport(id)

  if (query.isPending) return <PageLoader />
  if (query.isError) return <Alert tone="error">Importação não encontrada.</Alert>
  const item = query.data

  return (
    <div className="space-y-6">
      <PageHeader
        title={`Importação de ${importKindLabels[item.kind].toLowerCase()}`}
        description={<><Link to="/dados" className="hover:underline">← Importar e exportar</Link> · {item.filename}</>}
        actions={<Badge tone={importStatus[item.status].tone}>{importStatus[item.status].label}</Badge>}
      />
      {item.status === 'pending' ? <MappingStep item={item} /> : <ProgressStep item={item} />}
    </div>
  )
}

function MappingStep({ item }: { item: DataImport }) {
  const { can, user, organization } = useSession()
  const autoAssignAvailable = Boolean(organization?.auto_assign_available)
  const configure = useConfigureImport()
  const start = useStartImport()
  const stages = usePipelineStages()
  const canAssign = can('leads.assign')
  const members = useActiveMembers(item.kind === 'leads' && canAssign)
  const [mapping, setMapping] = useState(item.mapping.map((field) => field ?? ''))
  const [options, setOptions] = useState<ImportOptions>({ duplicate_strategy: 'skip', ...item.options })
  const [preview, setPreview] = useState<ImportPreviewRow[] | null>(null)
  const [error, setError] = useState<string | null>(null)
  const fields = item.fields ?? []
  const previewed = preview !== null

  const change = <K extends keyof ImportOptions>(key: K, value: ImportOptions[K]) => {
    setOptions({ ...options, [key]: value })
    setPreview(null)
  }
  // Distribuição automática e responsável padrão se excluem: a API recusa os dois juntos.
  const chooseOwner = (value: string) => {
    const { owner_id: _owner, auto_assign: _auto, ...rest } = options
    setOptions(value === AUTO_ASSIGN ? { ...rest, auto_assign: true } : { ...rest, ...(value ? { owner_id: value } : {}) })
    setPreview(null)
  }
  const mapColumn = (index: number, field: string) => {
    // Um campo só pode receber uma coluna: escolher de novo tira da coluna anterior.
    setMapping(mapping.map((current, i) => (i === index ? field : current === field ? '' : current)))
    setPreview(null)
  }

  const runPreview = async () => {
    setError(null)
    try {
      const result = await configure.mutateAsync({ id: item.id, mapping: mapping.map((field) => field || null), options })
      setPreview(result.preview ?? [])
    } catch (err) {
      setError(err instanceof ApiError ? err.message : 'Erro inesperado.')
    }
  }

  const runStart = async () => {
    setError(null)
    try {
      await start.mutateAsync(item.id)
      toast.success('Importação iniciada')
    } catch (err) {
      setError(err instanceof ApiError ? err.message : 'Erro inesperado.')
    }
  }

  const fieldOptions = [{ value: '', label: 'Ignorar coluna' }, ...fields.map((field) => ({ value: field.key, label: field.label }))]
  const labelOf = (key: string) => fields.find((field) => field.key === key)?.label ?? key

  return (
    <>
      {error && <Alert tone="error">{error}</Alert>}
      <Card>
        <CardHeader title="1. Colunas" description="Diga em qual campo cada coluna da planilha deve entrar. Sugerimos pelo nome do cabeçalho." />
        <Table>
          <thead className="bg-slate-50"><tr><Th>Coluna da planilha</Th><Th>Exemplos</Th><Th className="w-72">Campo</Th></tr></thead>
          <tbody className="divide-y divide-slate-100">
            {item.headers.map((header, index) => (
              <tr key={`${header}-${index}`}>
                <Td className="font-medium text-slate-900">{header}</Td>
                <Td className="max-w-xs truncate text-xs text-slate-500">{(item.sample ?? []).map((row) => row[index]).filter(Boolean).slice(0, 3).join(' · ') || '—'}</Td>
                <Td>
                  <select aria-label={`Campo para a coluna ${header}`} value={mapping[index] ?? ''} onChange={(event) => mapColumn(index, event.target.value)}
                    className="w-full rounded-lg border-0 py-1.5 pr-8 pl-3 text-sm ring-1 ring-slate-300 ring-inset focus:ring-2 focus:ring-brand-600">
                    {fieldOptions.map((option) => <option key={option.value} value={option.value}>{option.label}</option>)}
                  </select>
                </Td>
              </tr>
            ))}
          </tbody>
        </Table>
      </Card>

      <Card>
        <CardHeader title="2. Opções" />
        <div className="grid gap-4 p-5 sm:grid-cols-2">
          <SelectField label="Registros que já existem" value={options.duplicate_strategy} onChange={(event) => change('duplicate_strategy', event.target.value as 'skip' | 'update')}
            options={[{ value: 'skip', label: 'Ignorar (não alterar o que já existe)' }, { value: 'update', label: 'Atualizar com os dados da planilha' }]}
            hint="Campos vazios na planilha nunca apagam dados existentes." />
          {item.kind !== 'companies' && (
            <SelectField label="Base legal dos contatos (LGPD)" placeholder="Selecione" value={options.legal_basis ?? ''}
              onChange={(event) => change('legal_basis', (event.target.value || undefined) as ImportOptions['legal_basis'])} options={legalBasisOptions}
              hint="Obrigatória: registra por que a organização pode tratar esses dados." />
          )}
          <InputField label="Origem" value={options.source ?? ''} onChange={(event) => change('source', event.target.value)} placeholder="Ex.: Feira 2026, lista comprada" hint="Gravada nos registros criados." />
          <TagInput label="Tags para todos os registros" value={options.tags ?? []} onChange={(tags) => change('tags', tags)} />
          {item.kind === 'leads' && (
            <>
              <SelectField label="Etapa inicial" placeholder="Primeira etapa do pipeline" value={options.pipeline_stage_id ?? ''}
                onChange={(event) => change('pipeline_stage_id', event.target.value || undefined)}
                options={(stages.data ?? []).filter((stage) => stage.kind === 'open').map((stage) => ({ value: stage.id, label: stage.name }))} />
              {canAssign ? (
                <SelectField label="Responsável padrão" placeholder="Sem responsável" value={options.auto_assign ? AUTO_ASSIGN : options.owner_id ?? ''}
                  onChange={(event) => chooseOwner(event.target.value)}
                  options={[...(autoAssignAvailable ? [autoAssignOption] : []), ...(members.data ?? []).map((member) => ({ value: member.id, label: member.name }))]}
                  hint="Usado quando a linha não tem o e-mail do responsável." />
              ) : (
                <SelectField label="Responsável" value={options.owner_id ?? ''} onChange={(event) => change('owner_id', event.target.value || undefined)}
                  options={[{ value: '', label: 'Sem responsável' }, ...(user ? [{ value: user.id, label: `${user.name} (você)` }] : [])]} />
              )}
            </>
          )}
        </div>
        <div className="flex justify-end border-t border-slate-200 px-5 py-3">
          <Button variant={previewed ? 'secondary' : 'primary'} loading={configure.isPending} onClick={runPreview}>Pré-visualizar</Button>
        </div>
      </Card>

      {preview && (
        <Card>
          <CardHeader title="3. Pré-visualização" description={`Resultado das primeiras ${preview.length} linhas, sem gravar nada. O restante segue as mesmas regras.`}
            actions={<Button loading={start.isPending} onClick={runStart}>Importar planilha</Button>} />
          <Table>
            <thead className="bg-slate-50"><tr><Th>Linha</Th><Th>Resultado</Th><Th>Dados</Th></tr></thead>
            <tbody className="divide-y divide-slate-100">
              {preview.map((row) => (
                <tr key={row.line}>
                  <Td>{row.line}</Td>
                  <Td>
                    <Badge tone={outcomeLabels[row.outcome].tone}>{outcomeLabels[row.outcome].label}</Badge>
                    {row.messages?.map((message) => <p key={message} className="mt-1 text-xs whitespace-normal text-red-700">{message}</p>)}
                  </Td>
                  <Td className="text-xs whitespace-normal text-slate-600">
                    {Object.entries(row.values).slice(0, 5).map(([key, value]) => <span key={key} className="mr-3"><span className="text-slate-400">{labelOf(key)}:</span> {value}</span>)}
                  </Td>
                </tr>
              ))}
            </tbody>
          </Table>
        </Card>
      )}
    </>
  )
}

function ProgressStep({ item }: { item: DataImport }) {
  const running = item.status === 'queued' || item.status === 'processing'
  const percent = item.total_rows > 0 ? Math.round((item.processed_rows / item.total_rows) * 100) : 0
  const stats = [
    ['Novos', item.created_count], ['Atualizados', item.updated_count], ['Ignorados (duplicados)', item.skipped_count], ['Com erro', item.failed_count],
  ] as const

  return (
    <>
      {item.status === 'failed' && <Alert tone="error" title="A importação falhou">{item.error_message}</Alert>}
      <Card className="p-5">
        {running ? (
          <div className="space-y-2">
            <p className="text-sm text-slate-600">{item.status === 'queued' ? 'Na fila…' : `Processando ${item.processed_rows} de ${item.total_rows} linhas`}</p>
            <div className="h-2 overflow-hidden rounded-full bg-slate-100" role="progressbar" aria-valuenow={percent} aria-valuemin={0} aria-valuemax={100} aria-label="Progresso da importação">
              <div className="h-full bg-brand-600 transition-all" style={{ width: `${percent}%` }} />
            </div>
            <p className="text-xs text-slate-500">Você pode sair desta tela: a importação continua em segundo plano.</p>
          </div>
        ) : item.status === 'completed' && (
          <p className="flex items-center gap-2 text-sm font-medium text-emerald-700">
            <CheckCircle2 className="size-4" aria-hidden="true" />{item.processed_rows} linhas processadas.
            <Link to={listPath[item.kind]} className="ml-auto text-brand-700 hover:underline">Ver {importKindLabels[item.kind].toLowerCase()}</Link>
          </p>
        )}
        <dl className="mt-4 grid grid-cols-2 gap-4 sm:grid-cols-4">
          {stats.map(([label, value]) => (
            <div key={label} className="rounded-lg bg-slate-50 p-3">
              <dt className="text-xs text-slate-500">{label}</dt>
              <dd className="text-xl font-semibold text-slate-900">{value}</dd>
            </div>
          ))}
        </dl>
      </Card>
      {(item.row_errors?.length ?? 0) > 0 && (
        <Card>
          <CardHeader title="Linhas com erro" description={item.failed_count > (item.row_errors?.length ?? 0) ? `Mostrando as primeiras ${item.row_errors?.length} de ${item.failed_count}.` : 'Corrija na planilha e importe só essas linhas de novo.'} />
          <div className="max-h-96 overflow-y-auto">
            <Table>
              <thead className="sticky top-0 bg-slate-50"><tr><Th>Linha</Th><Th>Problema</Th></tr></thead>
              <tbody className="divide-y divide-slate-100">
                {item.row_errors?.map((rowError) => (
                  <tr key={rowError.line}><Td>{rowError.line}</Td><Td className="whitespace-normal">{rowError.messages.join('; ')}</Td></tr>
                ))}
              </tbody>
            </Table>
          </div>
        </Card>
      )}
    </>
  )
}
