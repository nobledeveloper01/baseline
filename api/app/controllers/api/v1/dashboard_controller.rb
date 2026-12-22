module Api
  module V1
    class DashboardController < ApplicationController
      def show
        adoptions = ControlAdoption.includes(:evidences, control: :framework).to_a
        risks = Risk.open_risks.to_a

        render json: {
          tenant: { name: Current.tenant.name, slug: Current.tenant.slug },
          coverage: Coverage.new(adoptions).as_json,
          risk_bands: risks.group_by(&:band)
                           .transform_values(&:size),
          risks_above_appetite: risks.count { |r| r.effective_score > 9 },
          reviews_overdue: adoptions.count(&:review_overdue?),
          evidence_expiring_30d: Evidence.expiring_within(30).count,
          recent_activity: AuditEvent.order(occurred_at: :desc).limit(10).map do |e|
            { action: e.action, subject: e.subject_type,
              at: e.occurred_at, actor: e.actor&.name }
          end
        }
      end
    end
  end
end
