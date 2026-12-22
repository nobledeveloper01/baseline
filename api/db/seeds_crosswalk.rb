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

total = Control.where(framework: iso).count
mapped = (ControlMapping.where(source_control_id: iso_controls.values.map(&:id))
                        .distinct.pluck(:source_control_id) +
          ControlMapping.where(target_control_id: iso_controls.values.map(&:id))
                        .distinct.pluck(:target_control_id)).uniq.size

puts "Crosswalk: #{ControlMapping.count} mappings (#{created} new)"
puts "  ISO controls mapped: #{mapped} of #{total}"
puts "  relations: #{ControlMapping.group(:relation).count.sort.map { |r, n| "#{r} #{n}" }.join(', ')}"
puts "  skipped (code not found): #{skipped.uniq.join(', ')}" if skipped.any?
