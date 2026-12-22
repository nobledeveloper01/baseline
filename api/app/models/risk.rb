class Risk < ApplicationRecord
  include TenantScoped

  TREATMENTS = %w[accept mitigate transfer avoid].freeze
  STATUSES = %w[open treated accepted closed].freeze

  belongs_to :owner, class_name: "User", optional: true
  has_many :risk_controls, dependent: :destroy
  has_many :control_adoptions, through: :risk_controls

  validates :title, presence: true
  validates :reference, presence: true, uniqueness: { scope: :tenant_id }
  validates :treatment, inclusion: { in: TREATMENTS }
  validates :status, inclusion: { in: STATUSES }
  validates :inherent_likelihood, :inherent_impact,
    numericality: { in: 1..5 }
  validates :residual_likelihood, :residual_impact,
    numericality: { in: 1..5 }, allow_nil: true
  validate :residual_cannot_exceed_inherent

  before_validation :assign_reference, on: :create

  scope :open_risks, -> { where(status: %w[open treated]) }
  scope :above_appetite, ->(threshold) {
    where("COALESCE(residual_score, inherent_score) > ?", threshold)
  }

  # Residual score falls back to inherent when no treatment has been assessed
  # yet. An untreated risk is not a low risk.
  def effective_score = residual_score || inherent_score

  def band
    case effective_score
    when 1..4 then "low"
    when 5..9 then "moderate"
    when 10..14 then "high"
    else "critical"
    end
  end

  private

  # Computed from the factors rather than read from inherent_score and
  # residual_score, because those are Postgres generated columns and are still
  # nil on an unsaved record. Reading them here would mean the validation
  # silently never fired on create, which is the only time it matters.
  def residual_cannot_exceed_inherent
    return if [ residual_likelihood, residual_impact,
               inherent_likelihood, inherent_impact ].any?(&:nil?)

    residual = residual_likelihood * residual_impact
    inherent = inherent_likelihood * inherent_impact
    return if residual <= inherent

    errors.add(:residual_score, "cannot exceed the inherent score; a control " \
      "cannot make a risk more likely or more damaging than leaving it alone")
  end

  # References are human-facing ("R-0007 was accepted at the March board") so
  # they must never be reused. The counter on the tenant row is bumped inside
  # the database with UPDATE ... RETURNING, which is atomic: two concurrent
  # creates get two different numbers without an application-level lock, and
  # deleting a risk does not wind the counter back.
  def assign_reference
    return if reference.present?
    return if tenant_id.nil?

    next_value = self.class.connection.select_value(
      self.class.sanitize_sql_array([
        "UPDATE tenants SET risk_counter = risk_counter + 1 " \
        "WHERE id = ? RETURNING risk_counter", tenant_id
      ])
    )
    self.reference = format("R-%04d", next_value)
  end
end
