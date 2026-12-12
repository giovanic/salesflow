require "rails_helper"

RSpec.describe Messaging::EmailBuilder do
  let!(:org) { create_organization }
  let(:account) do
    within_tenant(org) do
      create(:channel_account, default: true, settings: { "from_address" => "sofia@empresa.com.br", "from_name" => "Sofia" })
    end
  end
  let(:contact) { within_tenant(org) { create(:contact, name: "Ana", email: "ana@cliente.com.br") } }

  def enqueue(**options)
    within_tenant(org) do
      Messaging::Enqueue.call(contact: contact, lead: nil, channel: "email", account: account, subject: "Proposta",
        body: "Linha 1\nLinha 2", idempotency_key: SecureRandom.hex, **options)
    end
  end

  def build(message) = within_tenant(org) { described_class.build(message) }

  it "monta remetente, destinatário, Message-ID estável e as duas versões do corpo" do
    message = enqueue
    mail = build(message)

    expect(mail.from).to eq([ "sofia@empresa.com.br" ])
    expect(mail[:from].display_names).to eq([ "Sofia" ])
    expect(mail.to).to eq([ "ana@cliente.com.br" ])
    expect(mail.subject).to eq("Proposta")
    expect("<#{mail.message_id}>").to eq(message.email_message_id)
    expect(message.email_message_id).to end_with("@empresa.com.br>")
    expect(mail.text_part.decoded).to include("Linha 1\nLinha 2")
    expect(mail.html_part.decoded).to include("Linha 1<br>Linha 2")
  end

  it "inclui o rodapé e os cabeçalhos de descadastro em um clique" do
    mail = build(enqueue)
    token = mail.text_part.decoded[%r{Descadastre-se: http://localhost:5173/descadastro/(\S+)}, 1]

    expect(mail["List-Unsubscribe"].value).to eq("<http://localhost:5173/api/v1/unsubscribe/#{token}>")
    target = Privacy::UnsubscribeToken.resolve(token)
    expect(target).to have_attributes(organization: org, channel: "email", address: contact.email.downcase)
    expect(mail["List-Unsubscribe-Post"].value).to eq("List-Unsubscribe=One-Click")
  end

  it "responde na mesma thread com In-Reply-To e References" do
    first = enqueue
    within_tenant(org) { first.update!(status: "sent") }
    reply = enqueue(in_reply_to: first.email_message_id, subject: "Re: Proposta")

    mail = build(reply)
    expect(mail.in_reply_to).to eq(first.email_message_id.delete("<>"))
    expect(Array(mail.references)).to include(first.email_message_id.delete("<>"))
  end

  it "escapa HTML do corpo" do
    mail = build(enqueue(body: "<script>alert(1)</script>"))
    expect(mail.html_part.decoded).to include("&lt;script&gt;")
  end

  describe "assinatura" do
    def save_logo(data)
      within_tenant(org) { Organizations::SaveLogo.call(organization: org, file: StringIO.new(data)) }
    end

    it "fecha com o nome da caixa, as linhas da assinatura e a organização, no HTML e no texto" do
      within_tenant(org) { account.update!(settings: account.settings.merge("signature" => "Sofia | Diretora comercial\r\n(48) 3333-4444")) }
      mail = build(enqueue)

      expect(mail.text_part.decoded).to include("Linha 2\n\nSofia\nDiretora comercial\n(48) 3333-4444\n#{org.name}\n\n--\n")
      expect(mail.html_part.decoded).to include("Diretora comercial", "(48) 3333-4444", ERB::Util.html_escape(org.name))
    end

    it "não repete o nome nem a assinatura que o texto já traz no fim" do
      within_tenant(org) { account.update!(settings: account.settings.merge("signature" => "Equipe Comercial")) }

      expect(build(enqueue(body: "Olá\n\nAbraços,\nSofia")).text_part.decoded).to start_with("Olá\n\nAbraços,\n\nSofia\nEquipe Comercial\n")
      expect(build(enqueue(body: "Olá\n\nEquipe Comercial")).text_part.decoded.scan("Equipe Comercial").size).to eq(1)
    end

    it "não corta uma palavra que só começa com o nome" do
      within_tenant(org) { account.update!(settings: account.settings.merge("from_name" => "Ana", "signature" => "Analista de vendas")) }
      expect(build(enqueue).text_part.decoded).to include("\nAna\nAnalista de vendas\n")
    end

    it "leva o logo dentro do e-mail, reduzido sem deformar, e sem logo usa a inicial" do
      without = build(enqueue)
      expect(without.html_part.decoded).to include(">#{org.name.first.upcase}</td>").and(satisfy { !_1.include?("<img") })
      save_logo(png(width: 400, height: 88))
      mail = Mail.new(build(enqueue).encoded)

      expect(mail.mime_type).to eq("multipart/alternative")
      expect(mail.parts.map(&:mime_type)).to eq([ "text/plain", "multipart/related" ])
      image = mail.parts.last.parts.last
      expect(mail.html_part.decoded).to include(%(src="cid:#{image.cid}" width="160" height="35"))
      expect(image.decoded.b).to eq(png(width: 400, height: 88))
    end

    it "envia com a inicial quando o arquivo do logo sumiu" do
      save_logo(png)
      org.logo.blob.service.delete(org.logo.key)
      expect(build(enqueue).html_part.decoded).to include(">#{org.name.first.upcase}</td>").and(satisfy { !_1.include?("<img") })
    end
  end
end
