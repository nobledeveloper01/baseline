module Api
  module V1
    class EvidencesController < ApplicationController
      def index
        authorize Evidence
        evidences = policy_scope(Evidence).includes(:collected_by,
                                                   control_adoption: :control)
        evidences = evidences.live if params[:live] == "true"
        if params[:expiring_within].present?
          evidences = evidences.expiring_within(params[:expiring_within].to_i)
        end
        render json: { evidences: evidences.map { |e| serialize(e) } }
      end

      def create
        authorize Evidence
        adoption = policy_scope(ControlAdoption).find(params[:control_adoption_id])
        evidence = adoption.evidences.new(evidence_params)
        evidence.collected_by = Current.user
        evidence.tenant = Current.tenant
        evidence.save!
        AuditEvent.record!(
          action: "evidence.attached", subject: evidence,
          changeset: { control: adoption.control.reference, title: evidence.title }
        )
        render json: { evidence: serialize(evidence) }, status: :created
      end

      def destroy
        evidence = policy_scope(Evidence).find(params[:id])
        authorize evidence
        # The audit event is written before the row goes, and it is not
        # cascaded by the delete: the record of a removal outlives the record.
        AuditEvent.record!(
          action: "evidence.removed", subject: evidence,
          changeset: { title: evidence.title,
                       control: evidence.control_adoption.control.reference }
        )
        evidence.destroy!
        head :no_content
      end

      private

      def serialize(e)
        {
          id: e.id, title: e.title, kind: e.kind,
          collected_on: e.collected_on, expires_on: e.expires_on,
          expired: e.expired?,
          verification_state: e.verification_state.to_s,
          control: e.control_adoption.control.reference,
          collected_by: e.collected_by&.name,
          source: e.source,
          connector: e.connector&.name,
          attestation: {
            approved_by: e.approved_by, approved_on: e.approved_on,
            period_start: e.period_start, period_end: e.period_end,
            population_size: e.population_size, sample_size: e.sample_size,
            source_system: e.source_system
          },
          # Whether this artefact would survive contact with an auditor, and
          # why not. The whole point of holding the attestation fields above
          # is that this question becomes answerable.
          assessment: e.assessment.as_json
        }
      end

      def evidence_params
        params.expect(evidence: %i[title kind storage_key checksum
                                   collected_on expires_on
                                   approved_by approved_on
                                   period_start period_end
                                   population_size sample_size source_system])
      end
    end
  end
end
