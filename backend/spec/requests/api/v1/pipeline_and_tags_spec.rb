require "rails_helper"

RSpec.describe "Pipeline e tags", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }

  def stages = within_tenant(org) { PipelineStage.ordered.to_a }

  context "como proprietário" do
    before { sign_in_to(org, owner) }

    it "organização nova nasce com o pipeline padrão" do
      get "/api/v1/pipeline_stages"
      expect(data.map { _1["name"] }).to eq(PipelineStage::DEFAULTS.map { _1[:name] })
      expect(data.map { _1["kind"] }.tally).to eq("open" => 5, "won" => 1, "lost" => 1)
    end

    it "cria, renomeia e reordena etapas" do
      post "/api/v1/pipeline_stages", params: { name: "Nutrição", color: "teal" }, as: :json
      expect(response).to have_http_status(:created)
      expect(data["position"]).to eq(7)

      patch "/api/v1/pipeline_stages/#{data['id']}", params: { name: "Nutrição de leads" }, as: :json
      expect(data["name"]).to eq("Nutrição de leads")

      ids = stages.map(&:id).reverse
      put "/api/v1/pipeline_stages/reorder", params: { ids: ids }, as: :json
      expect(data.map { _1["id"] }).to eq(ids)

      put "/api/v1/pipeline_stages/reorder", params: { ids: ids.first(2) }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "exclui etapa movendo os leads e mantém ao menos uma etapa em andamento" do
      novo, em_contato = stages.first(2)
      lead = within_tenant(org) { create(:lead, pipeline_stage: novo, owner: owner) }

      delete "/api/v1/pipeline_stages/#{novo.id}"
      expect(response).to have_http_status(:unprocessable_content)

      delete "/api/v1/pipeline_stages/#{novo.id}", params: { move_to_id: em_contato.id }, as: :json
      expect(response).to have_http_status(:no_content)
      expect(within_tenant(org) { lead.reload.pipeline_stage_id }).to eq(em_contato.id)

      open_stages = stages.select(&:open?)
      open_stages[0..-2].each { |stage| delete "/api/v1/pipeline_stages/#{stage.id}", params: { move_to_id: open_stages.last.id }, as: :json }
      delete "/api/v1/pipeline_stages/#{open_stages.last.id}", params: { move_to_id: stages.find(&:lost?).id }, as: :json
      expect(response).to have_http_status(:unprocessable_content)

      patch "/api/v1/pipeline_stages/#{open_stages.last.id}", params: { kind: "won" }, as: :json
      expect(json.dig("error", "message")).to match(/ao menos uma etapa em andamento/)
    end

    it "gerencia tags com contagem de uso" do
      within_tenant(org) { create(:company).replace_tags!([ "Quente" ]) }
      get "/api/v1/tags"
      expect(data).to contain_exactly(include("name" => "Quente", "usage_count" => 1))

      post "/api/v1/tags", params: { name: "quente" }, as: :json
      expect(response).to have_http_status(:unprocessable_content)

      tag_id = within_tenant(org) { Tag.find_by!(name: "Quente").id }
      patch "/api/v1/tags/#{tag_id}", params: { color: "rose" }, as: :json
      expect(data["color"]).to eq("rose")
      delete "/api/v1/tags/#{tag_id}"
      expect(response).to have_http_status(:no_content)
      expect(within_tenant(org) { Tagging.count }).to eq(0)
    end
  end

  it "SDR vê o pipeline e as tags, mas não configura" do
    sdr = create(:user)
    add_member(org, user: sdr, role: "sdr")
    sign_in_to(org, sdr)

    get "/api/v1/pipeline_stages"
    expect(response).to have_http_status(:ok)
    post "/api/v1/pipeline_stages", params: { name: "X" }, as: :json
    expect(response).to have_http_status(:forbidden)
    get "/api/v1/tags"
    expect(response).to have_http_status(:ok)
    post "/api/v1/tags", params: { name: "X" }, as: :json
    expect(response).to have_http_status(:forbidden)
  end
end
