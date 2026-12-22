module Api
  module V1
    class ControlsController < ApplicationController
      def leverage
        authorize :audit, :verify?
        adoptions = ControlAdoption.includes(:control).to_a
        render json: Controls::Leverage.new(adoptions).as_json
      end
    end
  end
end
