require "yaml"

# Catalogues load idempotently: seeds run on every deploy, and a framework
# gaining a control must not duplicate the 79 already there.
def load_framework(path)
  data = YAML.safe_load_file(path, permitted_classes: [])
  fw = Framework.find_or_initialize_by(code: data["code"], version: data["version"])
  fw.update!(name: data["name"], authority: data["authority"],
             description: data["description"])

  data["controls"].each do |c|
    control = fw.controls.find_or_initialize_by(code: c["code"])
    control.update!(title: c["title"], category: c["category"])
  end
  puts "  #{fw.code} #{fw.version}: #{fw.controls.count} controls"
  fw
end

def resolve(ref)
  code, control_code = ref.split(":", 2)
  Framework.find_by!(code: code).controls.find_by!(code: control_code)
end

puts "Frameworks"
%w[iso27001 soc2 nist_csf cis_v8].each do |f|
  load_framework(Rails.root.join("db/seed_data/#{f}.yml"))
end

puts "Crosswalk"
mappings = YAML.safe_load_file(Rails.root.join("db/seed_data/mappings.yml"),
                               permitted_classes: [])
mappings.each do |m|
  ControlMapping.find_or_create_by!(
    source_control: resolve(m["source"]), target_control: resolve(m["target"])
  ) { |cm| cm.relation = m["relation"] }
end
puts "  #{ControlMapping.count} mappings"

# ---------------------------------------------------------------------------
# Demo tenants. Two of them, because a single-tenant seed hides every
# cross-tenant bug: with one tenant in the database, a missing WHERE clause
# returns exactly the right answer.
# ---------------------------------------------------------------------------
puts "Tenants"
[
  { name: "Northwind Health", industry: "Healthcare", appetite: 9 },
  { name: "Kestrel Payments", industry: "Financial services", appetite: 6 }
].each_with_index do |spec, i|
  tenant = Tenant.find_or_create_by!(slug: spec[:name].parameterize) do |t|
    t.name = spec[:name]
    t.industry = spec[:industry]
  end

  Current.tenant = tenant
  admin = User.find_or_initialize_by(tenant: tenant, email: "admin@#{tenant.slug}.test")
  admin.assign_attributes(name: "#{spec[:name].split.first} Admin", role: "admin",
                          password: "demo-password")
  admin.save!
  auditor = User.find_or_initialize_by(tenant: tenant, email: "auditor@#{tenant.slug}.test")
  auditor.assign_attributes(name: "External Auditor", role: "auditor",
                            password: "demo-password")
  auditor.save!

  # Adopt the whole ISO catalogue, and vary the posture per tenant so the
  # coverage numbers differ and the dashboard is worth looking at.
  iso = Framework.find_by!(code: "ISO27001")
  iso.controls.each_with_index do |control, idx|
    adoption = ControlAdoption.find_or_initialize_by(tenant: tenant, control: control)
    status = case (idx + i) % 5
    when 0, 1 then "implemented"
    when 2 then "partial"
    when 3 then "not_implemented"
    else "not_applicable"
    end
    adoption.assign_attributes(status: status, owner: admin,
                               last_reviewed_on: Date.current - (idx * 11).days)
    adoption.save!

    # Evidence on most, but deliberately not all, implemented controls. The
    # gap is the point: it is what `evidenced_pct` exists to surface.
    next unless status == "implemented" && idx % 3 != 0

    Evidence.find_or_create_by!(tenant: tenant, control_adoption: adoption,
                                title: "#{control.code} evidence pack") do |e|
      e.kind = %w[document screenshot log_export attestation].sample
      collected = Date.current - (idx * 9).days
      e.collected_on = collected
      # Validity periods vary so the seeded set contains live evidence,
      # evidence expiring inside the 30-day warning window, and evidence that
      # has already lapsed. A seed where everything is current cannot
      # exercise the expiry sweep.
      e.expires_on = collected + (180 + (idx % 5) * 60).days
      e.collected_by = admin
    end
  end

  [
    [ "Unpatched third-party dependencies reach production", "Technology", 4, 4, 2, 3 ],
    [ "Offboarded staff retain SaaS access", "People", 3, 4, 2, 2 ],
    [ "Single region for primary datastore", "Availability", 2, 5, 2, 4 ],
    [ "Customer data exported to unmanaged spreadsheets", "Data", 4, 3, 3, 3 ],
    [ "No tested restore from backup in 12 months", "Availability", 3, 5, nil, nil ]
  ].each do |title, category, il, ii, rl, ri|
    next if Risk.exists?(tenant: tenant, title: title)

    Risks::Create.new(
      attributes: { title:, category:, inherent_likelihood: il,
                    inherent_impact: ii, residual_likelihood: rl,
                    residual_impact: ri, owner: admin },
      actor: admin
    ).call
  end

  coverage = Coverage.new(ControlAdoption.includes(:evidences, :control).to_a).as_json
  puts "  #{tenant.name}: #{coverage[:implemented_pct]}% implemented, " \
       "#{coverage[:evidenced_pct]}% evidenced, #{Risk.count} risks"
  Current.tenant = nil
end

# ---------------------------------------------------------------------------
# Connectors.
#
# Two per tenant, and one of them is deliberately stale. A demo in which
# everything is healthy cannot show the only thing this product does
# differently, so the seed ships a source that stopped reporting nine days ago
# and the evidence it left behind.
# ---------------------------------------------------------------------------
Tenant.unscoped.find_each do |tenant|
  Current.tenant = tenant

  healthy = Connector.find_or_create_by!(name: "GitHub branch protection") do |c|
    c.kind = "github_branch_protection"
    c.config = { "owner" => tenant.slug, "repo" => "platform",
                 "token_env" => "BASELINE_GITHUB_TOKEN" }
    c.expected_interval_hours = 24
    c.last_success_at = 2.hours.ago
  end

  stale = Connector.find_or_create_by!(name: "Cloud configuration snapshot") do |c|
    c.kind = "github_org_security"
    c.config = { "org" => tenant.slug, "token_env" => "BASELINE_GITHUB_TOKEN" }
    c.expected_interval_hours = 24
    c.last_success_at = 9.days.ago
    c.last_error = "Unconfigured: GitHub rejected the token (401)"
  end

  CollectionRun.find_or_create_by!(connector: healthy, started_at: 2.hours.ago) do |r|
    r.status = "succeeded"
    r.finished_at = 2.hours.ago + 1.4
    r.evidence_touched = 4
  end
  [ 9.days.ago, 8.days.ago, 1.day.ago ].each do |at|
    CollectionRun.find_or_create_by!(connector: stale, started_at: at) do |r|
      r.status = at == 9.days.ago ? "succeeded" : "unconfigured"
      r.finished_at = at + 0.8
      r.error_class = at == 9.days.ago ? nil : "Collectors::Base::Unconfigured"
      r.error_message = if at == 9.days.ago
                          nil
      else
                          "GitHub rejected the token (401)"
      end
    end
  end

  # Attach automated evidence to a handful of implemented controls, split
  # between the live source and the dead one.
  implemented = ControlAdoption.where(status: "implemented")
                               .includes(:control).to_a
  implemented.each_with_index do |adoption, idx|
    next unless (idx % 3).zero?

    connector = idx.even? ? healthy : stale
    Evidence.find_or_create_by!(control_adoption: adoption, connector: connector,
                                title: "Automated check: #{adoption.control.code}") do |e|
      e.tenant = tenant
      e.source = "automated"
      e.kind = "log_export"
      e.collected_on = connector.last_success_at.to_date
      # Note the expiry is comfortably in the future. These records are not
      # expired; they are unverifiable, which is a different thing and the
      # distinction the product is built on.
      e.expires_on = Date.current + 120
      e.last_verified_at = connector.last_success_at
      e.checksum = Digest::SHA256.hexdigest("#{tenant.slug}-#{adoption.control.code}").first(32)
    end
  end
end
Current.tenant = nil

puts "Connectors: #{Connector.unscoped.count} (#{Connector.unscoped.count { |c| !c.healthy? }} stale)"
puts "Automated evidence: #{Evidence.unscoped.where(source: 'automated').count}"

# The rest of the catalogue. Split across files for readability, but they are
# one seed: running db/seeds.rb alone leaves the app without the ISO
# catalogue, the crosswalk or any evidence specification, which is not a state
# worth being able to reach by accident.
#
# Order matters. ISO controls must exist before the crosswalk can map them or
# a specification can attach to them, and evidence attributes are assessed
# against specifications, so they come last.
%w[
  seeds_iso
  seeds_crosswalk
  seeds_multi_framework
  seeds_evidence_specs
  seeds_evidence_attributes
].each { |f| load Rails.root.join("db/#{f}.rb") }
