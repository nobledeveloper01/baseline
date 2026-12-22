class Coverage
  # Coverage across a window rather than on a day.
  #
  # SOC 2 Type II does not ask whether a control is satisfied today. It asks
  # whether the control operated throughout the audit period. A dashboard
  # showing today's state cannot answer that, and a snapshot taken the week
  # before fieldwork answers a different question than the one being asked.
  #
  # Each piece of evidence covers an interval: collected_on to expires_on.
  # For a control, merge its intervals and subtract them from the window.
  # What is left is the set of days inside the audit period when nothing
  # current stood behind that control. Those are the days an auditor will
  # ask about, and they are invisible in every point-in-time view.
  class Period
    MAX_WINDOW_DAYS = 1100 # a little over three years

    class WindowTooLarge < StandardError; end
    class InvalidWindow < StandardError; end

    def initialize(adoptions, from:, to:)
      raise InvalidWindow, "from must be on or before to" if from > to
      raise WindowTooLarge, "window exceeds #{MAX_WINDOW_DAYS} days" if
        (to - from).to_i + 1 > MAX_WINDOW_DAYS

      @adoptions = adoptions
      @from = from
      @to = to
    end

    def as_json
      rows = @adoptions
             .reject { |a| a.status == "not_applicable" }
             .map { |a| row(a) }
             .sort_by { |r| [ -r[:gap_days], r[:control] ] }

      {
        from: @from, to: @to, window_days: window_days,
        controls_in_scope: rows.size,
        fully_covered: rows.count { |r| r[:gap_days].zero? },
        # The headline an auditor cares about: not "how many controls are
        # green" but "across the period, what share of control-days were
        # actually backed by evidence".
        control_days_covered_pct: control_days_pct(rows),
        controls: rows
      }
    end

    private

    def window_days = (@to - @from).to_i + 1

    def row(adoption)
      merged = merge(intervals_for(adoption))
      covered = merged.sum { |s, e| (e - s).to_i + 1 }

      {
        control: adoption.control.reference,
        title: adoption.control.title,
        status: adoption.status,
        covered_days: covered,
        gap_days: window_days - covered,
        # The gaps themselves, not just their total. "You were uncovered for
        # 46 days" invites an argument; "you were uncovered from 3 March to
        # 17 April" starts a remediation.
        gaps: gaps_from(merged).map { |s, e| { from: s, to: e, days: (e - s).to_i + 1 } }
      }
    end

    # Clip each piece of evidence to the window. Evidence that starts before
    # the window still covers the start of it, and evidence with no expiry
    # runs to the end.
    def intervals_for(adoption)
      adoption.evidences.filter_map do |e|
        next if e.collected_on.nil?

        start_on = [ e.collected_on, @from ].max
        end_on = [ e.expires_on || @to, @to ].min
        next if start_on > end_on

        [ start_on, end_on ]
      end
    end

    # Adjacent intervals are joined as well as overlapping ones: evidence
    # expiring on the 5th and its replacement collected on the 6th leaves no
    # actual gap, and reporting a one-day hole there would be noise that
    # trains people to ignore the report.
    def merge(intervals)
      intervals.sort_by(&:first).each_with_object([]) do |(s, e), out|
        if out.any? && s <= out.last[1] + 1
          out.last[1] = [ out.last[1], e ].max
        else
          out << [ s, e ]
        end
      end
    end

    def gaps_from(merged)
      gaps = []
      cursor = @from

      merged.each do |s, e|
        gaps << [ cursor, s - 1 ] if s > cursor
        cursor = [ cursor, e + 1 ].max
      end
      gaps << [ cursor, @to ] if cursor <= @to
      gaps
    end

    def control_days_pct(rows)
      return 100.0 if rows.empty?

      total = rows.size * window_days
      covered = rows.sum { |r| r[:covered_days] }
      (covered * 100.0 / total).round(1)
    end
  end
end
