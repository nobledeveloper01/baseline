# Evidence specifications for every framework.
#
# Built from shared archetypes (db/seed_data/evidence_archetypes.rb) rather
# than bespoke definitions per control, because the acceptance criteria for
# "an approved policy" do not change with the control it serves, and
# duplicating them 140 times would guarantee they drift apart.

require Rails.root.join("db/seed_data/evidence_archetypes")

require Rails.root.join("db/seed_data/framework_evidence_rules")

# Which archetype each control's primary evidence takes, per framework.
SPEC_FOR = {
  "ISO27001" => {
    "approved_policy" => %w[A.5.1 A.5.10 A.5.12 A.5.14 A.5.15 A.5.24 A.5.29
                            A.5.37 A.6.2 A.6.4 A.6.7 A.7.7 A.8.24 A.8.25 A.8.27],
    "procedure_document" => %w[A.5.13 A.5.25 A.5.28 A.5.33 A.7.3 A.7.6 A.8.10
                               A.8.19 A.8.26 A.8.30 A.8.33 A.8.34],
    "register_extract" => %w[A.5.2 A.5.5 A.5.6 A.5.11 A.5.9 A.5.19 A.5.31
                             A.5.32 A.7.10 A.8.18],
    "configuration_export" => %w[A.5.16 A.5.17 A.8.1 A.8.3 A.8.5 A.8.7 A.8.9
                                 A.8.11 A.8.12 A.8.20 A.8.21 A.8.22 A.8.23
                                 A.8.31 A.7.4],
    "log_sample" => %w[A.8.15 A.8.16 A.8.17 A.5.36],
    "access_review_record" => %w[A.5.18 A.8.2 A.6.5 A.5.3],
    "training_record" => %w[A.6.3 A.6.8],
    "test_result" => %w[A.5.30 A.8.8 A.8.13 A.8.14 A.8.28 A.8.29 A.7.5 A.7.11
                        A.7.13 A.8.6],
    "third_party_report" => %w[A.5.20 A.5.21 A.5.22 A.5.23 A.5.35 A.5.7],
    "signed_agreement" => %w[A.6.1 A.6.6 A.5.34],
    "disposal_certificate" => %w[A.7.14 A.7.9],
    "meeting_minutes" => %w[A.5.4 A.5.8 A.5.27 A.8.32],
    "ticket_export" => %w[A.5.26 A.8.4],
    "screenshot" => %w[A.7.1 A.7.2 A.7.8 A.7.12]
  },

  # SOC 2 Trust Services Criteria. Weighted towards artefacts that can
  # demonstrate operation over time, because that is what Type II tests.
  "SOC2" => {
    "approved_policy" => %w[CC1.1],
    "procedure_document" => %w[CC2.1 CC1.3],
    "register_extract" => %w[CC3.2],
    "configuration_export" => %w[CC6.1 CC6.6 CC6.7 CC6.8],
    "log_sample" => %w[CC7.2],
    "access_review_record" => %w[CC6.3],
    "test_result" => %w[CC4.1 CC7.1 CC7.5 CC9.1],
    "meeting_minutes" => %w[CC3.4],
    "ticket_export" => %w[CC6.2 CC7.3 CC8.1]
  },

  "NISTCSF" => {
    "approved_policy" => %w[GV.RM-01 GV.SC-01],
    "procedure_document" => %w[GV.OC-01],
    "register_extract" => %w[ID.AM-01 ID.AM-02],
    "configuration_export" => %w[PR.AA-01 PR.DS-01 PR.DS-02 PR.PS-01],
    "log_sample" => %w[DE.AE-02 DE.CM-01],
    "access_review_record" => %w[PR.AA-05],
    "test_result" => %w[ID.RA-01 RC.RP-01],
    "ticket_export" => %w[RS.MA-01]
  },

  "CISV8" => {
    "approved_policy" => %w[3.1 16.1],
    "register_extract" => %w[1.1 2.1 5.1 17.1],
    "configuration_export" => %w[3.11 4.1 8.1 10.1],
    "access_review_record" => %w[6.2],
    "test_result" => %w[7.1 11.1],
    "ticket_export" => %w[6.1]
  }
}.freeze

# Where a control needs something its archetype does not cover.
EXTRA_MUST_SHOW = {
  "A.5.18" => [ "Service accounts and API credentials, which are the most " \
               "commonly omitted part of the population" ],
  "A.8.13" => [ "A restoration actually performed, not only that backups ran. " \
               "The restore is the control; the backup is a precondition" ],
  "A.8.2"  => [ "Standing administrative access separately from just-in-time " \
               "elevation, since the two carry different risk" ],
  "A.5.30" => [ "Recovery achieved against the stated objective, with the gap " \
               "if it was missed" ],
  "A.8.8"  => [ "Remediation against the deadline for each severity, not only " \
               "the scan output" ],
  "A.6.3"  => [ "Role-specific content where roles face different threats, " \
               "rather than one deck for everyone" ],
  "A.5.22" => [ "Evidence the exceptions in the supplier's report were read " \
               "and acted on" ],
  "CC6.3"  => [ "Termination date against access removal date for each leaver, " \
               "which is the test an assessor actually performs" ],
  "CC8.1"  => [ "Changes deployed WITHOUT an approval record, which is the " \
               "population that matters. A sample of correctly approved " \
               "changes demonstrates nothing about the exceptions" ],
  "CC7.3"  => [ "Time from detection to response for each incident, against " \
               "whatever the policy commits to" ],
  "CC4.1"  => [ "Deficiencies found and what was done about them. An " \
               "evaluation that found nothing is usually evidence the " \
               "evaluation was not performed" ],
  "11.1"   => [ "A recovery actually tested, with the data verified afterwards" ],
  "6.2"    => [ "Time from departure to revocation for every account, not " \
               "merely that revocation eventually happened" ],
  "PR.AA-05" => [ "Accounts holding more privilege than their role requires, " \
                 "which is the outcome the subcategory asks about" ]
}.freeze

created = 0
updated = 0
missing = []
by_framework = Hash.new(0)

SPEC_FOR.each do |framework_code, mapping|
  framework = Framework.find_by(code: framework_code)
  next missing << "framework:#{framework_code}" if framework.nil?

  rules = FRAMEWORK_RULES.fetch(framework_code, {})
  controls = Control.where(framework: framework).index_by(&:code)

  mapping.each do |artefact_type, codes|
    archetype = ARCHETYPES.fetch(artefact_type.to_sym)
    exempt = rules.fetch(:except, []).include?(artefact_type)

    codes.each do |code|
      control = controls[code]
      next missing << "#{framework_code}:#{code}" if control.nil?

      requires = {
        requires_approval: archetype.fetch(:requires_approval, false),
        requires_period: archetype.fetch(:requires_period, false),
        requires_sample: archetype.fetch(:requires_sample, false),
        requires_source_system: archetype.fetch(:requires_source_system, false)
      }
      requires.merge!(rules.fetch(:force, {})) unless exempt

      validity = archetype[:validity_days]
      if (cap = rules[:shorten_validity_to]) && !exempt
        validity = [ validity, cap ].min
      end

      # The note and the extra rejection reasons describe the forced
      # requirements, so an exempt artefact must not carry them. Otherwise a
      # SOC 2 policy is told it "must show the control operating throughout
      # the period" immediately after being exempted from exactly that — a
      # contradiction in the same panel, and an instruction nobody could act
      # on.
      summary = [ archetype[:summary], (rules[:note] unless exempt) ]
                .compact.join(" ")
      rejections = archetype[:rejection_reasons] +
                   (exempt ? [] : rules.fetch(:extra_rejections, []))

      spec = EvidenceRequirement.find_or_initialize_by(
        control: control, artefact_type: artefact_type
      )
      spec.new_record? ? created += 1 : updated += 1
      spec.assign_attributes(
        summary: summary,
        validity_days: validity,
        must_show: archetype[:must_show] + EXTRA_MUST_SHOW.fetch(code, []),
        rejection_reasons: rejections,
        **requires
      )
      spec.save!
      by_framework[framework_code] += 1
    end
  end
end

puts "Evidence specifications: #{EvidenceRequirement.count} " \
     "(#{created} new, #{updated} updated)"
Framework.order(:code).each do |f|
  total = Control.where(framework: f).count
  covered = EvidenceRequirement
            .where(control_id: Control.where(framework: f).select(:id))
            .distinct.count(:control_id)
  gap = Control.where(framework: f)
               .where.not(id: EvidenceRequirement.select(:control_id))
               .pluck(:code).sort
  line = "  #{f.code.ljust(9)} #{covered} of #{total}"
  line += "  missing: #{gap.join(', ')}" if gap.any?
  puts line
end
puts "  unresolved codes: #{missing.join(', ')}" if missing.any?
