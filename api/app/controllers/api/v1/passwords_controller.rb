module Api
  module V1
    # Changing your own password.
    #
    # Deliberately separate from UsersController: that one is administration,
    # restricted to admins and about other people. This is something every
    # role does for themselves, including the read-only auditor, who may not
    # change anything else in the tenant.
    class PasswordsController < ApplicationController
      def update
        user = Current.user

        # The current password is required even though the request is already
        # authenticated. It is what stops someone who walked up to an unlocked
        # laptop from taking the account outright.
        unless user.authenticate(params.dig(:password, :current))
          return render json: { error: "That is not your current password." },
                        status: :unprocessable_content
        end

        new_password = params.dig(:password, :replacement).to_s
        if new_password == params.dig(:password, :current)
          return render json: { error: "The new password must be different." },
                        status: :unprocessable_content
        end

        user.password = new_password
        user.password_changed_at = Time.current

        if user.save
          AuditEvent.record!(action: "user.password_changed", subject: user,
                             changeset: { email: user.email })

          # Every other session is now refused, so this one needs a token
          # issued after the change or the person signs themselves out.
          render json: { token: AuthToken.issue(user) }
        else
          render json: { error: user.errors.full_messages.to_sentence },
                 status: :unprocessable_content
        end
      end
    end
  end
end
