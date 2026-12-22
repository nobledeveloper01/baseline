module Api
  module V1
    class AuditController < ApplicationController
      def verify
        authorize :audit, :verify?
        render json: AuditEvent.verify
      end
    end
  end
end
