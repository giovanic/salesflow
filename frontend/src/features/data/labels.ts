import type { DataExport, ImportStatus } from '@/lib/types'

type Tone = 'neutral' | 'brand' | 'success' | 'warning' | 'danger'

export const importStatus: Record<ImportStatus, { label: string; tone: Tone }> = {
  pending: { label: 'Aguardando mapeamento', tone: 'warning' },
  queued: { label: 'Na fila', tone: 'brand' },
  processing: { label: 'Processando', tone: 'brand' },
  completed: { label: 'Concluída', tone: 'success' },
  failed: { label: 'Falhou', tone: 'danger' },
}

export const exportStatus: Record<DataExport['status'], { label: string; tone: Tone }> = {
  queued: { label: 'Na fila', tone: 'brand' },
  processing: { label: 'Gerando', tone: 'brand' },
  completed: { label: 'Pronta', tone: 'success' },
  failed: { label: 'Falhou', tone: 'danger' },
}

export const outcomeLabels = {
  created: { label: 'Novo', tone: 'success' },
  updated: { label: 'Atualiza', tone: 'brand' },
  skipped: { label: 'Duplicado (ignora)', tone: 'neutral' },
  failed: { label: 'Erro', tone: 'danger' },
} as const
