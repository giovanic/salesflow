require "rails_helper"

RSpec.describe Communications::ImapPollJob do
  let!(:org) { create_organization }
  let!(:account) { within_tenant(org) { create(:channel_account, :smtp_imap, imap_last_uid: 1) } }

  before { allow(Messaging::ImapFetch).to receive(:call) }

  it "lê a caixa uma vez por minuto, mesmo com jobs repetidos" do
    described_class.perform_now(org.id, account.id)
    described_class.perform_now(org.id, account.id)
    expect(Messaging::ImapFetch).to have_received(:call).once

    travel 61.seconds do
      described_class.perform_now(org.id, account.id)
    end
    expect(Messaging::ImapFetch).to have_received(:call).twice
  end

  it "ignora conta inativa ou que não é de IMAP" do
    account.update!(status: "error")
    described_class.perform_now(org.id, account.id)
    sandbox = within_tenant(org) { create(:channel_account) }
    described_class.perform_now(org.id, sandbox.id)
    expect(Messaging::ImapFetch).not_to have_received(:call)
  end

  it "a varredura enfileira a leitura de cada caixa IMAP ativa" do
    within_tenant(org) { create(:channel_account, :smtp_imap, status: "error", user: nil, name: "Outra") }
    clear_enqueued_jobs
    Communications::SweepJob.perform_now
    polls = enqueued_jobs.select { |job| job["job_class"] == described_class.name }
    expect(polls.map { |job| job["arguments"] }).to eq([ [ org.id, account.id ] ])
  end
end
