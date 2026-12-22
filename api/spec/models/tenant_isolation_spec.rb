require "rails_helper"

# These are the specs that matter most. Everything else in this application is
# recoverable; one tenant reading another tenant's risk register is not.
RSpec.describe "Tenant isolation" do
  let(:northwind) { create(:tenant, name: "Northwind") }
  let(:kestrel)   { create(:tenant, name: "Kestrel") }
  let(:control)   { create(:control) }

  before do
    Current.tenant = northwind
    @northwind_risk = create(:risk, tenant: northwind, title: "Northwind risk")
    Current.tenant = kestrel
    @kestrel_risk = create(:risk, tenant: kestrel, title: "Kestrel risk")
    Current.reset
  end

  it "refuses to query a tenant-scoped model with no tenant set" do
    expect { Risk.count }.to raise_error(TenantScoped::MissingTenantError)
    expect { Evidence.first }.to raise_error(TenantScoped::MissingTenantError)
    expect { ControlAdoption.all.to_a }.to raise_error(TenantScoped::MissingTenantError)
  end

  it "returns only the current tenant's rows" do
    Current.tenant = northwind
    expect(Risk.pluck(:title)).to eq([ "Northwind risk" ])

    Current.tenant = kestrel
    expect(Risk.pluck(:title)).to eq([ "Kestrel risk" ])
  end

  it "cannot reach another tenant's record by id" do
    Current.tenant = northwind
    expect { Risk.find(@kestrel_risk.id) }
      .to raise_error(ActiveRecord::RecordNotFound)
  end

  it "refuses to save a record stamped with another tenant" do
    Current.tenant = northwind
    risk = Risk.new(tenant: kestrel, title: "Smuggled",
                    inherent_likelihood: 1, inherent_impact: 1)

    expect(risk).not_to be_valid
    expect(risk.errors[:tenant_id])
      .to include("does not belong to the current tenant")
  end

  it "stamps the current tenant automatically when none is given" do
    Current.tenant = northwind
    risk = Risk.create!(title: "Implicit", inherent_likelihood: 2,
                        inherent_impact: 2)

    expect(risk.tenant).to eq(northwind)
  end

  it "blocks cross-tenant links through the join table" do
    Current.tenant = kestrel
    foreign_adoption = create(:control_adoption, tenant: kestrel, control: control)

    Current.tenant = northwind
    link = RiskControl.new(risk: @northwind_risk,
                           control_adoption: foreign_adoption)

    expect(link).not_to be_valid
    expect(link.errors[:control_adoption])
      .to include("belongs to a different tenant")
  end

  describe "the deliberate escape hatch" do
    it "reads across tenants only inside unscoped_across_tenants" do
      titles = Risk.unscoped_across_tenants { Risk.pluck(:title) }

      expect(titles).to contain_exactly("Northwind risk", "Kestrel risk")
    end

    it "restores the fence afterwards" do
      Risk.unscoped_across_tenants { Risk.count }

      expect { Risk.count }.to raise_error(TenantScoped::MissingTenantError)
    end
  end

  # The leak this guards against was real: User was the one tenant-owned model
  # without the fence, so the first endpoint to list users returned every
  # organisation's people. It stayed invisible for as long as users were only
  # ever loaded one at a time during sign-in.
  describe "users" do
    let!(:northwind_user) { create(:user, tenant: northwind, name: "Theirs") }
    let!(:kestrel_user)   { create(:user, tenant: kestrel,   name: "Ours") }

    it "lists only the current tenant's people" do
      Current.tenant = northwind
      expect(User.pluck(:name)).to eq([ "Theirs" ])

      Current.tenant = kestrel
      expect(User.pluck(:name)).to eq([ "Ours" ])
    ensure
      Current.reset
    end

    it "cannot reach another tenant's user by id" do
      Current.tenant = northwind
      expect { User.find(kestrel_user.id) }
        .to raise_error(ActiveRecord::RecordNotFound)
    ensure
      Current.reset
    end

    it "refuses to query at all with no tenant set" do
      Current.reset
      expect { User.count }.to raise_error(TenantScoped::MissingTenantError)
    end
  end
end
