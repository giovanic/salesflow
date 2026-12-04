import { useState } from 'react'
import { Lock, Plus } from 'lucide-react'
import { Alert, Badge, Button, Card, CardHeader, Dialog, InputField, PageLoader } from '@/components/ui'
import { useSession } from '@/features/auth/session'
import { useDeleteRole, usePermissionCatalog, useRoles, useSaveRole } from '@/features/members/api'
import { ApiError } from '@/lib/api'
import type { Role } from '@/lib/types'
import { toast } from '@/stores/toast'

const groupLabels: Record<string, string> = {
  organization: 'Organização', members: 'Membros', teams: 'Equipes', crm: 'CRM', campaigns: 'Campanhas e cadências',
  inbox: 'Caixa de entrada', meetings: 'Reuniões', analytics: 'Indicadores', integrations: 'Integrações',
  ai: 'AI Copilot', privacy: 'Privacidade (LGPD)', administration: 'Administração',
}

export function RolesPage() {
  const { can } = useSession()
  const roles = useRoles()
  const [editing, setEditing] = useState<Role | 'new' | null>(null)
  const canManage = can('roles.manage')

  return (
    <Card>
      <CardHeader
        title="Funções e permissões"
        description="Cada membro tem uma função. Funções definem o que a pessoa pode ver e fazer."
        actions={canManage && <Button size="sm" onClick={() => setEditing('new')}><Plus className="size-4" aria-hidden="true" />Nova função</Button>}
      />
      {roles.isPending ? (
        <PageLoader />
      ) : roles.isError ? (
        <div className="p-5"><Alert tone="error">Não foi possível carregar as funções.</Alert></div>
      ) : (
        <ul className="divide-y divide-slate-100">
          {roles.data.map((role) => (
            <li key={role.id} className="flex flex-wrap items-center gap-3 px-5 py-4">
              <div className="min-w-0 flex-1">
                <p className="flex items-center gap-2 font-medium text-slate-900">
                  {role.name}
                  {role.system ? <Badge>Padrão</Badge> : <Badge tone="brand">Personalizada</Badge>}
                  {!role.editable && <Lock className="size-3.5 text-slate-400" aria-label="Não editável" />}
                </p>
                {role.description && <p className="text-sm text-slate-500">{role.description}</p>}
              </div>
              <span className="text-sm text-slate-500">{role.members_count ?? 0} membro(s) · {role.permissions.length} permissões</span>
              {canManage && role.editable && <Button size="sm" variant="ghost" onClick={() => setEditing(role)}>Editar</Button>}
            </li>
          ))}
        </ul>
      )}
      {editing && <RoleEditor role={editing === 'new' ? null : editing} onClose={() => setEditing(null)} />}
    </Card>
  )
}

function RoleEditor({ role, onClose }: { role: Role | null; onClose: () => void }) {
  const catalog = usePermissionCatalog()
  const save = useSaveRole()
  const destroy = useDeleteRole()
  const { membership } = useSession()
  const [name, setName] = useState(role?.name ?? '')
  const [selected, setSelected] = useState(new Set(role?.permissions ?? []))
  const [error, setError] = useState<string | null>(null)
  const mine = new Set(membership?.permissions ?? [])

  const toggle = (key: string) => {
    const next = new Set(selected)
    if (next.has(key)) next.delete(key)
    else next.add(key)
    setSelected(next)
  }

  const submit = async () => {
    setError(null)
    if (name.trim().length < 2) return setError('Informe o nome da função.')
    try {
      await save.mutateAsync({ id: role?.id, name: name.trim(), permissions: [...selected] })
      toast.success(role ? 'Função atualizada' : 'Função criada')
      onClose()
    } catch (err) {
      setError(err instanceof ApiError ? err.message : 'Erro inesperado.')
    }
  }

  const remove = async () => {
    if (!role) return
    try {
      await destroy.mutateAsync(role.id)
      toast.success('Função excluída')
      onClose()
    } catch (err) {
      setError(err instanceof ApiError ? err.message : 'Erro inesperado.')
    }
  }

  return (
    <Dialog
      open
      onClose={onClose}
      title={role ? `Editar ${role.name}` : 'Nova função'}
      description="Você só pode conceder permissões que você mesmo possui."
      footer={
        <>
          {role && !role.system && <Button variant="ghost" className="mr-auto text-red-700" loading={destroy.isPending} onClick={remove}>Excluir</Button>}
          <Button variant="secondary" onClick={onClose}>Cancelar</Button>
          <Button loading={save.isPending} onClick={submit}>Salvar</Button>
        </>
      }
    >
      <div className="max-h-[60vh] space-y-4 overflow-y-auto pr-1">
        {error && <Alert tone="error">{error}</Alert>}
        <InputField label="Nome" value={name} onChange={(event) => setName(event.target.value)} disabled={role?.system} hint={role?.system ? 'O nome das funções padrão não muda.' : undefined} />
        {catalog.isPending ? (
          <PageLoader />
        ) : (
          catalog.data?.map((group) => (
            <fieldset key={group.group}>
              <legend className="mb-1.5 text-xs font-semibold tracking-wide text-slate-500 uppercase">{groupLabels[group.group] ?? group.group}</legend>
              <div className="space-y-1">
                {group.permissions.map((permission) => {
                  const locked = !mine.has(permission.key) && !selected.has(permission.key)
                  return (
                    <label key={permission.key} className={`flex items-start gap-2 rounded-md px-2 py-1 text-sm ${locked ? 'text-slate-400' : 'hover:bg-slate-50'}`}>
                      <input type="checkbox" className="mt-0.5 rounded border-slate-300 text-brand-600" checked={selected.has(permission.key)} disabled={locked} onChange={() => toggle(permission.key)} />
                      <span>{permission.label}<span className="ml-1 font-mono text-[11px] text-slate-400">{permission.key}</span></span>
                    </label>
                  )
                })}
              </div>
            </fieldset>
          ))
        )}
      </div>
    </Dialog>
  )
}
