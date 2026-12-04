module Imports
  # Recebe o arquivo, lê o cabeçalho e sugere o mapeamento das colunas. Com `Idempotency-Key`,
  # reenviar o mesmo pedido devolve a importação já criada em vez de criar outra.
  class Create < ApplicationService
    def initialize(actor:, kind:, file:, idempotency_key: nil)
      @actor = actor
      @kind = kind.to_s
      @file = file
      @idempotency_key = idempotency_key.to_s.strip.first(255).presence
    end

    # Devolve [importação, criada_agora?]
    def call
      existing = find_existing
      return [ existing, false ] if existing

      validate_file!
      headers, = Reader.new(@file.path, @file.original_filename).headers_and_sample(1)
      import = DataImport.new(kind: @kind, user: @actor.user, filename: filename, headers: headers,
        mapping: Fields.suggest(@kind, headers), options: default_options, idempotency_key: @idempotency_key)
      import.file.attach(io: File.open(@file.path), filename: filename, content_type: @file.content_type)
      import.save!
      [ import, true ]
    rescue ActiveRecord::RecordNotUnique
      [ find_existing || raise, false ]
    end

    private

    def find_existing
      return unless @idempotency_key

      existing = DataImport.find_by(idempotency_key: @idempotency_key)
      return unless existing
      return existing if existing.user_id == @actor.user_id && existing.kind == @kind

      raise ApplicationError::Conflict, "Idempotency-Key já usada em outra importação"
    end

    def validate_file!
      raise ActionController::ParameterMissing, :file unless @file.respond_to?(:path)
      raise ApplicationError::BusinessRule, "Tipo de importação inválido" unless DataImport::KINDS.include?(@kind)
      unless Reader.supported?(@file.original_filename)
        raise Reader::InvalidFile, "Formato não suportado: envie .csv ou .xlsx (planilhas .xls precisam ser salvas como .xlsx)"
      end
      return if @file.size <= DataImport::MAX_BYTES

      raise Reader::InvalidFile, "O arquivo passa de #{DataImport::MAX_BYTES / 1.megabyte} MB"
    end

    def filename = File.basename(@file.original_filename.to_s).first(255)

    def default_options
      { "duplicate_strategy" => "skip" }
    end
  end
end
