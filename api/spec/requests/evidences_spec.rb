require "rails_helper"

RSpec.describe "/api/v1/evidences" do
  let(:tenant) { create(:tenant) }
  let!(:admin) { create(:user, :admin, tenant: tenant) }
  let(:framework) { create(:framework, code: "ISO27001") }

  before { Current.reset }

  # One control whose specification demands an approver, and one artefact per
  # call. An artefact naming its approver meets the specification; one that
  # does not is rejected. That is the whole of what these examples need.
  def artefact(approved:, collected_on: Date.current, expires_on: 1.year.from_now.to_date)
    control = create(:control, framework: framework)
    create(:evidence_requirement, control: control, artefact_type: "approved_policy",
                                  requires_approval: true)
    adoption = create(:control_adoption, tenant: tenant, control: control)
    create(:evidence, tenant: tenant, control_adoption: adoption,
                      kind: "approved_policy", collected_on: collected_on,
                      expires_on: expires_on,
                      approved_by: approved ? "A Director" : nil,
                      approved_on: approved ? collected_on : nil)
  end

  def build_library
    Current.user = admin
    # 30 that pass, 10 that do not: more than one page of 25.
    @passing = Array.new(30) { |i| artefact(approved: true, collected_on: i.days.ago.to_date) }
    @failing = Array.new(10) { |i| artefact(approved: false, collected_on: i.days.ago.to_date) }
    Current.reset
  end

  describe "paging" do
    before { build_library }

    it "returns a page rather than the whole library" do
      get "/api/v1/evidences", headers: auth_headers(admin)
      expect(json["evidences"].size).to eq(25)
      expect(json["total"]).to eq(40)
      expect(json["pages"]).to eq(2)
    end

    it "loses nothing and repeats nothing across the pages" do
      seen = []
      (1..2).each do |page|
        get "/api/v1/evidences", params: { page: page }, headers: auth_headers(admin)
        seen += json["evidences"].map { |e| e["id"] }
      end

      expect(seen.size).to eq(40)
      expect(seen.uniq.size).to eq(40)
    end

    it "clamps a page past the end" do
      get "/api/v1/evidences", params: { page: 99 }, headers: auth_headers(admin)
      expect(json["page"]).to eq(2)
      expect(json["evidences"]).not_to be_empty
    end

    # Newest first, because the question asked of this screen is usually
    # about what has just been collected or what is about to lapse.
    it "returns the newest artefacts first" do
      get "/api/v1/evidences", headers: auth_headers(admin)
      dates = json["evidences"].map { |e| e["collected_on"] }
      expect(dates).to eq(dates.sort.reverse)
    end
  end

  describe "the verdict filter" do
    before { build_library }

    # The verdict is computed per record rather than stored, so this filter
    # cannot be a WHERE clause. It still has to behave like one.
    it "returns only the artefacts that would not pass" do
      get "/api/v1/evidences", params: { verdict: "problems" },
          headers: auth_headers(admin)

      expect(json["total"]).to eq(10)
      verdicts = json["evidences"].map { |e| e["assessment"]["verdict"] }.uniq
      expect(verdicts).to all(be_in([ "would be rejected", "needs work" ]))
    end

    it "pages the filtered set, not the whole library" do
      get "/api/v1/evidences", params: { verdict: "problems" },
          headers: auth_headers(admin)
      expect(json["pages"]).to eq(1)
      expect(json["evidences"].size).to eq(10)
    end
  end

  describe "the verdict breakdown" do
    before { build_library }

    # It feeds a banner that says how many would be rejected while the reader
    # is looking at everything, so it is counted over the whole selection and
    # deliberately not narrowed by the verdict filter.
    it "counts the whole selection, not the page" do
      get "/api/v1/evidences", headers: auth_headers(admin)
      expect(json["summary"]).to include("total" => 40, "rejected" => 10, "meets" => 30)
    end

    it "is the same on every page" do
      get "/api/v1/evidences", params: { page: 1 }, headers: auth_headers(admin)
      first = json["summary"]
      get "/api/v1/evidences", params: { page: 2 }, headers: auth_headers(admin)
      expect(json["summary"]).to eq(first)
    end

    it "still reports the rejected count while the verdict filter is on" do
      get "/api/v1/evidences", params: { verdict: "problems" },
          headers: auth_headers(admin)
      expect(json["summary"]["rejected"]).to eq(10)
      expect(json["summary"]["total"]).to eq(40)
    end

    # The breakdown follows the live/expiring filters, because those change
    # which artefacts are under discussion.
    it "follows the unexpired filter" do
      Current.user = admin
      # Collected long enough ago that it can already have lapsed: the
      # model refuses evidence that expires before it was gathered.
      artefact(approved: false, collected_on: 2.years.ago.to_date,
               expires_on: 1.day.ago.to_date)
      Current.reset

      get "/api/v1/evidences", headers: auth_headers(admin)
      expect(json["summary"]["total"]).to eq(41)

      get "/api/v1/evidences", params: { live: "true" }, headers: auth_headers(admin)
      expect(json["summary"]["total"]).to eq(40)
    end
  end

  # Grading an artefact reaches for its control's evidence specification. If
  # that association is not preloaded, listing evidence costs a query per
  # artefact — which is what this endpoint did before it was paged, and is
  # invisible until somebody has a few thousand of them.
  describe "the cost of listing" do
    def queries_while
      count = 0
      subscription = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
        count += 1 unless payload[:name].to_s.match?(/SCHEMA|TRANSACTION/)
      end
      yield
      count
    ensure
      ActiveSupport::Notifications.unsubscribe(subscription)
    end

    it "costs the same whether the page holds five artefacts or twenty-five" do
      Current.user = admin
      5.times { artefact(approved: true) }
      Current.reset
      few = queries_while { get "/api/v1/evidences", headers: auth_headers(admin) }
      expect(json["evidences"].size).to eq(5)

      Current.user = admin
      20.times { artefact(approved: true) }
      Current.reset
      many = queries_while { get "/api/v1/evidences", headers: auth_headers(admin) }
      expect(json["evidences"].size).to eq(25)

      # Not equality: the exact count wobbles by one depending on whether a
      # preload finds anything to load, and pinning it would make this fail
      # for reasons nobody cares about. What matters is that it does not
      # grow with the number of rows, which is what an N+1 does.
      expect(many).to be <= few
    end
  end

  describe "tenant isolation" do
    it "never returns another tenant's evidence" do
      build_library
      outsider = create(:user, :admin, tenant: create(:tenant))

      get "/api/v1/evidences", headers: auth_headers(outsider)
      expect(json["total"]).to eq(0)
      expect(json["summary"]["total"]).to eq(0)
    end
  end
end
