# The specification a piece of evidence for this control has to meet.
class EvidenceRequirement < ApplicationRecord
  ARTEFACT_TYPES = %w[
    approved_policy procedure_document register_extract configuration_export
    log_sample access_review_record training_record test_result
    third_party_report signed_agreement disposal_certificate meeting_minutes
    ticket_export screenshot
  ].freeze

  belongs_to :control

  validates :artefact_type, inclusion: { in: ARTEFACT_TYPES }
  validates :summary, presence: true
  validates :validity_days, numericality: { in: 1..3650 }

  def expires_from(collected_on) = collected_on + validity_days
end
