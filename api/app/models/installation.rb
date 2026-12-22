# The deployment itself: its identity, its licence, and what the vendor last
# said about it.
#
# Exactly one row. Not tenant-scoped, because a licence covers the whole
# installation and every tenant inside it; TenantScoped here would make the
# licence unreadable during sign-in, which is precisely when it is needed.
class Installation < ApplicationRecord
  class << self
    # Created on first use rather than by a migration, so that a fresh
    # deployment identifies itself without anyone having to remember a step.
    def current
      first || create!(instance_id: SecureRandom.uuid)
    rescue ActiveRecord::RecordNotUnique
      # Two web workers booting at once both find no row and both insert.
      # The loser re-reads rather than failing the request.
      first
    end
  end

  def licence_claims
    return nil if licence_key.blank?

    @licence_claims ||= Licensing::Key.verify(licence_key)
  rescue Licensing::Key::Invalid
    nil
  end

  def revoked? = revoked_at.present?
end
