require "rails_helper"

RSpec.describe "/api/v1/password" do
  let(:tenant) { create(:tenant) }
  let!(:user) { create(:user, tenant: tenant, password: "original-password") }
  let!(:auditor) { create(:user, :auditor, tenant: tenant, password: "original-password") }

  before { Current.reset }

  def change_to(new, current: "original-password", as: user)
    patch "/api/v1/password",
          params: { password: { current: current, replacement: new } },
          headers: auth_headers(as)
  end

  it "changes the password and returns a working token" do
    change_to("a-much-longer-password")
    expect(response).to have_http_status(:ok)

    expect(user.reload.authenticate("a-much-longer-password")).to be_truthy
    get "/api/v1/dashboard", headers: { "Authorization" => "Bearer #{json['token']}" }
    expect(response).to have_http_status(:ok)
  end

  it "lets an auditor change their own password, though they may change nothing else" do
    change_to("a-much-longer-password", as: auditor)
    expect(response).to have_http_status(:ok)
  end

  describe "refusals" do
    it "requires the current password" do
      change_to("a-much-longer-password", current: "wrong-password")
      expect(response).to have_http_status(:unprocessable_content)
      expect(user.reload.authenticate("original-password")).to be_truthy
    end

    it "refuses a password shorter than the minimum" do
      change_to("short")
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to match(/too short/i)
    end

    it "refuses reusing the current password" do
      change_to("original-password")
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to match(/must be different/)
    end

    it "refuses an unauthenticated caller" do
      patch "/api/v1/password",
            params: { password: { current: "original-password", replacement: "a-much-longer-password" } }
      expect(response).to have_http_status(:unauthorized)
    end
  end

  # The property that makes a password change worth anything: it ends the
  # sessions that were opened with the old password.
  describe "other sessions" do
    it "signs out sessions opened before the change" do
      old_session = auth_headers(user)
      get "/api/v1/dashboard", headers: old_session
      expect(response).to have_http_status(:ok)

      travel_to(2.seconds.from_now) { change_to("a-much-longer-password") }

      get "/api/v1/dashboard", headers: old_session
      expect(response).to have_http_status(:unauthorized)
    end

    it "does not sign out the session that made the change" do
      travel_to(2.seconds.from_now) { change_to("a-much-longer-password") }
      fresh = { "Authorization" => "Bearer #{json['token']}" }

      get "/api/v1/dashboard", headers: fresh
      expect(response).to have_http_status(:ok)
    end
  end

  it "records the change in the audit log without storing the password" do
    expect {
      change_to("a-much-longer-password")
    }.to change { AuditEvent.unscoped_across_tenants { AuditEvent.count } }.by(1)

    event = AuditEvent.unscoped_across_tenants { AuditEvent.order(:id).last }
    expect(event.action).to eq("user.password_changed")
    expect(event.changeset.to_s).not_to include("a-much-longer-password")
  end
end
