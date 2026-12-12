module Organizations
  # Logo que vai na assinatura dos e-mails aos contatos. Só PNG: a tela converte e reduz a imagem antes de enviar, e o
  # tamanho sai do cabeçalho do arquivo, sem biblioteca de imagens no servidor. SVG não entra: e-mail não mostra e pode
  # levar script.
  class SaveLogo < ApplicationService
    MAX_BYTES = 200.kilobytes
    MAX_WIDTH = 640
    MAX_HEIGHT = 320
    SIGNATURE = "\x89PNG\r\n\x1A\n\0\0\0\rIHDR".b.freeze

    def initialize(organization:, file:)
      @organization = organization
      @file = file
    end

    def call
      return remove if @file.nil?

      data = @file.read(MAX_BYTES + 1).to_s.b
      width, height = data.byteslice(16, 8).to_s.unpack("NN") if data.start_with?(SIGNATURE)
      invalid!("Envie o logo em PNG") if width.to_i.zero? || height.to_i.zero?
      invalid!("O logo pode ter até 200 KB") if data.bytesize > MAX_BYTES
      invalid!("O logo pode ter até #{MAX_WIDTH} × #{MAX_HEIGHT} pixels") if width > MAX_WIDTH || height > MAX_HEIGHT

      save do
        @organization.logo.attach(io: StringIO.new(data), filename: "logo.png", content_type: "image/png", identify: false,
          metadata: { logo_width: width, logo_height: height, analyzed: true })
      end
    end

    private

    def remove
      save { @organization.logo.purge_later } if @organization.logo.attached?
      @organization
    end

    def save
      yield
      AuditLog.record!("organization.logo_changed", auditable: @organization, metadata: { removed: @file.nil? })
      @organization
    end

    def invalid!(message) = raise(ApplicationError::BusinessRule.new(message, code: "invalid_logo"))
  end
end
