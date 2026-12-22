module Api
  module V1
    class SessionsController < ApplicationController
      skip_before_action :authenticate!, only: :create

      def create
        tenant = Tenant.find_by(slug: params[:tenant])
        # Sign-in runs before Current.tenant exists, so it has to reach past
        # the fence. The tenant is still pinned explicitly in the query: this
        # widens what the default scope allows, not what the lookup matches.
        user = tenant && User.unscoped_across_tenants do
          User.find_by(tenant_id: tenant.id, email: params[:email].to_s.downcase)
        end

        # A deactivated account fails sign-in like any other bad credential,
        # and for the same reason it gets the same message: saying "this
        # account was disabled" confirms the address belongs to a real person
        # at a real organisation. Without this they would receive a token
        # that every subsequent request rejects, which looks like a fault
        # rather than a decision.
        user = nil if user&.deactivated_at.present?

        # One message for every failure mode. Distinguishing "no such tenant"
        # from "no such user" from "wrong password" tells an attacker which
        # organisations exist and who works there.
        if user&.authenticate(params[:password])
          render json: {
            token: AuthToken.issue(user),
            user: { id: user.id, name: user.name, email: user.email,
                    role: user.role, tenant: tenant.slug }
          }
        else
          render json: { error: "invalid_credentials" }, status: :unauthorized
        end
      end
    end
  end
end
