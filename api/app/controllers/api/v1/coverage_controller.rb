module Api
  module V1
    class CoverageController < ApplicationController
      def period
        from = Date.parse(params.fetch(:from))
        to = Date.parse(params.fetch(:to))

        adoptions = ControlAdoption.includes(:evidences, :control)
        render json: Coverage::Period.new(adoptions.to_a, from:, to:).as_json
      rescue KeyError
        render json: { error: "from and to are required (YYYY-MM-DD)" },
               status: :bad_request
      rescue Date::Error
        render json: { error: "from and to must be YYYY-MM-DD dates" },
               status: :bad_request
      rescue Coverage::Period::InvalidWindow,
             Coverage::Period::WindowTooLarge => e
        render json: { error: e.message }, status: :bad_request
      end
    end
  end
end
