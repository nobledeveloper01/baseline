require "rails_helper"

RSpec.describe EvidenceExpirySweepJob do
  let(:northwind) { create(:tenant, name: "Northwind") }
  let(:kestrel) { create(:tenant, name: "Kestrel") }

  def evidence_for(tenant, expires_on:, code:)
    Current.tenant = tenant
    adoption = create(:control_adoption, control: create(:control, code: code))
    create(:evidence, control_adoption: adoption,
                      collected_on: 2.years.ago.to_date, expires_on: expires_on)
  ensure
    Current.reset
  end

  def events_for(tenant)
    Current.tenant = tenant
    AuditEvent.where(action: "evidence.expiry_sweep").to_a
  ensure
    Current.reset
  end

  it "files an audit event for a tenant with expired evidence" do
    evidence_for(northwind, expires_on: 10.days.ago.to_date, code: "A.1")

    described_class.new.perform

    events = events_for(northwind)
    expect(events.size).to eq(1)
    expect(events.first.changeset["expired"]).to be_present
  end

  it "flags evidence inside the 30-day warning window separately from expired" do
    evidence_for(northwind, expires_on: 10.days.from_now.to_date, code: "A.2")

    described_class.new.perform

    changeset = events_for(northwind).first.changeset
    expect(changeset["expiring_soon"]).to be_present
    expect(changeset["expired"]).to be_empty
  end

  it "ignores evidence that is comfortably in date" do
    evidence_for(northwind, expires_on: 200.days.from_now.to_date, code: "A.3")

    described_class.new.perform

    expect(events_for(northwind)).to be_empty
  end

  it "ignores evidence with no expiry at all" do
    evidence_for(northwind, expires_on: nil, code: "A.4")

    described_class.new.perform

    expect(events_for(northwind)).to be_empty
  end

  # The sweep reads across tenants by design. The risk is that it then writes
  # every finding against whichever tenant happened to be in scope last.
  it "files each tenant's findings against that tenant" do
    evidence_for(northwind, expires_on: 5.days.ago.to_date, code: "A.1")
    evidence_for(kestrel, expires_on: 5.days.ago.to_date, code: "B.1")

    described_class.new.perform

    expect(events_for(northwind).size).to eq(1)
    expect(events_for(kestrel).size).to eq(1)
    expect(events_for(northwind).first.changeset["expired"])
      .not_to eq(events_for(kestrel).first.changeset["expired"])
  end

  it "leaves no tenant in scope when it finishes" do
    evidence_for(northwind, expires_on: 5.days.ago.to_date, code: "A.1")

    described_class.new.perform

    expect(Current.tenant).to be_nil
  end

  it "accepts an as_of date so the sweep can be reasoned about historically" do
    evidence_for(northwind, expires_on: 100.days.from_now.to_date, code: "A.1")

    described_class.new.perform(as_of: 150.days.from_now.to_date)

    expect(events_for(northwind).size).to eq(1)
  end
end
