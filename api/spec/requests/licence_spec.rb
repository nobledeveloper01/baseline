require "rails_helper"

RSpec.describe "/api/v1/licence" do
  let(:pair) { Licensing::Key.generate_keypair }
  let(:tenant) { create(:tenant) }
  let!(:admin) { create(:user, :admin, tenant: tenant) }
  let!(:auditor) { create(:user, :auditor, tenant: tenant) }
  let(:installation) { Installation.current }

  before do
    Current.reset
    allow(Licensing::Key).to receive(:public_key)
      .and_return(OpenSSL::PKey.read(pair.public_to_pem))
  end

  def licence(**overrides)
    Licensing::Key.issue(
      private_key: pair, id: "lic_1", customer: "Acme Ltd", plan: "standard",
      seats: 50, issued_at: 1.day.ago.iso8601,
      expires_at: 1.year.from_now.iso8601, **overrides
    )
  end

  describe "reading the licence" do
    it "is readable by any role, because the restriction banner applies to all of them" do
      installation.update!(licence_key: licence)

      get "/api/v1/licence", headers: auth_headers(auditor)
      expect(response).to have_http_status(:ok)
      expect(json["customer"]).to eq("Acme Ltd")
      expect(json["state"]).to eq("ok")
    end

    it "reports seats in use" do
      installation.update!(licence_key: licence)
      get "/api/v1/licence", headers: auth_headers(admin)
      expect(json["seats_used"]).to eq(2)
      expect(json["seats"]).to eq(50)
    end
  end

  describe "entering a key" do
    it "accepts a genuine key from an administrator" do
      patch "/api/v1/licence", params: { licence: { key: licence } },
            headers: auth_headers(admin)

      expect(response).to have_http_status(:ok)
      expect(json["state"]).to eq("ok")
      expect(installation.reload.licence_key).to be_present
    end

    it "refuses a key that does not verify" do
      patch "/api/v1/licence", params: { licence: { key: "BLN1.nope.nope" } },
            headers: auth_headers(admin)

      expect(response).to have_http_status(:unprocessable_content)
      expect(installation.reload.licence_key).to be_nil
    end

    it "refuses anyone who is not an administrator" do
      patch "/api/v1/licence", params: { licence: { key: licence } },
            headers: auth_headers(auditor)
      expect(response).to have_http_status(:forbidden)
    end

    it "writes the licence to the audit log" do
      patch "/api/v1/licence", params: { licence: { key: licence } },
            headers: auth_headers(admin)

      event = AuditEvent.unscoped_across_tenants { AuditEvent.order(:id).last }
      expect(event.action).to eq("licence.entered")
      expect(event.changeset).to include("customer" => "Acme Ltd", "seats" => 50)
    end

    # A customer who has paid must be able to recover without us reaching
    # into their database.
    it "clears a revocation when a fresh genuine key is entered" do
      installation.update!(licence_key: licence, revoked_at: Time.current,
                           revocation_reason: "Unpaid.")

      patch "/api/v1/licence", params: { licence: { key: licence(id: "lic_2") } },
            headers: auth_headers(admin)

      expect(installation.reload).not_to be_revoked
      expect(json["state"]).to eq("ok")
    end
  end

  describe "what a restricted licence stops" do
    # Enforcement is off outside production so that local work does not need
    # a key; these examples are about the production behaviour, so they turn
    # it on explicitly.
    before do
      allow(Licensing).to receive(:enforced?).and_return(true)
      installation.update!(licence_key: licence(expires_at: 30.days.ago.iso8601))
    end

    it "still allows reading the compliance record" do
      get "/api/v1/dashboard", headers: auth_headers(admin)
      expect(response).to have_http_status(:ok)
    end

    it "still allows reading the audit log, so the record can be shown to an auditor" do
      get "/api/v1/audit", headers: auth_headers(auditor)
      expect(response).to have_http_status(:ok)
    end

    it "refuses a change, and says why rather than looking like a permission problem" do
      post "/api/v1/users",
           params: { user: { name: "New", email: "new@x.test", role: "contributor",
                             password: "a-long-enough-password" } },
           headers: auth_headers(admin)

      expect(response).to have_http_status(:payment_required)
      expect(json["error"]).to eq("licence_restricted")
      expect(json["message"]).to match(/readable and exportable/)
    end

    it "still allows signing in" do
      post "/api/v1/sessions",
           params: { email: admin.email, password: "demo-password", tenant: tenant.slug }
      expect(response).to have_http_status(:ok)
    end

    # Security hygiene should never be blocked by a billing state.
    it "still allows changing your own password" do
      patch "/api/v1/password",
            params: { password: { current: "demo-password",
                                  replacement: "a-much-longer-password" } },
            headers: auth_headers(admin)
      expect(response).to have_http_status(:ok)
    end

    # Without this the restriction could not be fixed from inside the
    # application it applies to.
    it "still allows entering a new licence key" do
      patch "/api/v1/licence", params: { licence: { key: licence } },
            headers: auth_headers(admin)

      expect(response).to have_http_status(:ok)
      expect(json["state"]).to eq("ok")
    end
  end

  describe "a licence in its grace period" do
    it "allows changes to continue while a renewal is arriving" do
      allow(Licensing).to receive(:enforced?).and_return(true)
      installation.update!(licence_key: licence(expires_at: 1.day.ago.iso8601))

      post "/api/v1/users",
           params: { user: { name: "New", email: "new@x.test", role: "contributor",
                             password: "a-long-enough-password" } },
           headers: auth_headers(admin)

      expect(response).to have_http_status(:created)
    end
  end
end
