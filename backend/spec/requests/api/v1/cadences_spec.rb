require "rails_helper"

RSpec.describe "Cadências", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:manager) { create(:user, name: "Gustavo Gestor") }
  let(:sdr) { create(:user, name: "Sofia SDR") }

  before do
    add_member(org, user: manager, role: "sales_manager")
    add_member(org, user: sdr, role: "sdr")
  end

  let(:steps) do
    [
      { kind: "email", wait_minutes: 0, subject: "Ideia para a {{empresa.nome|sua empresa}}",
        body: "Oi {{contato.primeiro_nome}}, tudo bem?\n{{remetente.assinatura}}" },
      { kind: "whatsapp", wait_minutes: 2 * 24 * 60, template_name: "primeiro_contato", template_language: "pt_BR",
        template_params: [ "{{contato.primeiro_nome}}", "{{remetente.nome}}" ] },
      { kind: "call", wait_minutes: 24 * 60, body: "Ligar e confirmar interesse" },
      { kind: "email", wait_minutes: 3 * 24 * 60, reply_in_thread: true, body: "Voltando ao assunto, {{contato.primeiro_nome}}." }
    ]
  end

  def create_cadence(**extra)
    post "/api/v1/cadences", params: { name: "Outbound padrão", description: "Primeiro contato", steps: steps, **extra },
      as: :json
  end

  context "como gestor (campaigns.manage)" do
    before { sign_in_to(org, manager) }

    it "cria a cadência com passos em ordem e janela padrão" do
      create_cadence

      expect(response).to have_http_status(:created)
      expect(data).to include("name" => "Outbound padrão", "status" => "draft", "send_days" => [ 1, 2, 3, 4, 5 ],
        "send_start_minute" => 540, "send_end_minute" => 1080, "stop_on_meeting" => true, "locked" => false)
      expect(data["steps"].map { |s| [ s["position"], s["kind"], s["wait_minutes"] ] })
        .to eq([ [ 1, "email", 0 ], [ 2, "whatsapp", 2880 ], [ 3, "call", 1440 ], [ 4, "email", 4320 ] ])
      expect(data["steps"][1]["template_params"]).to eq([ "{{contato.primeiro_nome}}", "{{remetente.nome}}" ])
    end

    it "reordena, edita e remove passos" do
      create_cadence
      id = data["id"]
      current = data["steps"]
      reordered = [ current[2], current[0].merge("subject" => "Novo assunto") ]

      patch "/api/v1/cadences/#{id}", params: { steps: reordered }, as: :json

      expect(response).to have_http_status(:ok)
      expect(data["steps"].map { |s| [ s["id"], s["position"] ] }).to eq([ [ current[2]["id"], 1 ], [ current[0]["id"], 2 ] ])
      expect(data["steps"][1]["subject"]).to eq("Novo assunto")
    end

    it "recusa variável desconhecida apontando o passo" do
      post "/api/v1/cadences", params: { name: "X", steps: [ { kind: "email", wait_minutes: 0, subject: "Oi",
        body: "Oi {{contato.idade}}" } ] }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(json.dig("error", "message")).to include("contato.idade")
    end

    it "exige modelo no passo de WhatsApp", openapi: false do
      post "/api/v1/cadences", params: { name: "X", steps: [ { kind: "whatsapp", wait_minutes: 0 } ] }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "exige assunto no primeiro e-mail", openapi: false do
      post "/api/v1/cadences", params: { name: "X", steps: [ { kind: "email", wait_minutes: 0, body: "Oi" } ] }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "não ativa sem passos", openapi: false do
      post "/api/v1/cadences", params: { name: "Vazia", status: "active", steps: [] }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "ativa e muda a janela de envio" do
      create_cadence
      patch "/api/v1/cadences/#{data['id']}", params: { status: "active", send_days: [ 1, 3, 5 ], send_start_minute: 600,
        send_end_minute: 960 }, as: :json
      expect(data).to include("status" => "active", "send_days" => [ 1, 3, 5 ], "send_start_minute" => 600)
    end

    it "duplica como rascunho" do
      create_cadence
      post "/api/v1/cadences/#{data['id']}/duplicate"
      expect(response).to have_http_status(:created)
      expect(data).to include("name" => "Outbound padrão (cópia)", "status" => "draft")
      expect(data["steps"].size).to eq(4)
    end

    it "pré-visualiza com um lead" do
      company = within_tenant(org) { create(:company, name: "Acme") }
      contact = within_tenant(org) { create(:contact, name: "Ana Souza", company: company) }
      lead = within_tenant(org) { create(:lead, contact: contact, owner: sdr) }
      create_cadence

      post "/api/v1/cadences/#{data['id']}/preview", params: { lead_id: lead.id }, as: :json

      expect(response).to have_http_status(:ok)
      expect(data[0]).to include("day" => 1, "subject" => "Ideia para a Acme", "body" => "Oi Ana, tudo bem?\nSofia SDR")
      expect(data[1]).to include("day" => 3, "template_params" => [ "Ana", "Sofia SDR" ])
      expect(data[3]).to include("day" => 7, "subject" => "Re: Ideia para a Acme")
    end

    it "exclui" do
      create_cadence
      delete "/api/v1/cadences/#{data['id']}"
      expect(response).to have_http_status(:no_content)
    end

    it "não vê cadência de outra organização", openapi: false do
      foreign = within_tenant(create_organization) { Cadence.create!(name: "Outra") }
      get "/api/v1/cadences/#{foreign.id}"
      expect(response).to have_http_status(:not_found)
    end
  end

  context "como SDR (só campaigns.read)" do
    before { sign_in_to(org, sdr) }

    it "lista e vê" do
      within_tenant(org) { Cadence.create!(name: "Outbound") }
      get "/api/v1/cadences"
      expect(response).to have_http_status(:ok)
      expect(data.map { |c| c["name"] }).to eq([ "Outbound" ])
    end

    it "não cria", openapi: false do
      create_cadence
      expect(response).to have_http_status(:forbidden)
    end
  end
end
