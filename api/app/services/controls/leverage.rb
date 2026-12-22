module Controls
  # Which unimplemented control, if implemented, advances the most frameworks?
  #
  # A team facing ninety-odd open controls has no principled way to order the
  # work, so it tends to get ordered by whichever framework the loudest
  # customer asked about. The crosswalk already loaded makes a better order
  # computable: ISO A.8.8 and NIST ID.RA-01 and CIS 7.1 are substantially the
  # same work, so doing it once moves three programmes.
  #
  # `equivalent` and `partial` are reported separately and never summed.
  # Counting a partial overlap as full coverage is precisely the error the
  # relation column exists to prevent, and it is the error that produces a
  # confident green dashboard and a failed audit.
  class Leverage
    # Mappings are undirected in practice: if A maps to B, implementing B
    # advances A just as much.
    def initialize(adoptions)
      @by_control_id = adoptions.index_by(&:control_id)
    end

    def as_json
      open = @by_control_id.values.reject do |a|
        %w[implemented not_applicable].include?(a.status)
      end

      rows = open.filter_map { |a| row(a) }
                 .select { |r| r[:frameworks_advanced] > 1 }
                 .sort_by { |r| [ -r[:frameworks_advanced], -r[:equivalent].size, r[:control] ] }

      {
        considered: open.size,
        with_leverage: rows.size,
        controls: rows,
        # The other half of the same data, and the cheaper win. A control
        # that is open but whose equivalent in another framework is already
        # implemented is not work to schedule: it is work already done that
        # nobody has claimed. Reported separately because the action is
        # different — review and attest, rather than build.
        claimable: open.filter_map { |a| claimable_row(a) }
                       .sort_by { |r| r[:control] }
      }
    end

    private

    def row(adoption)
      control = adoption.control
      linked = mappings_for(control.id)
      return nil if linked.empty?

      equivalent, partial = linked.partition { |_, rel| rel == "equivalent" }
                                  .map { |set| set.map(&:first) }

      # Only count the frameworks this work would actually advance: a mapped
      # control that is already implemented is not a reason to do anything.
      reachable = (equivalent + partial).filter_map do |id|
        other = @by_control_id[id]
        next if other.nil? || other.status == "implemented"

        other
      end
      return nil if reachable.empty?

      {
        control: control.reference,
        title: control.title,
        status: adoption.status,
        frameworks_advanced: reachable.map { |a| a.control.framework_id }.uniq.size + 1,
        equivalent: describe(equivalent),
        partial: describe(partial)
      }
    end

    def claimable_row(adoption)
      done = mappings_for(adoption.control_id).filter_map do |id, rel|
        next unless rel == "equivalent"

        other = @by_control_id[id]
        next unless other&.status == "implemented"

        { control: other.control.reference, evidenced: other.evidenced? }
      end
      return nil if done.empty?

      { control: adoption.control.reference, title: adoption.control.title,
        status: adoption.status, satisfied_by: done }
    end

    def describe(ids)
      ids.filter_map do |id|
        a = @by_control_id[id]
        next if a.nil?

        { control: a.control.reference, status: a.status }
      end
    end

    # Both directions of every mapping, in one query.
    def mappings_for(control_id)
      @mappings ||= begin
        index = Hash.new { |h, k| h[k] = [] }
        ControlMapping.pluck(:source_control_id, :target_control_id, :relation)
                      .each do |src, tgt, rel|
          index[src] << [ tgt, rel ]
          index[tgt] << [ src, rel ]
        end
        index
      end
      @mappings[control_id]
    end
  end
end
