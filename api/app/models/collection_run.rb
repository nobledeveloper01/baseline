class CollectionRun < ApplicationRecord
  include TenantScoped

  STATUSES = %w[running succeeded failed unconfigured].freeze

  belongs_to :connector

  validates :status, inclusion: { in: STATUSES }
  validates :started_at, presence: true

  scope :recent, -> { order(started_at: :desc) }
  scope :failures, -> { where(status: %w[failed unconfigured]) }

  def duration_ms
    return nil if finished_at.nil?

    ((finished_at - started_at) * 1000).round
  end
end
