# Loads the full ISO/IEC 27001:2022 structure: all 93 Annex A controls with
# implementation guidance, and clauses 4 to 10 of the management system.
#
# No text from the published standard is reproduced. Control and clause
# titles and numbering are factual; every word of purpose, steps, evidence
# examples and pitfalls is original. See README for why that matters.
require "json"

def load_json(name)
  JSON.parse(Rails.root.join("db/seed_data/#{name}.json").read)
end

iso = Framework.find_or_create_by!(code: "ISO27001") do |f|
  f.name = "ISO/IEC 27001:2022"
  f.version = "2022"
end

annex = load_json("iso27001_annex_a")
THEME_GROUPS = {
  "organizational" => "A.5 Organizational controls",
  "people" => "A.6 People controls",
  "physical" => "A.7 Physical controls",
  "technological" => "A.8 Technological controls"
}.freeze

annex["controls"].each do |row|
  control = Control.find_or_initialize_by(framework: iso, code: row["code"])
  control.assign_attributes(
    title: row["title"], theme: row["theme"], purpose: row["purpose"],
    guidance: row["guidance"], category: THEME_GROUPS.fetch(row["theme"])
  )
  control.save!
end
puts "Annex A: #{Control.where(framework: iso).count} controls " \
     "(#{Control.where(framework: iso).where.not(theme: nil).group(:theme).count.sort.map { |t, n| "#{t} #{n}" }.join(', ')})"

clauses = load_json("iso27001_clauses")
clauses["clauses"].each do |row|
  clause = Clause.find_or_initialize_by(code: row["code"])
  clause.assign_attributes(
    parent_code: row["parent_code"], title: row["title"],
    depth: row["depth"], position: row["position"],
    certifiable: row["certifiable"], guidance: row["guidance"]
  )
  clause.save!
end
puts "Clauses: #{Clause.count} (#{Clause.top_level.count} top level, " \
     "#{Clause.requirements.count} requirements)"

# Give every tenant an adoption row for each Annex A control and each clause
# requirement, so the Statement of Applicability is complete by construction.
# A SoA missing rows is the most common first-certification finding, and the
# schema should make that state unreachable rather than merely discouraged.
Tenant.unscoped.find_each do |tenant|
  Current.tenant = tenant

  Control.where(framework: iso).find_each do |control|
    ControlAdoption.find_or_create_by!(control: control) do |a|
      a.tenant = tenant
      a.status = "not_implemented"
      a.applicable = true
    end
  end

  Clause.requirements.ordered.each do |clause|
    ClauseAdoption.find_or_create_by!(clause: clause) do |a|
      a.tenant = tenant
      a.status = "not_started"
    end
  end

  # A plausible starting position so the demo shows a programme in progress
  # rather than an empty one: leadership and policy established early,
  # internal audit and management review not yet done. That ordering is what
  # actually happens, and it is what makes clauses 9.2 and 9.3 the usual
  # blockers at first certification.
  established = %w[4.1 4.2 4.3 4.4 5.1 5.2 5.3 6.1.1 6.1.2 6.1.3 6.2 7.1 7.2 7.5.1 7.5.2]
  in_progress = %w[6.3 7.3 7.4 7.5.3 8.1 8.2 8.3 9.1 10.1]
  ClauseAdoption.includes(:clause).find_each do |adoption|
    code = adoption.clause.code
    adoption.update!(status: "established", last_reviewed_on: 40.days.ago.to_date) if established.include?(code)
    adoption.update!(status: "in_progress") if in_progress.include?(code)
  end

  # One deliberate contradiction, for the same reason the seed ships a dead
  # connector: a demo where everything agrees cannot show the check working.
  #
  # Clause 7.5.3 is recorded as established — the organisation believes it
  # controls its documented information — while A.5.33, protection of
  # records, is only partial. That combination is common and is exactly what
  # an auditor finds by reading the two together, which is the work this
  # check is doing.
  ClauseAdoption.joins(:clause).find_by(clauses: { code: "7.5.3" })
                &.update!(status: "established",
                          last_reviewed_on: 50.days.ago.to_date)

  # A realistic implementation spread across the full 93.
  #
  # Without this the demo reads as an organisation that has done almost
  # nothing, because the original seed only touched a 32-control subset and
  # the remaining 61 default to not_implemented. The pattern below is the one
  # that actually shows up in practice: policy and access control well
  # advanced, supplier and physical controls lagging, and the technological
  # controls mixed. The point is that the SoA looks like a real programme in
  # progress rather than a blank or a full house.
  advanced = %w[
    A.5.1 A.5.2 A.5.3 A.5.4 A.5.9 A.5.10 A.5.12 A.5.15 A.5.16 A.5.17 A.5.18
    A.5.24 A.5.26 A.5.31 A.5.34 A.5.37
    A.6.1 A.6.2 A.6.3 A.6.6 A.6.7 A.6.8
    A.7.7 A.7.9 A.7.10 A.7.14
    A.8.1 A.8.2 A.8.3 A.8.4 A.8.5 A.8.7 A.8.8 A.8.9 A.8.13 A.8.15 A.8.16
    A.8.17 A.8.20 A.8.22 A.8.24 A.8.25 A.8.28 A.8.31 A.8.32
  ]
  partial = %w[
    A.5.7 A.5.8 A.5.19 A.5.20 A.5.22 A.5.23 A.5.27 A.5.30 A.5.33 A.5.35
    A.6.5 A.7.2 A.7.11 A.8.6 A.8.10 A.8.12 A.8.19 A.8.26 A.8.27 A.8.29 A.8.33
  ]

  ControlAdoption.joins(:control)
                 .where(controls: { code: advanced })
                 .where(applicable: true)
                 .find_each { |a| a.update!(status: "implemented") }
  ControlAdoption.joins(:control)
                 .where(controls: { code: partial })
                 .where(applicable: true)
                 .find_each { |a| a.update!(status: "partial") }

  # Evidence for most, but deliberately not all, of the implemented controls.
  # The ones left bare are what the readiness check should surface.
  implemented_iso = ControlAdoption.joins(control: :framework)
                                   .where(frameworks: { code: "ISO27001" })
                                   .where(status: "implemented")
                                   .includes(:control).to_a
  implemented_iso.each_with_index do |adoption, idx|
    next if (idx % 5) == 3 # leave roughly a fifth unevidenced, on purpose
    next if adoption.evidences.any?

    Evidence.create!(
      tenant: tenant, control_adoption: adoption, source: "manual",
      title: "Policy and procedure pack: #{adoption.control.code}",
      kind: "document",
      collected_on: Date.current - (30 + (idx % 90)),
      expires_on: Date.current + (60 + (idx % 200)),
      checksum: Digest::SHA256.hexdigest("#{tenant.slug}-manual-#{adoption.control.code}").first(32)
    )
  end

  # One control excluded with a justification, because an SoA with nothing
  # excluded usually means nobody read it.
  excluded = ControlAdoption.joins(:control).find_by(controls: { code: "A.7.4" })
  excluded&.update!(
    applicable: false, status: "not_applicable",
    justification: "All information processing is hosted with cloud providers; " \
                   "the organisation operates no premises containing systems in " \
                   "scope. Physical monitoring is inherited from the provider and " \
                   "covered by A.5.23 and supplier assurance under A.5.22."
  )
end
Current.tenant = nil

Tenant.unscoped.find_each do |t|
  Current.tenant = t
  verified = ClauseAdoption.where(status: "verified").count
  est = ClauseAdoption.where(status: "established").count
  puts "  #{t.slug}: #{ControlAdoption.count} SoA rows, " \
       "#{ClauseAdoption.count} clause rows (#{est} established, #{verified} verified)"
end
Current.tenant = nil

# ---------------------------------------------------------------------------
# Clause to control links.
#
# Which Annex A controls actually deliver a given management system clause.
# `satisfies` is used sparingly and only where implementing the control is
# substantially how the clause is met in practice, because that relation is
# the one the contradiction check acts on.
# ---------------------------------------------------------------------------
LINKS = {
  "4.2"   => [ [ "A.5.31", "supports", "Legal and regulatory requirements are a large part of what interested parties require." ] ],
  "5.1"   => [ [ "A.5.4", "supports", "Management responsibilities are how leadership commitment reaches staff." ] ],
  "5.2"   => [ [ "A.5.1", "satisfies", "The information security policy required by this clause is the policy set maintained under A.5.1." ] ],
  "5.3"   => [ [ "A.5.2", "satisfies", "Roles and responsibilities are assigned and recorded under A.5.2." ],
              [ "A.5.3", "supports", "Segregation of duties constrains how those roles may be combined." ] ],
  "6.1.2" => [ [ "A.5.7", "supports", "Threat intelligence is an input to identifying risk." ] ],
  "7.2"   => [ [ "A.6.3", "satisfies", "Competence is built and demonstrated through the training programme." ] ],
  "7.3"   => [ [ "A.6.3", "satisfies", "Awareness is delivered by the same training programme." ],
              [ "A.5.10", "supports", "Acceptable use is the behaviour staff must be aware of." ] ],
  "7.4"   => [ [ "A.5.5", "supports", "Contact with authorities is part of planned external communication." ],
              [ "A.5.6", "supports", "Contact with special interest groups likewise." ] ],
  "7.5.1" => [ [ "A.5.37", "supports", "Documented operating procedures are part of the documented information." ] ],
  "7.5.3" => [ [ "A.5.33", "satisfies", "Control of documented information is the protection of records." ],
              [ "A.5.12", "supports", "Classification drives how each document must be handled." ] ],
  "8.1"   => [ [ "A.5.37", "satisfies", "Operational control is exercised through documented procedures." ],
              [ "A.8.32", "supports", "Change management controls planned changes." ] ],
  "8.2"   => [ [ "A.5.7", "supports", "Threat intelligence triggers reassessment between cycles." ] ],
  "9.1"   => [ [ "A.8.16", "satisfies", "Monitoring activities are how ISMS performance is observed." ],
              [ "A.8.15", "supports", "Logging produces what monitoring measures." ],
              [ "A.5.36", "supports", "Compliance checking measures conformance with policy." ] ],
  "9.2.1" => [ [ "A.5.35", "satisfies", "Independent review of information security is the internal audit activity." ] ],
  "9.2.2" => [ [ "A.5.35", "supports", "The independent review programme and the audit programme are the same work." ] ],
  "9.3.1" => [ [ "A.5.4", "supports", "Management responsibilities include holding the review." ] ],
  "10.2"  => [ [ "A.5.27", "satisfies", "Learning from incidents is corrective action applied to security events." ],
              [ "A.5.26", "supports", "Incident response is where nonconformities most often surface." ] ]
}.freeze

iso_fw = Framework.find_by!(code: "ISO27001")
created = 0
LINKS.each do |clause_code, entries|
  clause = Clause.find_by(code: clause_code)
  next if clause.nil?

  entries.each do |control_code, relation, note|
    control = Control.find_by(framework: iso_fw, code: control_code)
    next if control.nil?

    link = ClauseControlLink.find_or_initialize_by(clause:, control:)
    link.assign_attributes(relation:, note:)
    created += 1 if link.new_record?
    link.save!
  end
end
puts "Clause-control links: #{ClauseControlLink.count} (#{ClauseControlLink.satisfying.count} satisfying)"

# The remaining clause links, and the deliberate absences.
MORE_LINKS = {
  "4.3"   => [ [ "A.5.9", "supports", "The asset inventory is what the scope boundary is drawn around." ],
              [ "A.5.23", "supports", "Cloud services determine where the boundary actually sits." ] ],
  "4.4"   => [ [ "A.5.37", "supports", "The ISMS processes are operated through documented procedures." ] ],
  "6.3"   => [ [ "A.8.32", "supports", "Planned changes to the ISMS run through change management." ] ],
  "7.5.2" => [ [ "A.5.13", "supports", "Labelling is how documents carry their identification and classification." ],
              [ "A.5.12", "supports", "Classification determines the handling a document requires." ] ],
  "8.3"   => [ [ "A.8.32", "supports", "Implementing the treatment plan is itself a set of changes to control." ] ],
  "9.3.2" => [ [ "A.8.16", "supports", "Monitoring output is a required input to the management review." ],
              [ "A.5.35", "supports", "Independent review results are a required input." ] ],
  "9.3.3" => [ [ "A.5.4", "supports", "Management responsibilities carry the decisions the review produces." ] ],
  "10.1"  => [ [ "A.5.27", "supports", "Learning from incidents is one source of improvement." ] ]
}.freeze

MORE_LINKS.each do |clause_code, entries|
  clause = Clause.find_by(code: clause_code)
  next if clause.nil?

  entries.each do |control_code, relation, note|
    control = Control.find_by(framework: iso_fw, code: control_code)
    next if control.nil?

    link = ClauseControlLink.find_or_initialize_by(clause:, control:)
    link.assign_attributes(relation:, note:)
    link.save!
  end
end

# Clauses with no Annex A control behind them, and why. Recorded explicitly so
# a reader can tell a deliberate absence from an omission.
NO_LINK = {
  "4.1" => "Understanding context is an analysis activity. No Annex A control " \
           "produces it; the controls are selected later, in 6.1.3, partly on " \
           "the basis of what this analysis found.",
  "6.1.1" => "A planning instruction rather than a requirement with its own " \
             "output. Its substance is delivered by 6.1.2 and 6.1.3.",
  "6.1.3" => "This is the clause under which every Annex A control is selected, " \
             "so linking it to individual controls would misrepresent the " \
             "relationship. Its output is the Statement of Applicability.",
  "6.2" => "Setting measurable objectives is a management activity. Annex A " \
           "contains no control that sets objectives for the ISMS.",
  "7.1" => "Providing resources is a management decision. There is no Annex A " \
           "control for funding or staffing the ISMS."
}.freeze

NO_LINK.each do |code, reason|
  Clause.find_by(code:)&.update!(no_control_link_reason: reason)
end

linked_ids = ClauseControlLink.distinct.pluck(:clause_id)
unexplained = Clause.requirements.where.not(id: linked_ids)
                    .where(no_control_link_reason: nil)
puts "Clause links: #{ClauseControlLink.count} across " \
     "#{linked_ids.size} of #{Clause.requirements.count} requirements; " \
     "#{NO_LINK.size} deliberate absences recorded; " \
     "#{unexplained.count} unexplained#{unexplained.any? ? " (#{unexplained.pluck(:code).join(', ')})" : ''}"
