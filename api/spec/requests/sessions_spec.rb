require "rails_helper"

RSpec.describe "POST /api/v1/sessions" do
  let!(:tenant) { create(:tenant, name: "Northwind Health") }
  let!(:user) do
    Current.tenant = tenant
    create(:user, tenant: tenant, email: "admin@northwind.test",
                  password: "demo-password")
  end

  before { Current.reset }

  def login(params) = post("/api/v1/sessions", params: params)

  it "returns a usable token for correct credentials" do
    login(tenant: tenant.slug, email: "admin@northwind.test",
          password: "demo-password")

    expect(response).to have_http_status(:ok)
    expect(AuthToken.user_from(json["token"])).to eq(user)
    expect(json["user"]).to include("role" => "contributor",
                                   "tenant" => tenant.slug)
  end

  it "accepts an email in any case" do
    login(tenant: tenant.slug, email: "ADMIN@Northwind.TEST",
          password: "demo-password")

    expect(response).to have_http_status(:ok)
  end

  # Distinguishing these would tell an attacker which organisations exist on
  # the platform and who works at them, which is a disclosure in itself.
  describe "failure responses are indistinguishable" do
    let(:expected) { { status: 401, body: { "error" => "invalid_credentials" } } }

    it "gives the same answer for a wrong password" do
      login(tenant: tenant.slug, email: user.email, password: "wrong")

      expect([ response.status, json ]).to eq([ expected[:status], expected[:body] ])
    end

    it "gives the same answer for an unknown user in a real tenant" do
      login(tenant: tenant.slug, email: "nobody@northwind.test",
            password: "demo-password")

      expect([ response.status, json ]).to eq([ expected[:status], expected[:body] ])
    end

    it "gives the same answer for an unknown tenant" do
      login(tenant: "does-not-exist", email: user.email,
            password: "demo-password")

      expect([ response.status, json ]).to eq([ expected[:status], expected[:body] ])
    end

    it "gives the same answer for a user who exists in a different tenant" do
      other = create(:tenant)
      Current.tenant = other
      create(:user, tenant: other, email: "elsewhere@other.test",
                    password: "demo-password")
      Current.reset

      login(tenant: tenant.slug, email: "elsewhere@other.test",
            password: "demo-password")

      expect([ response.status, json ]).to eq([ expected[:status], expected[:body] ])
    end
  end
end
