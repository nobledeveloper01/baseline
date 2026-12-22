class Evidence < ApplicationRecord
  include TenantScoped

  # The artefact vocabulary is EvidenceRequirement::ARTEFACT_TYPES: that is
  # the one the specifications are written against, and having two names for
  # the same concept meant a record could never be matched to its own spec.
  #
  # The five coarse values below predate it and are retained so existing rows
  # stay valid. They match no specification precisely, so evidence carrying
  # one falls back to the control's primary spec, and the assessment says so.
  LEGACY_KINDS = %w[document screenshot log_export attestation scan_report].freeze
  KINDS = (EvidenceRequirement::ARTEFACT_TYPES + LEGACY_KINDS).uniq.freeze

  SOURCES = %w[manual automated].freeze

  belongs_to :control_adoption
  belongs_to :collected_by, class_name: "User", optional: true
  belongs_to :connector, optional: true

  validates :title, presence: true
  validates :kind, inclusion: { in: KINDS }
  validates :source, inclusion: { in: SOURCES }
  validates :collected_on, presence: true
  validate :expiry_not_before_collection

  scope :live, ->(as_of = Date.current) {
    where("expires_on IS NULL OR expires_on >= ?", as_of)
  }
  scope :automated, -> { where(source: "automated") }
  scope :manual, -> { where(source: "manual") }
  scope :expiring_within, ->(days) {
    where(expires_on: Date.current..(Date.current + days.days))
  }

  # The specification this artefact is measured against, if the control has
  # one. Matched on kind where possible, else the control's primary spec.
  def requirement
    specs = control_adoption.control.evidence_requirements
    specs.find { |r| r.artefact_type == kind } || specs.first
  end

  # True when this record's kind names an artefact type precisely, rather
  # than falling back to whatever specification the control happens to list
  # first. Surfaced so a reader can tell a matched assessment from an
  # approximate one.
  def specification_matched?
    control_adoption.control.evidence_requirements
                    .any? { |r| r.artefact_type == kind }
  end

  def assessment(as_of: Date.current) = Assessment.new(self, as_of:)

  def expired?(as_of: Date.current) = expires_on.present? && expires_on < as_of

  # Three states, not two.
  #
  # Manual evidence is verifiable as long as it has not expired: a signed
  # policy document does not stop being itself.
  #
  # Automated evidence is only as trustworthy as the source still being
  # alive. If the connector that produced it has not reported inside its
  # expected window, this evidence proves nothing about today — it is a
  # photograph of a system nobody is currently watching. It is deliberately
  # NOT silently treated as still good, which is the failure mode this
  # product exists to make visible.
  def verifiable?(as_of: Time.current)
    return false if expired?(as_of: as_of.to_date)
    return true if source == "manual"

    connector.present? && connector.healthy?(as_of:)
  end

  def verification_state(as_of: Time.current)
    return :expired if expired?(as_of: as_of.to_date)
    return :verified if source == "manual"
    return :orphaned if connector.nil?

    connector.healthy?(as_of:) ? :verified : :unverifiable
  end

  private

  def expiry_not_before_collection
    return if expires_on.nil? || collected_on.nil?
    return if expires_on >= collected_on

    errors.add(:expires_on, "cannot be before the date the evidence was collected")
  end
end
