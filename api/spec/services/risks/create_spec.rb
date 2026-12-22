require "rails_helper"

RSpec.describe Risks::Create do
  let(:tenant) { create(:tenant) }
  let(:actor) { create(:user, tenant: tenant) }
  let(:valid) do
    { title: "Unpatched dependencies", inherent_likelihood: 4, inherent_impact: 4 }
  end

  before do
    Current.user = actor
  end

  it "creates the risk and its audit event together" do
    expect { described_class.new(attributes: valid).call }
      .to change(Risk, :count).by(1)
      .and change { AuditEvent.where(action: "risk.created").count }.by(1)
  end

  it "assigns the acting user as owner when none is given" do
    result = described_class.new(attributes: valid).call

    expect(result.risk.owner).to eq(actor)
  end

  it "returns the validation errors instead of raising on bad input" do
    result = described_class.new(attributes: valid.merge(title: "")).call

    expect(result).not_to be_success
    expect(result.errors[:title]).to be_present
  end

  it "writes no audit event when the risk is invalid" do
    expect { described_class.new(attributes: valid.merge(title: "")).call }
      .not_to change(AuditEvent, :count)
  end

  describe "linking controls" do
    let(:adoption) { create(:control_adoption) }

    it "links the supplied adoptions" do
      result = described_class.new(attributes: valid,
                                   control_adoption_ids: [ adoption.id ]).call

      expect(result.risk.control_adoptions).to eq([ adoption ])
    end

    # Rolls back the whole thing: a risk that silently lost its control links
    # is worse than a failed request, because nobody goes back to check.
    it "rolls the risk back when a control id does not resolve" do
      expect {
        described_class.new(attributes: valid,
                            control_adoption_ids: [ adoption.id, 999_999 ]).call
      }.not_to change(Risk, :count)
    end

    it "reports which ids were not found" do
      result = described_class.new(attributes: valid,
                                   control_adoption_ids: [ 999_999 ]).call

      expect(result.errors[:control_adoption_ids].join).to include("999999")
    end

    it "cannot link an adoption belonging to another tenant" do
      other_tenant = create(:tenant)
      Current.tenant = other_tenant
      foreign = create(:control_adoption)
      Current.user = actor

      result = described_class.new(attributes: valid,
                                   control_adoption_ids: [ foreign.id ]).call

      expect(result).not_to be_success
      expect(Risk.count).to eq(0)
    end
  end
end
