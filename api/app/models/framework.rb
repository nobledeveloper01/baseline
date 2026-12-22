# Frameworks and their controls are a shared catalogue, not tenant data. Every
# tenant assesses itself against the same ISO 27001 text, so duplicating the
# catalogue per tenant would mean a correction to one control's wording had to
# be applied N times and could drift between clients.
class Framework < ApplicationRecord
  has_many :controls, dependent: :destroy

  validates :code, presence: true, uniqueness: { scope: :version }
  validates :name, :version, presence: true

  def label = "#{name} (#{version})"
end
