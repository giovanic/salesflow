require "rails_helper"

RSpec.describe Logging::ErrorSubscriber do
  def logged(error)
    lines = []
    allow(Rails.logger).to receive(:error) { |line| lines << line }
    described_class.new.report(error, handled: false, severity: :error, context: {}, source: "application")
    JSON.parse(lines.sole)
  end

  it "registra a classe, a mensagem e a organização" do
    organization = create_organization
    entry = within_tenant(organization) { logged(ArgumentError.new("falhou aqui\nsegunda linha")) }
    expect(entry).to include("event" => "error", "error" => "ArgumentError", "message" => "falhou aqui", "organization_id" => organization.id)
  end

  it "não leva a mensagem do banco, que traz valores da linha" do
    entry = logged(ActiveRecord::RecordNotUnique.new('Key (email)=(ana@x.com) already exists'))
    expect(entry).to include("error" => "ActiveRecord::RecordNotUnique")
    expect(entry.to_s).not_to include("ana@x.com")
  end
end
