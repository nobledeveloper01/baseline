require "rails_helper"

RSpec.describe "/api/v1/audit" do
  let(:tenant) { create(:tenant) }
  let(:other_tenant) { create(:tenant) }
  let!(:admin) { create(:user, :admin, tenant: tenant, name: "Ada") }
  let!(:auditor) { create(:user, :auditor, tenant: tenant, name: "Ira") }
  let!(:outsider) { create(:user, :admin, tenant: other_tenant, name: "Kes") }

  def record_events
    Current.user = admin
    risk = create(:risk)
    3.times { |i| AuditEvent.record!(action: "risk.updated", subject: risk, changeset: { n: i }) }
    AuditEvent.record!(action: "user.invited", subject: auditor, changeset: { email: auditor.email })
    Current.reset
    risk
  end

  before { Current.reset }

  describe "who may read it" do
    before { record_events }

    it "lets an admin read the log" do
      get "/api/v1/audit", headers: auth_headers(admin)
      expect(response).to have_http_status(:ok)
      expect(json["events"].size).to eq(4)
    end

    # The whole point of a tamper-evident log is that the audited party
    # cannot quietly edit it. An auditor who could not read it would be
    # missing the record they came for.
    it "lets an auditor read the log" do
      get "/api/v1/audit", headers: auth_headers(auditor)
      expect(response).to have_http_status(:ok)
    end

    it "refuses an unauthenticated caller" do
      get "/api/v1/audit"
      expect(response).to have_http_status(:unauthorized)
    end

    it "never shows another tenant's events" do
      Current.user = outsider
      AuditEvent.record!(action: "risk.created", subject: create(:risk), changeset: {})
      Current.reset

      get "/api/v1/audit", headers: auth_headers(admin)
      expect(json["events"].map { |e| e["actor"] }).not_to include("Kes")
      expect(json["total"]).to eq(4)
    end
  end

  describe "ordering and paging" do
    before { record_events }

    it "returns the newest event first" do
      get "/api/v1/audit", headers: auth_headers(admin)
      sequences = json["events"].map { |e| e["sequence"] }
      expect(sequences).to eq(sequences.sort.reverse)
    end

    it "pages with a cursor that cannot skip or repeat an event" do
      get "/api/v1/audit", params: { limit: 2 }, headers: auth_headers(admin)
      first_page = json["events"].map { |e| e["sequence"] }
      cursor = json["next_before"]
      expect(first_page.size).to eq(2)

      get "/api/v1/audit", params: { limit: 2, before: cursor },
          headers: auth_headers(admin)
      second_page = json["events"].map { |e| e["sequence"] }

      expect(first_page & second_page).to be_empty
      expect((first_page + second_page).sort).to eq((first_page + second_page).uniq.sort)
    end

    it "stops offering a cursor at the end" do
      get "/api/v1/audit", params: { limit: 100 }, headers: auth_headers(admin)
      expect(json["next_before"]).to be_nil
    end

    it "caps an absurd page size" do
      get "/api/v1/audit", params: { limit: 10_000 }, headers: auth_headers(admin)
      expect(response).to have_http_status(:ok)
    end
  end

  describe "filtering" do
    before { record_events }

    it "filters by action" do
      get "/api/v1/audit", params: { action_name: "user.invited" },
          headers: auth_headers(admin)
      expect(json["events"].map { |e| e["action"] }).to eq([ "user.invited" ])
    end

    it "filters by actor" do
      get "/api/v1/audit", params: { actor_id: admin.id }, headers: auth_headers(admin)
      expect(json["events"]).to all(include("actor" => "Ada"))
    end

    it "filters by subject type" do
      get "/api/v1/audit", params: { subject_type: "User" }, headers: auth_headers(admin)
      expect(json["events"].map { |e| e["subject_type"] }.uniq).to eq([ "User" ])
    end

    it "offers the actions and actors present, for building the filters" do
      get "/api/v1/audit", headers: auth_headers(admin)
      expect(json["actions"]).to include("risk.updated", "user.invited")
      expect(json["actors"].map { |a| a["name"] }).to include("Ada")
    end
  end

  describe "the chain" do
    it "reports the log as intact" do
      record_events
      get "/api/v1/audit/verify", headers: auth_headers(auditor)
      expect(json["intact"]).to be(true)
      expect(json["events_checked"]).to eq(4)
    end

    # Proving the screen would actually show a problem, rather than only
    # ever showing a reassuring green tick.
    it "reports where the chain breaks when a row is altered behind the model" do
      risk = record_events
      target = AuditEvent.unscoped_across_tenants do
        AuditEvent.where(subject_type: "Risk", subject_id: risk.id).order(:sequence).second
      end
      AuditEvent.connection.execute(
        "UPDATE audit_events SET changeset = '{\"n\": 99}' WHERE id = #{target.id}"
      )

      get "/api/v1/audit/verify", headers: auth_headers(auditor)
      expect(json["intact"]).to be(false)
      expect(json["broken_at_sequence"]).to eq(target.sequence)
      expect(json["reason"]).to eq("content_altered")
    end
  end
end
