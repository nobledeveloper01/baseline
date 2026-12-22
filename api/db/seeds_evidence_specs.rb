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

  # The other three frameworks, mapped to the same archetypes. Generated once
  # from explicit grouping rules plus named exceptions, then written here as
  # data: a reader can see and argue with the choice for any control, which a
  # keyword classifier running at seed time would not allow.
  "SOC2" => {
    "access_review_record" => %w[CC6.3 CC6.4],
    "approved_policy" => %w[CC1.1 CC5.3 P1.1 P2.1 P3.1 P3.2 P4.1 P4.2 P4.3 P5.1 P5.2 P6.1 P6.2 P6.3 P6.4 P6.5 P6.6 P6.7 P7.1 P8.1],
    "configuration_export" => %w[A1.2 CC5.2 CC6.1 CC6.6 CC6.7 CC6.8 PI1.5],
    "disposal_certificate" => %w[C1.2 CC6.5],
    "log_sample" => %w[CC7.2],
    "meeting_minutes" => %w[CC1.2 CC3.4],
    "procedure_document" => %w[CC1.3 CC1.5 CC2.1 CC2.3 CC3.1 CC5.1 PI1.1],
    "register_extract" => %w[C1.1 CC3.2 CC3.3],
    "test_result" => %w[A1.1 A1.3 CC4.1 CC7.1 CC7.5 CC9.1 PI1.2 PI1.3 PI1.4],
    "third_party_report" => %w[CC9.2],
    "ticket_export" => %w[CC4.2 CC6.2 CC7.3 CC7.4 CC8.1],
    "training_record" => %w[CC1.4 CC2.2]
  },
  "NISTCSF" => {
    "access_review_record" => %w[PR.AA-05],
    "approved_policy" => %w[GV.PO-01 GV.PO-02 GV.RM-01 GV.RM-02 GV.RM-03 GV.RM-04 GV.RM-05 GV.RM-06 GV.RM-07 GV.SC-01 ID.IM-04],
    "configuration_export" => %w[PR.AA-01 PR.AA-02 PR.AA-03 PR.AA-04 PR.AA-06 PR.DS-01 PR.DS-02 PR.DS-10 PR.IR-01 PR.IR-02 PR.IR-03 PR.IR-04 PR.PS-01 PR.PS-02 PR.PS-04 PR.PS-05 PR.PS-06],
    "log_sample" => %w[DE.AE-02 DE.AE-03 DE.AE-04 DE.AE-06 DE.AE-07 DE.AE-08 DE.CM-01 DE.CM-02 DE.CM-03 DE.CM-06 DE.CM-09],
    "meeting_minutes" => %w[GV.OV-01 GV.OV-02 GV.OV-03 ID.IM-01 ID.IM-02 ID.IM-03],
    "procedure_document" => %w[GV.OC-01 GV.OC-02 GV.OC-04 GV.OC-05 GV.RR-01 GV.RR-02 GV.RR-03 GV.SC-02 ID.RA-08],
    "register_extract" => %w[GV.OC-03 GV.SC-04 ID.AM-01 ID.AM-02 ID.AM-03 ID.AM-04 ID.AM-05 ID.AM-07 ID.AM-08 PR.PS-03],
    "signed_agreement" => %w[GV.SC-05],
    "test_result" => %w[ID.RA-01 ID.RA-02 ID.RA-03 ID.RA-04 ID.RA-05 ID.RA-09 ID.RA-10 PR.DS-11 RC.RP-01 RC.RP-02 RC.RP-03 RC.RP-04 RC.RP-05 RC.RP-06],
    "third_party_report" => %w[GV.SC-03 GV.SC-06 GV.SC-07 GV.SC-08 GV.SC-09 GV.SC-10],
    "ticket_export" => %w[ID.RA-06 ID.RA-07 RC.CO-03 RC.CO-04 RS.AN-03 RS.AN-06 RS.AN-07 RS.AN-08 RS.CO-02 RS.CO-03 RS.MA-01 RS.MA-02 RS.MA-03 RS.MA-04 RS.MA-05 RS.MI-01 RS.MI-02],
    "training_record" => %w[GV.RR-04 PR.AT-01 PR.AT-02]
  },
  "CISV8" => {
    "access_review_record" => %w[6.2 6.8],
    "approved_policy" => %w[15.2 3.1 3.7],
    "configuration_export" => %w[10.1 10.2 10.3 10.4 10.5 10.6 10.7 12.1 12.2 12.3 12.5 12.6 12.7 12.8 13.10 13.11 13.2 13.3 13.4 13.5 13.7 13.8 13.9 16.8 2.5 2.6 2.7 3.10 3.11 3.12 3.13 3.3 3.6 3.9 4.10 4.11 4.12 4.3 4.4 4.5 4.6 4.7 4.8 4.9 6.3 6.4 6.5 6.7 8.10 8.3 8.4 8.9 9.1 9.2 9.3 9.4 9.5 9.6 9.7],
    "disposal_certificate" => %w[3.5],
    "log_sample" => %w[13.1 13.6 3.14 8.11 8.12 8.2 8.5 8.6 8.7 8.8],
    "meeting_minutes" => %w[17.8],
    "procedure_document" => %w[11.1 12.4 16.1 16.10 16.11 16.14 16.2 16.5 16.6 16.7 17.1 17.3 17.4 17.5 17.6 17.9 3.4 3.8 4.1 4.2 7.1 7.2 8.1],
    "register_extract" => %w[1.1 1.2 1.3 1.4 1.5 15.1 15.3 16.4 17.2 2.1 2.2 2.4 3.2 5.1 5.2 5.3 5.4 5.5 5.6 6.6],
    "signed_agreement" => %w[15.4],
    "test_result" => %w[11.2 11.3 11.4 11.5 16.12 16.13 17.7 18.1 18.2 18.3 18.4 18.5 7.3 7.4 7.5 7.6],
    "third_party_report" => %w[15.5 15.6],
    "ticket_export" => %w[15.7 16.3 2.3 6.1 7.7],
    "training_record" => %w[14.1 14.2 14.3 14.4 14.5 14.6 14.7 14.8 14.9 16.9]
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
