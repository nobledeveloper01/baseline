module Api
  module V1
    class IsoController < ApplicationController
      def readiness
        authorize :audit, :verify?
        render json: Iso::Readiness.new.as_json
      end

      def soa
        authorize :audit, :verify?
        render json: Iso::StatementOfApplicability.new.as_json
      end

      def clauses
        authorize :audit, :verify?

        adoptions = ClauseAdoption.includes(:clause, :owner).to_a
                                  .index_by { |a| a.clause.code }

        links = ClauseControlLink.includes(:control).group_by(&:clause_id)
        statuses = ControlAdoption.includes(:control)
                                  .to_a.index_by(&:control_id)

        render json: {
          clauses: Clause.ordered.map do |clause|
            adoption = adoptions[clause.code]
            {
              code: clause.code, title: clause.title,
              parent_code: clause.parent_code, depth: clause.depth,
              purpose: clause.purpose,
              steps: clause.steps,
              evidence_examples: clause.evidence_examples,
              status: adoption&.status,
              owner: adoption&.owner&.name,
              notes: adoption&.notes,
              last_reviewed_on: adoption&.last_reviewed_on,
              # Annex A is not a separate programme: clause 6.1.3 is where
              # controls are selected, and several clauses are discharged in
              # practice by specific controls. Sent with the clause so the
              # connection is visible rather than implied.
              selects_controls: clause.selects_controls?,
              controls: (links[clause.id] || []).map do |link|
                a = statuses[link.control_id]
                {
                  code: link.control.code, title: link.control.title,
                  relation: link.relation, note: link.note,
                  status: a&.status, evidenced: a&.evidenced?
                }
              end
            }
          end
        }
      end

      def update_clause
        adoption = ClauseAdoption.joins(:clause)
                                 .find_by!(clauses: { code: params[:code] })
        authorize adoption, :update?

        adoption.update!(clause_params)
        AuditEvent.record!(action: "clause.updated", subject: adoption,
                           changeset: adoption.previous_changes.except("updated_at"))
        render json: { code: params[:code], status: adoption.status }
      end

      private

      def clause_params
        params.expect(clause_adoption: %i[status notes owner_id last_reviewed_on])
      end
    end
  end
end
