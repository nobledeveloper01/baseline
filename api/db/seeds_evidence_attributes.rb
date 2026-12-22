# Give the seeded evidence the attributes an assessment needs, so the demo
# shows real verdicts rather than "not recorded" everywhere.
#
# The spread is deliberate: most artefacts pass, some have advisory problems,
# a few would be rejected. A demo where everything passes demonstrates nothing
# — the whole argument is that attached and unexpired is not the same as
# defensible.
Tenant.unscoped.find_each do |tenant|
  Current.tenant = tenant

  Evidence.includes(control_adoption: :control).each_with_index do |evidence, idx|
    req = evidence.requirement
    next if req.nil?

    attrs = {}
    attrs[:source_system] = %w[GitHub Okta AWS Jira Confluence].sample if req.requires_source_system

    if req.requires_approval && (idx % 5) != 2
      # Every fifth is left unapproved: a real and very common defect.
      attrs[:approved_by] = [ "A. Mensah", "T. Olatunji", "R. Varga" ].sample
      attrs[:approved_on] = evidence.collected_on - (1 + idx % 10)
    end

    if req.requires_period
      # Every seventh covers a window too short to show consistent operation.
      span = (idx % 7) == 4 ? 6 : 90
      attrs[:period_end] = evidence.collected_on
      attrs[:period_start] = evidence.collected_on - span
    end

    if req.requires_sample
      population = 40 + (idx * 7) % 400
      attrs[:population_size] = population
      # Every fourth sample is too thin to rely on.
      attrs[:sample_size] = (idx % 4) == 1 ? 3 : [ (population * 0.12).ceil, 25 ].min
    end

    evidence.update_columns(attrs) if attrs.any?
  end
end
Current.tenant = nil

Current.tenant = Tenant.unscoped.first
verdicts = Hash.new(0)
Evidence.includes(control_adoption: :control).each { |e| verdicts[e.assessment.verdict] += 1 }
puts "Assessment verdicts for #{Current.tenant.slug}: " +
     verdicts.sort_by { |_, n| -n }.map { |v, n| "#{v} #{n}" }.join(", ")
Current.tenant = nil
