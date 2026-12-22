module Api
  module V1
    class RisksController < ApplicationController
      before_action :set_risk, only: %i[show update]

      def index
        authorize Risk
        risks = policy_scope(Risk)
                  .includes(:owner, control_adoptions: :control)
                  .order(Arel.sql("COALESCE(residual_score, inherent_score) DESC"))
        risks = risks.where(status: params[:status]) if params[:status].present?
        risks = risks.above_appetite(params[:above].to_i) if params[:above].present?

        render json: { risks: risks.map { |r| RiskSerializer.new(r).as_json } }
      end

      def show
        authorize @risk
        render json: { risk: RiskSerializer.new(@risk, detailed: true).as_json }
      end

      def create
        authorize Risk
        result = Risks::Create.new(
          attributes: risk_params,
          control_adoption_ids: params[:control_adoption_ids]
        ).call

        if result.success?
          render json: { risk: RiskSerializer.new(result.risk).as_json },
            status: :created
        else
          render json: { error: "invalid", details: result.errors.to_hash },
            status: :unprocessable_content
        end
      end

      def update
        authorize @risk
        before = @risk.attributes.slice(*risk_params.keys.map(&:to_s))
        @risk.update!(risk_params)
        AuditEvent.record!(
          action: "risk.updated", subject: @risk,
          changeset: { before:, after: risk_params.to_h }
        )
        render json: { risk: RiskSerializer.new(@risk).as_json }
      end

      private

      def set_risk = @risk = policy_scope(Risk).find(params[:id])

      def risk_params
        params.expect(risk: %i[title description category treatment status
                               inherent_likelihood inherent_impact
                               residual_likelihood residual_impact
                               owner_id review_due_on])
      end
    end
  end
end
