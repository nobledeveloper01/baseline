module Api
  module V1
    class ControlAdoptionsController < ApplicationController
      def index
        authorize ControlAdoption
        adoptions = policy_scope(ControlAdoption)
                      .includes(:owner, :evidences, control: :framework)
        if params[:framework].present?
          adoptions = adoptions.joins(control: :framework)
                               .where(frameworks: { code: params[:framework] })
        end
        adoptions = adoptions.where(status: params[:status]) if params[:status].present?

        render json: {
          adoptions: adoptions.map { |a| ControlAdoptionSerializer.new(a).as_json },
          summary: Coverage.new(adoptions).as_json
        }
      end

      def update
        adoption = policy_scope(ControlAdoption).find(params[:id])
        authorize adoption
        before = adoption.status
        adoption.update!(adoption_params)
        if before != adoption.status
          AuditEvent.record!(
            action: "control_adoption.status_changed", subject: adoption,
            changeset: { from: before, to: adoption.status,
                         control: adoption.control.reference }
          )
        end
        render json: { adoption: ControlAdoptionSerializer.new(adoption).as_json }
      end

      private

      def adoption_params
        params.expect(control_adoption: %i[status implementation_note owner_id
                                           last_reviewed_on review_interval_days])
      end
    end
  end
end
