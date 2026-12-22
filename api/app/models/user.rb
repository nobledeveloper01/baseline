class User < ApplicationRecord
  ROLES = %w[admin contributor auditor].freeze

  has_secure_password

  belongs_to :tenant
  has_many :owned_risks, class_name: "Risk", foreign_key: :owner_id,
    inverse_of: :owner, dependent: :nullify

  validates :email, presence: true,
    format: { with: URI::MailTo::EMAIL_REGEXP },
    uniqueness: { scope: :tenant_id, case_sensitive: false }
  validates :name, presence: true
  validates :role, inclusion: { in: ROLES }

  normalizes :email, with: ->(e) { e.to_s.strip.downcase }

  ROLES.each { |r| define_method("#{r}?") { role == r } }

  # An auditor can see everything in the tenant and change nothing. That is the
  # whole point of the role: external assessors get read access without a
  # side channel for altering the evidence they are assessing.
  def read_only? = auditor?
end
