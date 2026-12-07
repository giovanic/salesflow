require "rails_helper"
require Rails.root.join("db/migrate/20261205090100_backfill_lead_history_metadata")

RSpec.describe BackfillLeadHistoryMetadata do
  let!(:org) { create_organization }

  def old_event(lead, stages)
    within_tenant(org) do
      lead.history_events.create!(action: "stage_changed", changeset: { "stage" => stages }, metadata: {})
    end
  end

  it "preenche to_kind pelo nome da etapa de destino e deixa intactos os que não casam" do
    lead = within_tenant(org) { create(:lead) }
    won = old_event(lead, %w[Novo Oportunidade])
    lost = old_event(lead, %w[Novo Desqualificado])
    unknown = old_event(lead, [ "Novo", "Etapa apagada" ])
    imported = within_tenant(org) do
      lead.history_events.create!(action: "stage_changed", changeset: { "stage" => %w[Novo Oportunidade] },
        metadata: { "import_id" => "abc" })
    end

    ActiveRecord::Migration.suppress_messages { described_class.new.up }

    expect(won.reload.metadata).to eq("to_kind" => "won")
    expect(lost.reload.metadata).to eq("to_kind" => "lost")
    expect(unknown.reload.metadata).to eq({})
    expect(imported.reload.metadata).to eq("import_id" => "abc", "to_kind" => "won")
  end

  it "não muda eventos que já têm to_kind" do
    lead = within_tenant(org) { create(:lead) }
    event = within_tenant(org) do
      lead.history_events.create!(action: "stage_changed", changeset: { "stage" => %w[Novo Oportunidade] },
        metadata: { "to_kind" => "open" })
    end

    ActiveRecord::Migration.suppress_messages { described_class.new.up }
    expect(event.reload.metadata).to eq("to_kind" => "open")
  end
end
