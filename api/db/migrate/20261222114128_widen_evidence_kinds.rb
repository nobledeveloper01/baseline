class WidenEvidenceKinds < ActiveRecord::Migration[8.1]
  # The evidence kind vocabulary and the evidence specification vocabulary
  # were separate, which meant a record could never be matched to the
  # specification written for it. This widens the constraint to the artefact
  # types the specifications use, keeping the five original values valid so
  # existing rows are untouched.
  LEGACY = %w[document screenshot log_export attestation scan_report].freeze
  ARTEFACTS = %w[
    approved_policy procedure_document register_extract configuration_export
    log_sample access_review_record training_record test_result
    third_party_report signed_agreement disposal_certificate meeting_minutes
    ticket_export
  ].freeze

  def up
    remove_check_constraint :evidences, name: "evidences_kind_valid"
    add_check_constraint :evidences,
      "kind IN (#{(LEGACY + ARTEFACTS).uniq.map { |k| "'#{k}'" }.join(',')})",
      name: "evidences_kind_valid"
  end

  def down
    remove_check_constraint :evidences, name: "evidences_kind_valid"
    add_check_constraint :evidences,
      "kind IN (#{LEGACY.map { |k| "'#{k}'" }.join(',')})",
      name: "evidences_kind_valid"
  end
end
