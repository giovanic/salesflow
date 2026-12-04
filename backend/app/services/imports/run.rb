module Imports
  # Percorre as linhas da planilha aplicando o mapeamento. Cada linha tem a própria transação:
  # uma linha com erro não desfaz as outras. `preview` processa as primeiras linhas e desfaz tudo.
  class Run < ApplicationService
    PROGRESS_EVERY = 100

    class TooManyRows < ApplicationError::BusinessRule; end

    def initialize(import)
      @import = import
      @importer = RowImporter.new(import)
    end

    def call
      total = count_rows
      if total > DataImport::MAX_ROWS
        raise TooManyRows, "A planilha tem #{total} linhas; o limite é #{DataImport::MAX_ROWS} por importação"
      end

      @import.update!(status: "processing", started_at: Time.current, total_rows: total, processed_rows: 0,
        created_count: 0, updated_count: 0, skipped_count: 0, failed_count: 0, row_errors: [])
      counts = Hash.new(0)
      errors = []

      each_data_row do |values, line, index|
        outcome, messages = process(values)
        counts[outcome] += 1
        errors << { line: line, messages: messages } if messages && errors.size < DataImport::MAX_ERRORS
        save_progress(index + 1, counts, errors) if ((index + 1) % PROGRESS_EVERY).zero?
      end

      save_progress(counts.values.sum, counts, errors, status: "completed", finished_at: Time.current)
    end

    # Primeiras `size` linhas com o resultado que teriam, sem gravar nada.
    def preview(size)
      results = []
      ActiveRecord::Base.transaction do
        each_data_row do |values, line, index|
          break if index >= size

          outcome, messages = process(values)
          results << { line: line, values: values.compact_blank, outcome: outcome.to_s, messages: messages }.compact
        end
        raise ActiveRecord::Rollback
      end
      results
    end

    private

    def process(values)
      outcome = ActiveRecord::Base.transaction(requires_new: true) { @importer.call(values) }
      [ outcome, nil ]
    rescue ActiveRecord::RecordInvalid => e
      [ :failed, e.record.errors.full_messages ]
    rescue ActiveRecord::RecordNotFound
      [ :failed, [ "Registro de referência não encontrado" ] ]
    rescue ActiveRecord::RecordNotUnique
      [ :failed, [ "Registro duplicado na mesma planilha ou em importação simultânea" ] ]
    rescue ApplicationError => e
      [ :failed, [ e.message ] ]
    end

    def each_data_row
      mapping = @import.mapping
      @import.file.open do |file|
        Reader.new(file.path, @import.filename).each_row.lazy.drop(1).each_with_index do |(row, line), index|
          values = mapping.each_with_index.with_object({}) do |(field, column), result|
            result[field] = row[column] if field.present?
          end
          yield values, line, index
        end
      end
    end

    def count_rows
      @import.file.open { |file| Reader.new(file.path, @import.filename).each_row.count - 1 }
    end

    def save_progress(processed, counts, errors, **attributes)
      @import.update!(processed_rows: processed, created_count: counts[:created], updated_count: counts[:updated],
        skipped_count: counts[:skipped], failed_count: counts[:failed], row_errors: errors, **attributes)
    end
  end
end
