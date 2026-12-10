module Ai
  module Context
    # Minimização dos textos livres (notas, corpos de atividade e de mensagem) antes de irem ao provedor:
    # tira e-mails, telefones e CPF/CNPJ que aparecem no meio do texto e corta o tamanho.
    module Scrub
      EMAIL = /[\w.+-]+@[\w-]+(?:\.[\w-]+)+/
      DOCUMENT = %r{\b\d{2,3}\.?\d{3}\.?\d{3}(?:/?\d{4})?-?\d{2}\b}
      PHONE = /(?:\+?\d{1,3}[\s.-]?)?(?:\(?\d{2}\)?[\s.-]?)?\d{4,5}[\s.-]?\d{4}\b/

      module_function

      def text(value, limit)
        return nil if value.blank?

        value.to_s.gsub(EMAIL, "[e-mail]").gsub(DOCUMENT, "[documento]").gsub(PHONE, "[telefone]").strip.truncate(limit)
      end
    end
  end
end
