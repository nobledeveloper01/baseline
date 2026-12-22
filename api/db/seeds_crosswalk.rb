# Crosswalk from ISO/IEC 27001:2022 Annex A to SOC 2, NIST CSF 2.0 and CIS v8.
#
# `equivalent` means the two controls ask for substantially the same work.
# `partial` means one contributes to the other without covering it. The
# distinction is load-bearing: the leverage engine never sums partials into
# equivalents, because treating a partial overlap as full coverage is how a
# programme ends up confidently non-compliant.
#
# These are judgements, not an official mapping. Where a relation was
# arguable it is recorded as `partial`, which is the conservative direction.

CROSSWALK = {
  "A.5.1"  => [ [ "CC1.1", :partial ] ],
  "A.5.2"  => [ [ "CC1.3", :equivalent ], [ "GV.RM-01", :partial ] ],
  "A.5.3"  => [ [ "PR.AA-05", :partial ], [ "CC1.3", :partial ] ],
  "A.5.4"  => [ [ "CC1.1", :partial ] ],
  "A.5.5"  => [ [ "RS.MA-01", :partial ] ],
  "A.5.6"  => [ [ "ID.RA-01", :partial ] ],
  "A.5.7"  => [ [ "ID.RA-01", :partial ], [ "CC2.1", :partial ] ],
  "A.5.8"  => [ [ "CC3.4", :partial ] ],
  "A.5.9"  => [ [ "1.1", :equivalent ], [ "ID.AM-01", :equivalent ],
               [ "ID.AM-02", :partial ], [ "2.1", :partial ] ],
  "A.5.10" => [ [ "CC1.1", :partial ] ],
  "A.5.12" => [ [ "3.1", :partial ] ],
  "A.5.14" => [ [ "CC6.7", :equivalent ], [ "PR.DS-02", :equivalent ] ],
  "A.5.15" => [ [ "CC6.1", :equivalent ], [ "PR.AA-05", :partial ], [ "6.1", :partial ] ],
  "A.5.16" => [ [ "PR.AA-01", :equivalent ], [ "5.1", :equivalent ], [ "CC6.2", :partial ] ],
  "A.5.17" => [ [ "PR.AA-01", :partial ] ],
  "A.5.18" => [ [ "CC6.2", :equivalent ], [ "CC6.3", :equivalent ],
               [ "6.1", :equivalent ], [ "6.2", :equivalent ] ],
  "A.5.19" => [ [ "GV.SC-01", :equivalent ] ],
  "A.5.20" => [ [ "GV.SC-01", :partial ] ],
  "A.5.21" => [ [ "GV.SC-01", :partial ] ],
  "A.5.22" => [ [ "GV.SC-01", :partial ], [ "CC4.1", :partial ] ],
  "A.5.23" => [ [ "GV.SC-01", :partial ] ],
  "A.5.24" => [ [ "17.1", :equivalent ], [ "RS.MA-01", :partial ] ],
  "A.5.25" => [ [ "DE.AE-02", :equivalent ], [ "CC7.3", :partial ] ],
  "A.5.26" => [ [ "RS.MA-01", :equivalent ], [ "CC7.3", :equivalent ] ],
  "A.5.27" => [ [ "CC7.3", :partial ] ],
  "A.5.29" => [ [ "CC9.1", :partial ] ],
  "A.5.30" => [ [ "CC9.1", :equivalent ], [ "RC.RP-01", :partial ] ],
  "A.5.31" => [ [ "GV.OC-01", :partial ] ],
  "A.5.33" => [ [ "PR.DS-01", :partial ] ],
  "A.5.34" => [ [ "PR.DS-01", :partial ] ],
  "A.5.35" => [ [ "CC4.1", :equivalent ] ],
  "A.5.36" => [ [ "CC4.1", :partial ] ],
  "A.6.1"  => [ [ "CC1.1", :partial ] ],
  "A.6.3"  => [ [ "CC1.1", :partial ] ],
  "A.6.6"  => [ [ "CC1.1", :partial ] ],
  "A.7.4"  => [ [ "DE.CM-01", :partial ] ],
  "A.7.10" => [ [ "3.1", :partial ] ],
  "A.7.14" => [ [ "3.1", :partial ] ],
  "A.8.1"  => [ [ "4.1", :partial ] ],
  "A.8.2"  => [ [ "PR.AA-05", :equivalent ], [ "CC6.1", :partial ] ],
  "A.8.3"  => [ [ "CC6.1", :equivalent ] ],
  "A.8.5"  => [ [ "PR.AA-01", :partial ], [ "CC6.1", :partial ] ],
  "A.8.6"  => [ [ "CC9.1", :partial ] ],
  "A.8.7"  => [ [ "10.1", :equivalent ], [ "CC6.8", :equivalent ] ],
  "A.8.8"  => [ [ "7.1", :equivalent ], [ "ID.RA-01", :equivalent ], [ "CC7.1", :equivalent ] ],
  "A.8.9"  => [ [ "4.1", :equivalent ], [ "PR.PS-01", :equivalent ], [ "CC7.1", :partial ] ],
  "A.8.10" => [ [ "3.1", :partial ] ],
  "A.8.11" => [ [ "PR.DS-01", :partial ] ],
  "A.8.12" => [ [ "CC6.7", :partial ] ],
  "A.8.13" => [ [ "11.1", :equivalent ], [ "RC.RP-01", :partial ] ],
  "A.8.14" => [ [ "CC9.1", :partial ] ],
  "A.8.15" => [ [ "8.1", :equivalent ], [ "CC7.2", :partial ] ],
  "A.8.16" => [ [ "DE.CM-01", :equivalent ], [ "CC7.2", :equivalent ], [ "DE.AE-02", :partial ] ],
  "A.8.20" => [ [ "CC6.6", :equivalent ] ],
  "A.8.21" => [ [ "CC6.6", :partial ] ],
  "A.8.22" => [ [ "CC6.6", :partial ] ],
  "A.8.24" => [ [ "3.11", :equivalent ], [ "PR.DS-01", :partial ], [ "PR.DS-02", :partial ] ],
  "A.8.25" => [ [ "16.1", :equivalent ], [ "CC8.1", :partial ] ],
  "A.8.26" => [ [ "16.1", :partial ] ],
  "A.8.28" => [ [ "16.1", :partial ] ],
  "A.8.29" => [ [ "CC8.1", :partial ] ],
  "A.8.31" => [ [ "CC8.1", :partial ] ],
  "A.8.32" => [ [ "CC8.1", :equivalent ], [ "CC3.4", :partial ] ]
}.freeze

iso = Framework.find_by!(code: "ISO27001")
others = Control.where.not(framework: iso).index_by(&:code)
iso_controls = Control.where(framework: iso).index_by(&:code)

created = 0
skipped = []
CROSSWALK.each do |iso_code, targets|
  source = iso_controls[iso_code]
  next skipped << iso_code if source.nil?

  targets.each do |target_code, relation|
    target = others[target_code]
    next skipped << "#{iso_code}->#{target_code}" if target.nil?

    mapping = ControlMapping.find_or_initialize_by(
      source_control: source, target_control: target
    )
    created += 1 if mapping.new_record?
    mapping.relation = relation.to_s
    mapping.save!
  end
end

# Mappings added once the other catalogues were expanded to their full sets.
# These target the controls the original subsets could not reach — physical
# security above all, where ISO is detailed and the subsets held nothing.
CROSSWALK_EXTENDED = {
  # Physical. ISO devotes fourteen controls to it; CSF covers it in two
  # outcomes and SOC 2 in one criterion, so most of these are `partial` by
  # necessity rather than by caution.
  "A.7.1"  => [ [ "PR.IR-02", :partial ], [ "CC6.4", :partial ] ],
  "A.7.2"  => [ [ "PR.AA-06", :equivalent ], [ "CC6.4", :equivalent ] ],
  "A.7.3"  => [ [ "PR.AA-06", :partial ], [ "CC6.4", :partial ] ],
  "A.7.5"  => [ [ "PR.IR-02", :equivalent ] ],
  "A.7.6"  => [ [ "PR.AA-06", :partial ] ],
  "A.7.7"  => [ [ "14.4", :partial ] ],
  "A.7.8"  => [ [ "PR.IR-02", :partial ] ],
  "A.7.9"  => [ [ "3.6", :partial ], [ "4.11", :partial ] ],
  "A.7.11" => [ [ "PR.IR-02", :partial ], [ "A1.2", :partial ] ],
  "A.7.12" => [ [ "PR.IR-02", :partial ] ],
  "A.7.13" => [ [ "PR.PS-03", :equivalent ], [ "12.1", :partial ] ],
  "A.7.4"  => [ [ "DE.CM-02", :equivalent ] ],
  "A.7.10" => [ [ "3.9", :equivalent ], [ "3.5", :partial ] ],
  "A.7.14" => [ [ "3.5", :equivalent ], [ "CC6.5", :equivalent ], [ "C1.2", :partial ] ],
  # People.
  "A.6.2"  => [ [ "GV.RR-04", :partial ] ],
  "A.6.4"  => [ [ "GV.RR-04", :partial ], [ "CC1.5", :partial ] ],
  "A.6.5"  => [ [ "GV.RR-04", :partial ], [ "CC6.3", :partial ] ],
  "A.6.7"  => [ [ "12.7", :equivalent ], [ "6.4", :partial ] ],
  "A.6.8"  => [ [ "14.6", :equivalent ], [ "17.2", :partial ], [ "17.3", :partial ] ],
  "A.6.1"  => [ [ "GV.RR-04", :partial ], [ "CC1.4", :partial ] ],
  "A.6.3"  => [ [ "PR.AT-01", :equivalent ], [ "14.1", :equivalent ] ],
  # Organisational.
  "A.5.11" => [ [ "CC6.3", :partial ] ],
  "A.5.13" => [ [ "3.7", :equivalent ], [ "ID.AM-05", :partial ] ],
  "A.5.28" => [ [ "RS.AN-06", :equivalent ], [ "RS.AN-07", :equivalent ] ],
  "A.5.32" => [ [ "2.2", :partial ], [ "16.4", :partial ] ],
  "A.5.37" => [ [ "CC5.3", :equivalent ] ],
  "A.5.4"  => [ [ "CC1.5", :equivalent ], [ "GV.RR-02", :partial ] ],
  "A.5.8"  => [ [ "GV.SC-09", :partial ], [ "CC3.4", :partial ] ],
  # Technological.
  "A.8.4"  => [ [ "16.12", :partial ], [ "6.8", :partial ] ],
  "A.8.17" => [ [ "8.4", :equivalent ] ],
  "A.8.18" => [ [ "5.4", :equivalent ], [ "4.8", :partial ] ],
  "A.8.19" => [ [ "2.5", :equivalent ], [ "PR.PS-05", :equivalent ], [ "2.3", :partial ] ],
  "A.8.23" => [ [ "9.3", :equivalent ], [ "9.2", :partial ] ],
  "A.8.27" => [ [ "16.10", :equivalent ], [ "PR.PS-06", :partial ] ],
  "A.8.30" => [ [ "GV.SC-09", :partial ], [ "16.4", :partial ] ],
  "A.8.33" => [ [ "16.8", :partial ], [ "3.12", :partial ] ],
  "A.8.34" => [ [ "CC4.1", :partial ] ],
  "A.8.6"  => [ [ "PR.IR-04", :equivalent ], [ "A1.1", :equivalent ] ],
  "A.8.8"  => [ [ "7.7", :equivalent ], [ "7.2", :partial ], [ "ID.RA-06", :partial ] ],
  "A.8.13" => [ [ "11.5", :equivalent ], [ "PR.DS-11", :equivalent ], [ "RC.RP-03", :partial ] ],
  "A.8.16" => [ [ "13.1", :equivalent ], [ "8.11", :partial ] ],
  "A.8.15" => [ [ "8.2", :equivalent ], [ "PR.PS-04", :equivalent ], [ "8.9", :partial ] ],
  "A.8.25" => [ [ "16.1", :equivalent ], [ "PR.PS-06", :equivalent ] ],
  "A.8.28" => [ [ "16.9", :equivalent ], [ "16.11", :partial ] ],
  "A.8.29" => [ [ "16.13", :equivalent ], [ "18.2", :partial ], [ "18.5", :partial ] ],
  "A.8.31" => [ [ "16.8", :equivalent ] ],
  "A.8.7"  => [ [ "10.6", :partial ], [ "10.7", :partial ] ],
  "A.8.12" => [ [ "3.13", :equivalent ], [ "3.14", :partial ] ],
  "A.8.11" => [ [ "3.12", :partial ] ],
  "A.8.24" => [ [ "3.10", :equivalent ] ],
  "A.8.5"  => [ [ "6.3", :equivalent ], [ "6.5", :equivalent ], [ "PR.AA-03", :equivalent ] ],
  "A.8.2"  => [ [ "5.4", :equivalent ], [ "12.8", :partial ] ],
  "A.8.20" => [ [ "PR.IR-01", :equivalent ], [ "13.4", :partial ] ],
  "A.8.22" => [ [ "12.2", :equivalent ], [ "13.4", :equivalent ] ],
  "A.8.21" => [ [ "12.6", :equivalent ] ],
  "A.8.9"  => [ [ "4.2", :partial ], [ "4.6", :partial ] ],
  "A.8.10" => [ [ "3.5", :equivalent ], [ "3.4", :partial ] ],
  "A.5.9"  => [ [ "3.2", :partial ], [ "ID.AM-07", :partial ] ],
  "A.5.12" => [ [ "3.7", :equivalent ] ],
  "A.5.14" => [ [ "3.10", :partial ] ],
  "A.5.15" => [ [ "6.8", :equivalent ], [ "6.7", :partial ] ],
  "A.5.16" => [ [ "5.6", :equivalent ], [ "5.5", :partial ] ],
  "A.5.17" => [ [ "5.2", :equivalent ], [ "PR.AA-02", :partial ] ],
  "A.5.18" => [ [ "5.3", :equivalent ], [ "6.1", :equivalent ], [ "6.2", :equivalent ] ],
  "A.5.19" => [ [ "15.1", :equivalent ], [ "GV.SC-04", :equivalent ] ],
  "A.5.20" => [ [ "15.4", :equivalent ] ],
  "A.5.21" => [ [ "GV.SC-05", :equivalent ], [ "16.4", :partial ] ],
  "A.5.22" => [ [ "15.6", :equivalent ], [ "GV.SC-07", :equivalent ], [ "DE.CM-06", :partial ] ],
  "A.5.23" => [ [ "15.3", :partial ], [ "8.12", :partial ] ],
  "A.5.24" => [ [ "17.4", :equivalent ], [ "17.5", :partial ] ],
  "A.5.25" => [ [ "DE.AE-08", :equivalent ], [ "17.9", :equivalent ] ],
  "A.5.26" => [ [ "RS.MI-01", :equivalent ], [ "RS.MI-02", :equivalent ] ],
  "A.5.27" => [ [ "17.8", :equivalent ], [ "ID.IM-03", :partial ] ],
  "A.5.29" => [ [ "RC.RP-01", :partial ], [ "A1.2", :partial ] ],
  "A.5.30" => [ [ "11.5", :partial ], [ "A1.3", :equivalent ], [ "RC.RP-05", :partial ] ],
  "A.5.31" => [ [ "GV.OC-03", :equivalent ] ],
  "A.5.34" => [ [ "P4.1", :partial ], [ "P1.1", :partial ] ],
  "A.5.35" => [ [ "CC4.1", :equivalent ], [ "ID.IM-01", :partial ] ],
  "A.5.36" => [ [ "CC4.2", :partial ] ],
  "A.5.7"  => [ [ "ID.RA-02", :equivalent ], [ "DE.AE-07", :partial ] ],
  "A.5.5"  => [ [ "RS.CO-02", :partial ] ],
  "A.5.6"  => [ [ "ID.RA-02", :partial ] ],
  "A.5.1"  => [ [ "GV.PO-01", :equivalent ], [ "CC5.3", :partial ] ],
  "A.5.2"  => [ [ "GV.RR-02", :equivalent ] ],
  "A.5.3"  => [ [ "6.8", :partial ], [ "PR.AA-05", :partial ] ],
  "A.5.10" => [ [ "14.4", :partial ] ],
  "A.5.33" => [ [ "8.10", :partial ], [ "3.4", :partial ] ],
  "A.8.1"  => [ [ "4.10", :partial ], [ "4.12", :partial ], [ "3.6", :partial ] ],
  "A.8.3"  => [ [ "3.3", :equivalent ], [ "6.8", :partial ] ],
  "A.8.14" => [ [ "PR.IR-03", :equivalent ], [ "A1.2", :partial ] ],
  "A.8.26" => [ [ "16.6", :partial ], [ "16.14", :partial ] ],
  "A.8.32" => [ [ "12.3", :partial ], [ "ID.RA-07", :equivalent ] ]
}.freeze

CROSSWALK_EXTENDED.each do |iso_code, targets|
  source = iso_controls[iso_code]
  next skipped << iso_code if source.nil?

  targets.each do |target_code, relation|
    target = others[target_code]
    next skipped << "#{iso_code}->#{target_code}" if target.nil?

    mapping = ControlMapping.find_or_initialize_by(
      source_control: source, target_control: target
    )
    created += 1 if mapping.new_record?
    mapping.relation = relation.to_s
    mapping.save!
  end
end

total = Control.where(framework: iso).count
mapped = (ControlMapping.where(source_control_id: iso_controls.values.map(&:id))
                        .distinct.pluck(:source_control_id) +
          ControlMapping.where(target_control_id: iso_controls.values.map(&:id))
                        .distinct.pluck(:target_control_id)).uniq.size

puts "Crosswalk: #{ControlMapping.count} mappings (#{created} new)"
puts "  ISO controls mapped: #{mapped} of #{total}"
puts "  relations: #{ControlMapping.group(:relation).count.sort.map { |r, n| "#{r} #{n}" }.join(', ')}"
puts "  skipped (code not found): #{skipped.uniq.join(', ')}" if skipped.any?
