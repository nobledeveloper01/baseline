require "rails_helper"

RSpec.describe "/api/v1/control_adoptions" do
  let(:tenant) { create(:tenant) }
  let!(:admin) { create(:user, :admin, tenant: tenant) }
  let(:iso) { create(:framework, code: "ISO27001", name: "ISO/IEC 27001") }
  let(:cis) { create(:framework, code: "CISV8", name: "CIS Controls") }

  before { Current.reset }

  # 60 ISO controls over two categories, and 10 CIS controls. One page is 50,
  # so this is deliberately more than fits.
  def build_catalogue
    Current.user = admin
    @organizational = Array.new(35) do |i|
      create(:control_adoption, tenant: tenant,
             control: create(:control, framework: iso, code: "A.5.#{i + 1}",
                             category: "A.5 Organizational controls"))
    end
    @technological = Array.new(25) do |i|
      create(:control_adoption, tenant: tenant,
             control: create(:control, framework: iso, code: "A.8.#{i + 1}",
                             category: "A.8 Technological controls"))
    end
    @cis = Array.new(10) do |i|
      create(:control_adoption, tenant: tenant,
             control: create(:control, framework: cis, code: "#{i + 1}.1",
                             category: "Inventory"))
    end
    Current.reset
  end

  before { build_catalogue }

  describe "paging" do
    it "returns a page rather than the whole catalogue" do
      get "/api/v1/control_adoptions", headers: auth_headers(admin)
      expect(json["adoptions"].size).to eq(50)
      expect(json["total"]).to eq(70)
      expect(json["pages"]).to eq(2)
    end

    it "loses nothing and repeats nothing across the pages" do
      seen = []
      (1..2).each do |page|
        get "/api/v1/control_adoptions", params: { page: page },
            headers: auth_headers(admin)
        seen += json["adoptions"].map { |a| a["id"] }
      end

      expect(seen.size).to eq(70)
      expect(seen.uniq.size).to eq(70)
    end

    # Honest note on what this can and cannot show.
    #
    # Removing the ORDER BY from the controller does not make these examples
    # fail: Postgres happens to hand this query back in insertion order, and
    # editing rows first does not change that either — the planner is
    # deterministic for this shape. So no example here can demonstrate the
    # database misbehaving without one.
    #
    # The guarantee is still required. Offset paging without an ORDER BY is
    # undefined, and the planner is free to change its mind when the table
    # grows, when an index appears, or when a parallel scan kicks in — at
    # which point a control silently vanishes between two pages and nobody
    # finds out until an audit. What this example pins is the contract: the
    # order is the catalogue's, so a change to it has to be deliberate.
    it "returns the catalogue in its own order, frameworks kept together" do
      get "/api/v1/control_adoptions", headers: auth_headers(admin)
      refs = json["adoptions"].map { |a| a["control"]["reference"] }

      # CISV8 sorts before ISO27001, and inside a framework the catalogue's
      # own order holds: A.5 before A.8, and 1.1 before 10.1 — which sorting
      # the reference as text would get wrong.
      expect(refs.first(10)).to eq((1..10).map { |i| "CISV8 #{i}.1" })
      expect(refs[10]).to eq("ISO27001 A.5.1")
      expect(refs[44]).to eq("ISO27001 A.5.35")
      expect(refs[45]).to eq("ISO27001 A.8.1")
      expect(refs.last).to eq("ISO27001 A.8.5")

      get "/api/v1/control_adoptions", params: { page: 2 }, headers: auth_headers(admin)
      expect(json["adoptions"].first["control"]["reference"]).to eq("ISO27001 A.8.6")
    end

    it "clamps a page number past the end instead of returning nothing" do
      get "/api/v1/control_adoptions", params: { page: 99 },
          headers: auth_headers(admin)
      expect(json["page"]).to eq(2)
      expect(json["adoptions"]).not_to be_empty
    end

    it "clamps a page number below the first" do
      get "/api/v1/control_adoptions", params: { page: 0 },
          headers: auth_headers(admin)
      expect(json["page"]).to eq(1)
    end

    it "keeps frameworks together rather than interleaving them" do
      get "/api/v1/control_adoptions", headers: auth_headers(admin)
      codes = json["adoptions"].map { |a| a["control"]["reference"].split(" ").first }
      expect(codes).to eq(codes.sort) # CISV8 before ISO27001, and grouped
    end
  end

  describe "the coverage summary" do
    # The tiles describe the list, not the page. If they were computed from
    # the page they would change as somebody turned pages, which reads as the
    # numbers being wrong rather than as the numbers meaning something else.
    it "is the same on every page" do
      get "/api/v1/control_adoptions", params: { page: 1 }, headers: auth_headers(admin)
      first = json["summary"]
      get "/api/v1/control_adoptions", params: { page: 2 }, headers: auth_headers(admin)

      expect(json["summary"]).to eq(first)
    end

    it "follows the filters, so it describes what is being looked at" do
      Current.user = admin
      @technological.first(5).each { |a| a.update!(status: "implemented") }
      Current.reset

      get "/api/v1/control_adoptions",
          params: { framework: "ISO27001", category: "A.8 Technological controls" },
          headers: auth_headers(admin)

      expect(json["total"]).to eq(25)
      expect(json["summary"]["implemented"]).to eq(5)
    end
  end

  describe "the category counts" do
    it "counts the whole framework, not the page" do
      get "/api/v1/control_adoptions", params: { framework: "ISO27001" },
          headers: auth_headers(admin)

      counts = json["categories"].to_h { |c| [ c["name"], c["count"] ] }
      expect(counts).to eq("A.5 Organizational controls" => 35,
                           "A.8 Technological controls" => 25)
    end

    # The counts exist so a reader can see the shape of the work before
    # choosing a slice, which needs the slices they did not choose to still
    # be there beside the one they did.
    it "still shows the other categories once one is chosen" do
      get "/api/v1/control_adoptions",
          params: { framework: "ISO27001", category: "A.8 Technological controls" },
          headers: auth_headers(admin)

      expect(json["categories"].map { |c| c["name"] })
        .to contain_exactly("A.5 Organizational controls", "A.8 Technological controls")
      expect(json["adoptions"].size).to eq(25)
    end

    it "narrows to the chosen framework's own categories" do
      get "/api/v1/control_adoptions", params: { framework: "CISV8" },
          headers: auth_headers(admin)
      expect(json["categories"].map { |c| c["name"] }).to eq([ "Inventory" ])
    end
  end

  describe "filtering" do
    it "filters by category" do
      get "/api/v1/control_adoptions",
          params: { category: "A.5 Organizational controls" },
          headers: auth_headers(admin)
      expect(json["total"]).to eq(35)
    end

    it "filters by status" do
      Current.user = admin
      @cis.first(3).each { |a| a.update!(status: "implemented") }
      Current.reset

      get "/api/v1/control_adoptions", params: { status: "implemented" },
          headers: auth_headers(admin)
      expect(json["total"]).to eq(3)
    end

    it "combines framework, category and status" do
      Current.user = admin
      @organizational.first(4).each { |a| a.update!(status: "implemented") }
      Current.reset

      get "/api/v1/control_adoptions",
          params: { framework: "ISO27001", category: "A.5 Organizational controls",
                    status: "implemented" },
          headers: auth_headers(admin)
      expect(json["total"]).to eq(4)
    end

    it "never reaches another tenant's adoptions" do
      other = create(:tenant)
      outsider = create(:user, :admin, tenant: other)

      get "/api/v1/control_adoptions", headers: auth_headers(outsider)
      expect(json["total"]).to eq(0)
    end
  end
end
