require "rails_helper"

RSpec.describe "/api/v1/risks" do
  let(:tenant) { create(:tenant) }
  let(:other_tenant) { create(:tenant) }
  let(:contributor) { create(:user, tenant: tenant) }
  let(:auditor) { create(:user, :auditor, tenant: tenant) }

  let!(:own_risk) do
    Current.tenant = tenant
    create(:risk, title: "Ours", inherent_likelihood: 4, inherent_impact: 4)
  end
  let!(:foreign_risk) do
    Current.tenant = other_tenant
    create(:risk, title: "Theirs")
  end

  before { Current.reset }

  describe "authentication" do
    it "rejects a request with no token" do
      get "/api/v1/risks"

      expect(response).to have_http_status(:unauthorized)
    end

    it "rejects a malformed token" do
      get "/api/v1/risks", headers: { "Authorization" => "Bearer nonsense" }

      expect(response).to have_http_status(:unauthorized)
    end

    it "rejects an expired token" do
      token = travel_to(13.hours.ago) { AuthToken.issue(contributor) }
      get "/api/v1/risks", headers: { "Authorization" => "Bearer #{token}" }

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "GET index" do
    it "returns only the caller's tenant's risks" do
      get "/api/v1/risks", headers: auth_headers(contributor)

      expect(response).to have_http_status(:ok)
      expect(json["risks"].map { |r| r["title"] }).to eq([ "Ours" ])
    end

    it "orders by effective score, highest first" do
      Current.tenant = tenant
      create(:risk, title: "Low", inherent_likelihood: 1, inherent_impact: 1)
      Current.reset

      get "/api/v1/risks", headers: auth_headers(contributor)

      expect(json["risks"].map { |r| r["title"] }).to eq(%w[Ours Low])
    end
  end

  describe "GET show" do
    it "returns 404 for a risk belonging to another tenant" do
      get "/api/v1/risks/#{foreign_risk.id}", headers: auth_headers(contributor)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST create" do
    let(:payload) do
      { risk: { title: "New risk", inherent_likelihood: 3, inherent_impact: 3 } }
    end

    it "creates a risk for a contributor" do
      post "/api/v1/risks", params: payload, headers: auth_headers(contributor)

      expect(response).to have_http_status(:created)
      expect(json["risk"]["reference"]).to match(/\AR-\d{4}\z/)

      Current.tenant = tenant
      expect(Risk.pluck(:title)).to include("New risk")
    end

    it "files the new risk under the caller's tenant, not another" do
      post "/api/v1/risks", params: payload, headers: auth_headers(contributor)

      Current.tenant = other_tenant
      expect(Risk.pluck(:title)).not_to include("New risk")
    end

    it "returns the field errors for invalid input" do
      post "/api/v1/risks",
        params: { risk: { title: "", inherent_likelihood: 9, inherent_impact: 3 } },
        headers: auth_headers(contributor)

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["details"]).to include("title")
    end
  end

  # The auditor role exists so external assessors can read everything and
  # change nothing. If this spec ever goes green for a write, the role is
  # decorative.
  describe "the auditor role" do
    it "may read risks" do
      get "/api/v1/risks", headers: auth_headers(auditor)

      expect(response).to have_http_status(:ok)
    end

    it "may not create a risk" do
      post "/api/v1/risks",
        params: { risk: { title: "x", inherent_likelihood: 1, inherent_impact: 1 } },
        headers: auth_headers(auditor)

      expect(response).to have_http_status(:forbidden)
    end

    it "may not update a risk" do
      patch "/api/v1/risks/#{own_risk.id}",
        params: { risk: { status: "closed" } },
        headers: auth_headers(auditor)

      expect(response).to have_http_status(:forbidden)
    end
  end

  # Risks close, they do not disappear. A deleted risk is an unanswerable
  # question at audit time: nobody can show what was decided, or by whom.
  it "never exposes a delete route" do
    delete "/api/v1/risks/#{own_risk.id}", headers: auth_headers(contributor)

    expect(response).to have_http_status(:not_found)
    expect(Rails.application.routes.routes.map { |r| [ r.verb, r.path.spec.to_s ] })
      .not_to include([ "DELETE", "/api/v1/risks/:id(.:format)" ])
  end
end
