require "rails_helper"

RSpec.describe ControlAdoption do
  let(:tenant) { create(:tenant) }
  let(:control) { create(:control) }

  before { Current.tenant = tenant }

  describe "#evidenced?" do
    subject(:adoption) { create(:control_adoption, control: control, status: "implemented") }

    it "is false with no evidence at all" do
      expect(adoption).not_to be_evidenced
    end

    it "is true with evidence that has no expiry" do
      create(:evidence, control_adoption: adoption, expires_on: nil)

      expect(adoption.reload).to be_evidenced
    end

    # The case that matters: a control marked implemented, with evidence
    # attached, that lapsed two months ago. Nothing in the product changed;
    # the date simply passed.
    it "is false when the only evidence has expired" do
      create(:evidence, control_adoption: adoption,
                        collected_on: 1.year.ago.to_date,
                        expires_on: 2.months.ago.to_date)

      expect(adoption.reload).not_to be_evidenced
    end

    it "is true when at least one piece of evidence is still live" do
      create(:evidence, control_adoption: adoption,
                        collected_on: 1.year.ago.to_date,
                        expires_on: 2.months.ago.to_date)
      create(:evidence, control_adoption: adoption,
                        expires_on: 6.months.from_now.to_date)

      expect(adoption.reload).to be_evidenced
    end

    it "counts evidence expiring today as still live" do
      create(:evidence, control_adoption: adoption, expires_on: Date.current)

      expect(adoption.reload).to be_evidenced
    end
  end

  describe "review scheduling" do
    it "has no due date until it has been reviewed once" do
      adoption = create(:control_adoption, control: control, last_reviewed_on: nil)

      expect(adoption.review_due_on).to be_nil
      expect(adoption).not_to be_review_overdue
    end

    it "falls due one interval after the last review" do
      adoption = create(:control_adoption, control: control,
                        last_reviewed_on: Date.current - 100,
                        review_interval_days: 365)

      expect(adoption.review_due_on).to eq(Date.current + 265)
      expect(adoption).not_to be_review_overdue
    end

    it "is overdue once the interval has passed" do
      adoption = create(:control_adoption, control: control,
                        last_reviewed_on: Date.current - 400,
                        review_interval_days: 365)

      expect(adoption).to be_review_overdue
    end

    it "is not overdue on the day it falls due" do
      adoption = create(:control_adoption, control: control,
                        last_reviewed_on: Date.current - 365,
                        review_interval_days: 365)

      expect(adoption).not_to be_review_overdue
    end
  end

  it "allows a tenant only one position per control" do
    create(:control_adoption, control: control)
    duplicate = build(:control_adoption, control: control)

    expect(duplicate).not_to be_valid
  end

  it "allows two tenants to hold positions on the same control" do
    create(:control_adoption, control: control)
    Current.tenant = create(:tenant)

    expect(build(:control_adoption, control: control)).to be_valid
  end
end
