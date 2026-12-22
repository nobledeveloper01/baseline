module Api
  module V1
    class FrameworksController < ApplicationController
      def index
        frameworks = Framework.includes(:controls).order(:code)
        adopted = ControlAdoption.where(tenant_id: Current.tenant_id)
                                 .group(:control_id).count

        render json: {
          frameworks: frameworks.map do |f|
            ids = f.controls.map(&:id)
            {
              id: f.id, code: f.code, name: f.name, version: f.version,
              authority: f.authority,
              control_count: ids.size,
              adopted_count: ids.count { |id| adopted.key?(id) },
              categories: f.controls.map(&:category).compact.uniq.sort
            }
          end
        }
      end
    end
  end
end
