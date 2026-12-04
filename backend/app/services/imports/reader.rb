require "csv"

module Imports
  # Lê planilhas CSV (separador e codificação detectados) e XLSX (primeira aba) como linhas de texto.
  class Reader
    class InvalidFile < ApplicationError::BusinessRule; end

    CSV_EXTENSIONS = %w[.csv .txt].freeze
    XLSX_EXTENSIONS = %w[.xlsx].freeze
    ZIP_MAGIC = "PK\x03\x04".b

    def self.supported?(filename)
      (CSV_EXTENSIONS + XLSX_EXTENSIONS).include?(File.extname(filename.to_s).downcase)
    end

    def initialize(path, filename)
      @path = path
      @format = XLSX_EXTENSIONS.include?(File.extname(filename.to_s).downcase) ? :xlsx : :csv
    end

    # Cada linha não vazia como [textos sem espaços nas pontas, número da linha no arquivo].
    # A primeira é o cabeçalho.
    def each_row(&block)
      return enum_for(:each_row) unless block

      @format == :xlsx ? each_xlsx_row(&block) : each_csv_row(&block)
    end

    def headers_and_sample(size)
      rows = each_row.first(size + 1).map(&:first)
      headers = rows.shift
      raise InvalidFile, "O arquivo está vazio" if headers.nil? || headers.all?(&:blank?)
      raise InvalidFile, "O arquivo não tem linhas de dados abaixo do cabeçalho" if rows.empty?

      [ headers.each_with_index.map { |header, index| header.presence || "Coluna #{index + 1}" }, rows ]
    end

    private

    def each_csv_row
      content = File.binread(@path)
      raise InvalidFile, "Arquivo inválido: envie um CSV ou XLSX" if content.start_with?(ZIP_MAGIC)

      content = to_utf8(content)
      csv = CSV.new(content, col_sep: separator(content), liberal_parsing: true)
      csv.each do |row|
        values = row.map { |value| value.to_s.strip }
        yield values, csv.lineno unless values.all?(&:empty?)
      end
    rescue CSV::MalformedCSVError => e
      raise InvalidFile, "CSV inválido: #{e.message}"
    end

    # Planilhas salvas pelo Excel em português costumam vir em Windows-1252 e com ';'.
    def to_utf8(content)
      content = content.delete_prefix("\xEF\xBB\xBF".b)
      utf8 = content.dup.force_encoding(Encoding::UTF_8)
      utf8.valid_encoding? ? utf8 : content.force_encoding(Encoding::Windows_1252).encode(Encoding::UTF_8)
    end

    def separator(content)
      first_line = content.each_line.first.to_s
      [ ";", ",", "\t" ].max_by { |candidate| first_line.count(candidate) }
    end

    def each_xlsx_row
      raise InvalidFile, "Arquivo inválido: envie um CSV ou XLSX" unless File.binread(@path, 4) == ZIP_MAGIC

      sheet = Roo::Excelx.new(@path, file_warning: :ignore)
      sheet.each_row_streaming(pad_cells: true).with_index(1) do |cells, index|
        values = cells.map { |cell| cell_text(cell) }
        line = cells.compact.first&.coordinate&.row || index
        yield values, line unless values.all?(&:empty?)
      end
    rescue Zip::Error, Roo::Error, ArgumentError, IOError => e
      raise InvalidFile, "Não foi possível ler a planilha XLSX (#{e.class.name.demodulize})"
    end

    # Números inteiros não podem virar "123.0" (CNPJ, telefone).
    def cell_text(cell)
      value = cell&.value
      case value
      when Float then value == value.floor ? value.to_i.to_s : value.to_s
      when Date, Time, DateTime then value.to_date.iso8601
      else value.to_s.strip
      end
    end
  end
end
