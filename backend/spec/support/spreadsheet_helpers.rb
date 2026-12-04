require "zip"

# Arquivos de planilha para os testes de importação.
module SpreadsheetHelpers
  def csv_upload(rows, separator: ",", encoding: "UTF-8", filename: "planilha.csv")
    content = rows.map { |row| row.join(separator) }.join("\n")
    content = content.encode(encoding) unless encoding == "UTF-8"
    build_upload(content.b, filename, "text/csv")
  end

  # XLSX mínimo como o Excel gera (uma aba, estilos, textos inline), sem gems extras.
  def xlsx_upload(rows, filename: "planilha.xlsx")
    buffer = Zip::OutputStream.write_buffer do |zip|
      xlsx_parts(rows).each do |path, xml|
        zip.put_next_entry(path)
        zip.write(xml)
      end
    end
    build_upload(buffer.string, filename, "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet")
  end

  private

  def build_upload(content, filename, content_type)
    file = Tempfile.new([ "upload", File.extname(filename) ], binmode: true)
    file.write(content)
    file.rewind
    Rack::Test::UploadedFile.new(file.path, content_type, true, original_filename: filename)
  end

  def xlsx_parts(rows)
    sheet_rows = rows.each_with_index.map do |row, r|
      cells = row.each_with_index.map do |value, c|
        ref = "#{('A'.ord + c).chr}#{r + 1}"
        if value.is_a?(Numeric)
          %(<c r="#{ref}"><v>#{value}</v></c>)
        else
          %(<c r="#{ref}" t="inlineStr"><is><t>#{ERB::Util.html_escape(value)}</t></is></c>)
        end
      end
      %(<row r="#{r + 1}">#{cells.join}</row>)
    end
    ns = 'xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"'
    rel = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
    {
      "[Content_Types].xml" => <<~XML,
        <?xml version="1.0" encoding="UTF-8"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
          <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
          <Default Extension="xml" ContentType="application/xml"/>
          <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
          <Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
          <Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>
        </Types>
      XML
      "_rels/.rels" => <<~XML,
        <?xml version="1.0" encoding="UTF-8"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
          <Relationship Id="rId1" Type="#{rel}/officeDocument" Target="xl/workbook.xml"/>
        </Relationships>
      XML
      "xl/workbook.xml" => <<~XML,
        <?xml version="1.0" encoding="UTF-8"?>
        <workbook #{ns} xmlns:r="#{rel}"><sheets><sheet name="Leads" sheetId="1" r:id="rId1"/></sheets></workbook>
      XML
      "xl/_rels/workbook.xml.rels" => <<~XML,
        <?xml version="1.0" encoding="UTF-8"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
          <Relationship Id="rId1" Type="#{rel}/worksheet" Target="worksheets/sheet1.xml"/>
          <Relationship Id="rId2" Type="#{rel}/styles" Target="styles.xml"/>
        </Relationships>
      XML
      "xl/styles.xml" => <<~XML,
        <?xml version="1.0" encoding="UTF-8"?>
        <styleSheet #{ns}><fonts count="1"><font/></fonts><fills count="1"><fill/></fills>
        <borders count="1"><border/></borders><cellStyleXfs count="1"><xf/></cellStyleXfs>
        <cellXfs count="1"><xf/></cellXfs></styleSheet>
      XML
      "xl/worksheets/sheet1.xml" => <<~XML
        <?xml version="1.0" encoding="UTF-8"?>
        <worksheet #{ns}><sheetData>#{sheet_rows.join}</sheetData></worksheet>
      XML
    }
  end
end

RSpec.configure { |config| config.include SpreadsheetHelpers }
