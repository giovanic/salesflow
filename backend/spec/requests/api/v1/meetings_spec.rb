require "rails_helper"

RSpec.describe "Reuniões", type: :request do
  let(:owner) { create(:user) }
  let!(:org) { create_organization(owner: owner) }
  let(:sdr) { create(:user, name: "Sofia SDR") }
  let(:other_sdr) { create(:user, name: "Sérgio SDR") }
  let(:executive) { create(:user, name: "Eva Executiva") }
  let(:other_executive) { create(:user, name: "Elias Executivo") }
  let(:manager) { create(:user, name: "Gustavo Gestor") }
  let(:lead) { within_tenant(org) { create(:lead, owner: sdr) } }
  let(:tomorrow) { 1.day.from_now.change(hour: 14) }

  before do
    add_member(org, user: sdr, role: "sdr")
    add_member(org, user: other_sdr, role: "sdr")
    add_member(org, user: executive, role: "account_executive")
    add_member(org, user: other_executive, role: "account_executive")
    add_member(org, user: manager, role: "sales_manager")
  end

  def book(lead_id: lead.id, assigned_to_id: executive.id, scheduled_at: tomorrow, **extra)
    post "/api/v1/meetings", params: { lead_id: lead_id, assigned_to_id: assigned_to_id,
      scheduled_at: scheduled_at.iso8601, **extra }, as: :json
  end

  def meeting_for(lead, scheduled_at: tomorrow, booked_by: sdr, assigned_to: executive, status: "scheduled", **extra)
    within_tenant(org) do
      create(:meeting, lead: lead, scheduled_at: scheduled_at, booked_by: booked_by, assigned_to: assigned_to,
        status: status, **extra)
    end
  end

  context "como SDR dono do lead" do
    before { sign_in_to(org, sdr) }

    it "agenda para o executivo e registra no histórico do lead" do
      book(duration_minutes: 45, location: "https://meet.exemplo.com/abc", notes: "Levar proposta")

      expect(response).to have_http_status(:created)
      expect(data).to include("status" => "scheduled", "duration_minutes" => 45, "can_edit" => true)
      expect(data["booked_by"]).to include("id" => sdr.id)
      expect(data["assigned_to"]).to include("id" => executive.id)
      expect(data["lead"]).to include("id" => lead.id)
      event = within_tenant(org) { lead.history_events.find_by!(action: "meeting_scheduled") }
      expect(event.metadata).to include("meeting_id" => data["id"])
    end

    it "não agenda duas reuniões ao mesmo tempo no lead", openapi: false do
      book
      book(scheduled_at: tomorrow + 1.day)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "reagenda com registro no histórico" do
      meeting = meeting_for(lead)
      patch "/api/v1/meetings/#{meeting.id}", params: { scheduled_at: (tomorrow + 2.hours).iso8601 }, as: :json

      expect(response).to have_http_status(:ok)
      expect(within_tenant(org) { lead.history_events.where(action: "meeting_rescheduled").count }).to eq(1)
    end

    it "cancela com motivo" do
      meeting = meeting_for(lead)
      post "/api/v1/meetings/#{meeting.id}/status", params: { status: "canceled" }, as: :json
      expect(response).to have_http_status(:unprocessable_content)

      post "/api/v1/meetings/#{meeting.id}/status", params: { status: "canceled", canceled_reason: "Lead desistiu" },
        as: :json
      expect(response).to have_http_status(:ok)
      expect(data).to include("status" => "canceled", "canceled_reason" => "Lead desistiu")
      expect(within_tenant(org) { lead.history_events.where(action: "meeting_canceled").count }).to eq(1)
    end

    it "não agenda em lead que não vê", openapi: false do
      foreign = within_tenant(org) { create(:lead, owner: other_sdr) }
      book(lead_id: foreign.id)
      expect(response).to have_http_status(:not_found)
    end
  end

  context "como executivo" do
    let!(:meeting) { meeting_for(lead, scheduled_at: 2.hours.ago) }

    before { sign_in_to(org, executive) }

    it "vê o lead da reunião, mas não o edita" do
      get "/api/v1/leads/#{lead.id}"
      expect(response).to have_http_status(:ok)
      expect(data["can_edit"]).to be(false)

      patch "/api/v1/leads/#{lead.id}", params: { notes: "x" }, as: :json
      expect(response).to have_http_status(:forbidden)

      get "/api/v1/leads"
      expect(data.map { _1["id"] }).to eq([ lead.id ])
    end

    it "marca como realizada e atualiza a última atividade do lead" do
      post "/api/v1/meetings/#{meeting.id}/status", params: { status: "held", outcome: "Pediu proposta" }, as: :json

      expect(response).to have_http_status(:ok)
      expect(data).to include("status" => "held", "outcome" => "Pediu proposta")
      expect(within_tenant(org) { lead.reload.last_activity_at }).to be_within(1.second).of(meeting.scheduled_at)
      expect(within_tenant(org) { lead.history_events.where(action: "meeting_held").count }).to eq(1)
    end

    it "não marca realizada antes do horário", openapi: false do
      future = within_tenant(org) { create(:lead, owner: sdr) }
      upcoming = meeting_for(future)
      post "/api/v1/meetings/#{upcoming.id}/status", params: { status: "held" }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "perde o acesso ao lead quando a reunião é reatribuída", openapi: false do
      patch "/api/v1/meetings/#{meeting.id}", params: { assigned_to_id: other_executive.id }, as: :json
      expect(response).to have_http_status(:ok)
      expect(within_tenant(org) { lead.history_events.where(action: "meeting_reassigned").count }).to eq(1)

      get "/api/v1/leads/#{lead.id}"
      expect(response).to have_http_status(:not_found)

      sign_in_to(org, other_executive)
      get "/api/v1/leads/#{lead.id}"
      expect(response).to have_http_status(:ok)
    end

    it "mantém o acesso quando o lead troca de dono", openapi: false do
      within_tenant(org) { lead.update!(owner: other_sdr) }
      get "/api/v1/leads/#{lead.id}"
      expect(response).to have_http_status(:ok)
    end
  end

  context "como outro SDR" do
    let!(:meeting) { meeting_for(lead) }

    before { sign_in_to(org, other_sdr) }

    it "não vê nem altera a reunião", openapi: false do
      get "/api/v1/meetings"
      expect(data).to eq([])
      get "/api/v1/meetings/#{meeting.id}"
      expect(response).to have_http_status(:not_found)
      post "/api/v1/meetings/#{meeting.id}/status", params: { status: "canceled", canceled_reason: "x" }, as: :json
      expect(response).to have_http_status(:not_found)
    end
  end

  context "como gestor" do
    before { sign_in_to(org, manager) }

    it "filtra por período no fuso da organização, situação e pessoas" do
      travel_to Time.zone.parse("2026-12-10 12:00:00 -03:00") do
        dec_first = meeting_for(lead, scheduled_at: Time.zone.parse("2026-12-01 00:30:00 -03:00"), status: "held")
        nov_last = meeting_for(within_tenant(org) { create(:lead, owner: sdr) },
          scheduled_at: Time.zone.parse("2026-11-30 23:30:00 -03:00"), status: "held")
        other = meeting_for(within_tenant(org) { create(:lead, owner: other_sdr) },
          scheduled_at: Time.zone.parse("2026-12-05 10:00:00 -03:00"), booked_by: other_sdr, assigned_to: other_executive)

        get "/api/v1/meetings", params: { from: "2026-12-01", to: "2026-12-31" }
        expect(data.map { _1["id"] }).to contain_exactly(dec_first.id, other.id)

        get "/api/v1/meetings", params: { from: "2026-11-01", to: "2026-11-30", status: "held" }
        expect(data.map { _1["id"] }).to eq([ nov_last.id ])

        get "/api/v1/meetings", params: { booked_by_id: other_sdr.id }
        expect(data.map { _1["id"] }).to eq([ other.id ])

        get "/api/v1/meetings", params: { assigned_to_id: executive.id, lead_id: lead.id }
        expect(data.map { _1["id"] }).to eq([ dec_first.id ])
      end
    end

    it "lista as próximas em ordem crescente" do
      later = meeting_for(lead, scheduled_at: 3.days.from_now)
      sooner = meeting_for(within_tenant(org) { create(:lead) }, scheduled_at: 1.day.from_now)
      meeting_for(within_tenant(org) { create(:lead) }, scheduled_at: 1.day.ago, status: "held")

      get "/api/v1/meetings", params: { upcoming: 1 }
      expect(data.map { _1["id"] }).to eq([ sooner.id, later.id ])
    end

    it "mantém nas próximas a reunião de hoje que ainda espera resultado", openapi: false do
      zone = ActiveSupport::TimeZone["America/Sao_Paulo"]
      travel_to zone.local(2026, 12, 4, 15) do
        awaiting = meeting_for(lead, scheduled_at: zone.local(2026, 12, 4, 9))
        meeting_for(within_tenant(org) { create(:lead) }, scheduled_at: zone.local(2026, 12, 3, 16))
        later = meeting_for(within_tenant(org) { create(:lead) }, scheduled_at: zone.local(2026, 12, 4, 17))

        get "/api/v1/meetings", params: { upcoming: 1 }
        expect(data.map { _1["id"] }).to eq([ awaiting.id, later.id ])
      end
    end
  end

  it "quem agendou só é definido na criação e precisa ser membro ativo", openapi: false do
    sign_in_to(org, manager)
    outsider = create(:user)
    book(booked_by_id: outsider.id)
    expect(response).to have_http_status(:unprocessable_content)

    book(booked_by_id: sdr.id)
    expect(response).to have_http_status(:created)
    expect(data["booked_by"]["id"]).to eq(sdr.id)

    patch "/api/v1/meetings/#{data["id"]}", params: { booked_by_id: other_sdr.id }, as: :json
    expect(response).to have_http_status(:ok)
    expect(data["booked_by"]["id"]).to eq(sdr.id)
  end

  it "reunião de outra organização não existe", openapi: false do
    other_org = create_organization
    foreign = within_tenant(other_org) do
      other_user = create(:user)
      Membership.create!(user: other_user, role: Role.find_by!(key: "account_executive"))
      create(:meeting, lead: create(:lead), assigned_to: other_user)
    end
    sign_in_to(org, manager)

    get "/api/v1/meetings/#{foreign.id}"
    expect(response).to have_http_status(:not_found)
    patch "/api/v1/meetings/#{foreign.id}", params: { notes: "x" }, as: :json
    expect(response).to have_http_status(:not_found)
    book(lead_id: within_tenant(other_org) { Lead.first.id })
    expect(response).to have_http_status(:not_found)
  end
end
