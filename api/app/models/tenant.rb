class Tenant < ApplicationRecord
  has_many :users, dependent: :destroy
  has_many :control_adoptions, dependent: :destroy
  has_many :risks, dependent: :destroy
  has_many :evidences, dependent: :destroy
  has_many :audit_events, dependent: :destroy

  validates :name, presence: true
  validates :slug, presence: true, uniqueness: true,
    format: { with: /\A[a-z0-9-]+\z/, message: "must be lowercase and hyphenated" }

  before_validation :derive_slug, on: :create

  private

  def derive_slug
    self.slug ||= name.to_s.parameterize
  end
end
