require "rails_helper"

RSpec.describe "/api/v1/users" do
  let(:tenant) { create(:tenant) }
  let(:other_tenant) { create(:tenant) }

  let!(:admin) { create(:user, :admin, tenant: tenant, name: "Ada") }
  let!(:contributor) { create(:user, tenant: tenant, name: "Cy") }
  let!(:auditor) { create(:user, :auditor, tenant: tenant, name: "Ira") }
  let!(:outsider) { create(:user, :admin, tenant: other_tenant, name: "Kes") }

  before { Current.reset }

  describe "who may look" do
    it "lets an admin list the people in their tenant" do
      get "/api/v1/users", headers: auth_headers(admin)
      expect(response).to have_http_status(:ok)
      expect(json["users"].map { |u| u["name"] }).to match_array(%w[Ada Cy Ira])
    end

    # The leak that prompted this endpoint's review.
    it "never returns another tenant's people" do
      get "/api/v1/users", headers: auth_headers(admin)
      expect(json["users"].map { |u| u["name"] }).not_to include("Kes")
    end

    it "refuses a contributor" do
      get "/api/v1/users", headers: auth_headers(contributor)
      expect(response).to have_http_status(:forbidden)
    end

    it "refuses an auditor, who can read everything else" do
      get "/api/v1/users", headers: auth_headers(auditor)
      expect(response).to have_http_status(:forbidden)
    end

    it "refuses an unauthenticated caller" do
      get "/api/v1/users"
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "changing access" do
    it "promotes someone and records it" do
      expect {
        patch "/api/v1/users/#{contributor.id}",
              params: { user: { role: "admin" } }, headers: auth_headers(admin)
      }.to change { AuditEvent.unscoped_across_tenants { AuditEvent.count } }.by(1)

      expect(response).to have_http_status(:ok)
      expect(contributor.reload.role).to eq("admin")
    end

    it "revokes and restores access" do
      patch "/api/v1/users/#{contributor.id}",
            params: { user: { active: false } }, headers: auth_headers(admin)
      expect(json["user"]["active"]).to be(false)

      patch "/api/v1/users/#{contributor.id}",
            params: { user: { active: true } }, headers: auth_headers(admin)
      expect(json["user"]["active"]).to be(true)
    end

    it "refuses to deactivate yourself" do
      patch "/api/v1/users/#{admin.id}",
            params: { user: { active: false } }, headers: auth_headers(admin)
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to match(/your own account/)
    end

    # Withdrawing access has to end sessions already in flight. Before this
    # was enforced at the token, "Revoke" left the person reading the record
    # until their token happened to expire.
    it "stops a revoked user's existing session immediately" do
      headers = auth_headers(contributor)
      get "/api/v1/dashboard", headers: headers
      expect(response).to have_http_status(:ok)

      patch "/api/v1/users/#{contributor.id}",
            params: { user: { active: false } }, headers: auth_headers(admin)

      get "/api/v1/dashboard", headers: headers
      expect(response).to have_http_status(:unauthorized)
    end


    it "refuses sign-in for a revoked account, with no special message" do
      patch "/api/v1/users/#{contributor.id}",
            params: { user: { active: false } }, headers: auth_headers(admin)

      post "/api/v1/sessions", params: {
        tenant: tenant.slug, email: contributor.email, password: "demo-password"
      }
      expect(response).to have_http_status(:unauthorized)
      # The same wording as a wrong password: a different one would confirm
      # the address belongs to someone real.
      expect(json["error"]).not_to match(/deactivat|disabled|revoked/i)
    end

    it "lets a restored user back in" do
      headers = auth_headers(contributor)
      patch "/api/v1/users/#{contributor.id}",
            params: { user: { active: false } }, headers: auth_headers(admin)
      patch "/api/v1/users/#{contributor.id}",
            params: { user: { active: true } }, headers: auth_headers(admin)

      get "/api/v1/dashboard", headers: headers
      expect(response).to have_http_status(:ok)
    end

    # Reaching across tenants must 404 rather than 403: a different status
    # would confirm that the id exists somewhere.
    it "cannot touch a user in another tenant" do
      patch "/api/v1/users/#{outsider.id}",
            params: { user: { role: "auditor" } }, headers: auth_headers(admin)
      expect(response).to have_http_status(:not_found)
      expect(outsider.reload.role).to eq("admin")
    end

    it "refuses a contributor trying to promote themselves" do
      patch "/api/v1/users/#{contributor.id}",
            params: { user: { role: "admin" } }, headers: auth_headers(contributor)
      expect(response).to have_http_status(:forbidden)
      expect(contributor.reload.role).to eq("contributor")
    end
  end

  describe "adding someone" do
    it "creates a user in the caller's tenant" do
      post "/api/v1/users",
           params: { user: { name: "New", email: "new@acme.test",
                             role: "contributor", password: "demo-password-1234" } },
           headers: auth_headers(admin)

      expect(response).to have_http_status(:created)
      expect(User.unscoped_across_tenants { User.find(json["user"]["id"]).tenant_id })
        .to eq(tenant.id)
    end

    it "refuses a contributor" do
      post "/api/v1/users",
           params: { user: { name: "New", email: "new2@acme.test",
                             role: "admin", password: "demo-password-1234" } },
           headers: auth_headers(contributor)
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "last seen" do
    it "records when someone was last here" do
      expect(contributor.last_seen_at).to be_nil
      get "/api/v1/dashboard", headers: auth_headers(contributor)
      expect(contributor.reload.last_seen_at).to be_present
    end

    # A write on every request, to answer a question measured in days, would
    # be waste. The throttle is the point, so it is tested.
    it "does not write again within the resolution window" do
      get "/api/v1/dashboard", headers: auth_headers(contributor)
      first = contributor.reload.last_seen_at

      get "/api/v1/dashboard", headers: auth_headers(contributor)
      expect(contributor.reload.last_seen_at).to eq(first)
    end

    it "writes again once the window has passed" do
      get "/api/v1/dashboard", headers: auth_headers(contributor)
      first = contributor.reload.last_seen_at

      travel_to(20.minutes.from_now) do
        get "/api/v1/dashboard", headers: auth_headers(contributor)
      end
      expect(contributor.reload.last_seen_at).to be > first
    end
  end
end
