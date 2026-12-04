# Executa uma importação na fila "imports". Quem iniciou precisa continuar com permissão para importar;
# o histórico dos registros criados aponta para essa pessoa e para a importação.
class DataImportJob < TenantJob
  queue_as :imports

  def perform(_organization_id, import_id)
    import = DataImport.find(import_id)
    return unless import.queued? || import.processing?

    membership = import.user&.membership_in(import.organization_id)
    context = AuthorizationContext.new(user: import.user, membership: membership)
    unless membership && DataImportPolicy.new(context, import).start?
      return fail!(import, "Quem iniciou a importação não tem mais permissão para importar")
    end

    Current.set(user: import.user, membership: membership, data_import: import) { Imports::Run.call(import) }
  rescue Imports::Reader::InvalidFile, Imports::Run::TooManyRows => e
    fail!(import, e.message)
  rescue StandardError => e
    Rails.error.report(e, handled: true, context: { data_import_id: import_id })
    fail!(import, "Erro inesperado ao processar a planilha") if import
  end

  private

  def fail!(import, message)
    import.update!(status: "failed", error_message: message, finished_at: Time.current)
  end
end
