module Api
  module V1
    # The licence screen.
    #
    # Readable by everyone: when the application says it is restricted, the
    # person looking at that message needs to be able to see why, whatever
    # their role. Only an administrator can enter a key.
    class LicenceController < ApplicationController
      def show
        render json: Licensing::Status.new.as_json
      end

      def update
        return forbidden unless current_user.admin?

        key = params.require(:licence)[:key].to_s.strip
        claims = Licensing::Key.verify(key)

        installation = Installation.current
        installation.update!(
          licence_key: key, licence_entered_at: Time.current,
          # A new, genuine key clears a previous revocation. The vendor can
          # withdraw it again at the next heartbeat if they disagree; what
          # this avoids is a customer who has paid being unable to recover
          # without us touching their database.
          revoked_at: nil, revocation_reason: nil
        )

        record_audit(claims)
        render json: Licensing::Status.new(installation.reload).as_json
      rescue Licensing::Key::Invalid => e
        render json: { error: "That key was refused: #{e.message}" },
          status: :unprocessable_content
      end

      private

      # Written for every tenant in the installation. Which licence the
      # record was kept under is itself an audit question, and a per-tenant
      # log that silently omitted it would be incomplete.
      def record_audit(claims)
        Tenant.find_each do |tenant|
          Current.tenant = tenant
          AuditEvent.record!(
            action: "licence.entered", subject: tenant,
            changeset: claims.slice("id", "customer", "plan", "seats", "expires_at")
          )
        end
      ensure
        Current.tenant = current_user.tenant
      end
    end
  end
end
