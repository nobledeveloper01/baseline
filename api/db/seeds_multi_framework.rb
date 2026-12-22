# Adopt the other three frameworks, deriving their starting status from the
# ISO crosswalk.
#
# This is the claim the crosswalk makes, applied to data: if an ISO control is
# implemented and an `equivalent` control in another framework asks for
# substantially the same work, that work is already done. A `partial` overlap
# is deliberately NOT propagated — it contributes without covering, and
# treating it as coverage is precisely the error the leverage engine exists to
# avoid.
#
# Crucially, the propagation is PARTIAL. Marking every eligible control
# implemented would produce a perfectly consistent catalogue in which nothing
# is ever claimable — and claimable work is the real-world finding this seed
# exists to show: an organisation that has already done the work and has not
# noticed it counts somewhere else. A catalogue with no such gap would hide
# the feature rather than demonstrate it.
#
# So two in five eligible controls are deliberately left open. Those are what
# Controls::Leverage reports back as claimable.

iso = Framework.find_by!(code: "ISO27001")
others = Framework.where.not(code: "ISO27001").to_a

Tenant.unscoped.find_each do |tenant|
  Current.tenant = tenant

  iso_status = ControlAdoption.joins(:control)
                              .where(controls: { framework_id: iso.id })
                              .index_by { |a| a.control_id }

  created = 0
  claimed = 0
  unclaimed_count = 0

  others.each do |framework|
    Control.where(framework: framework).find_each do |control|
      # Every mapping touching this control, in either direction.
      peers = ControlMapping
              .where(source_control: control).or(
                ControlMapping.where(target_control: control)
              ).includes(:source_control, :target_control)

      equivalent_done = peers.any? do |m|
        next false unless m.relation == "equivalent"

        peer = m.source_control_id == control.id ? m.target_control : m.source_control
        next false unless peer.framework_id == iso.id

        iso_status[peer.id]&.status == "implemented"
      end

      adoption = ControlAdoption.find_or_initialize_by(control: control)
      next unless adoption.new_record?

      # Deterministic rather than random, so reseeding gives the same demo.
      unclaimed = (control.id % 5) < 2

      adoption.tenant = tenant
      adoption.status = (equivalent_done && !unclaimed) ? "implemented" : "not_implemented"
      adoption.applicable = true
      adoption.save!
      created += 1
      claimed += 1 if adoption.status == "implemented"
      unclaimed_count += 1 if equivalent_done && adoption.status != "implemented"
    end
  end

  puts "  #{tenant.slug}: #{created} adoptions added across " \
       "#{others.size} frameworks (#{claimed} inherited from an implemented " \
       "ISO equivalent, #{unclaimed_count} left open though the work is done)"
end
Current.tenant = nil

Current.tenant = Tenant.unscoped.first
Framework.order(:code).each do |f|
  scope = ControlAdoption.joins(:control).where(controls: { framework_id: f.id })
  done = scope.where(status: "implemented").count
  puts "  #{f.code.ljust(9)} #{done}/#{scope.count} implemented"
end
Current.tenant = nil
