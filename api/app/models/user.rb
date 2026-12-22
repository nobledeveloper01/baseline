class User < ApplicationRecord
  # Users are tenant-owned like everything else. Without this, any query that
  # lists users returns every tenant's people: the gap was invisible for as
  # long as users were only ever loaded one-at-a-time by id during sign-in.
  include TenantScoped

  ROLES = %w[admin contributor auditor].freeze

  has_secure_password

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
