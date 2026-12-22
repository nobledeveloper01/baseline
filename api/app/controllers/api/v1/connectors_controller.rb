module Api
  module V1
    class ConnectorsController < ApplicationController
      def index
        connectors = Connector.includes(:collection_runs).order(:name)

        render json: {
          connectors: connectors.map { |c| serialize(c) },
          # Surfaced at the collection level so a reviewer sees the health of
          # the pipeline itself, not only of individual controls.
          stale_count: connectors.count { |c| !c.healthy? }
        }
      end

      def collect
        connector = Connector.find(params[:id])
        authorize connector, :update?

        run = Collectors::Runner.new(connector).call
        render json: {
          run: {
            status: run.status, duration_ms: run.duration_ms,
            evidence_touched: run.evidence_touched,
            error: run.error_message
          },
          connector: serialize(connector.reload)
        }, status: run.status == "succeeded" ? :ok : :unprocessable_entity
      end

      private

      def serialize(connector)
        {
          id: connector.id, name: connector.name, kind: connector.kind,
          enabled: connector.enabled,
          health: connector.health.to_s,
          expected_interval_hours: connector.expected_interval_hours,
          last_success_at: connector.last_success_at,
          hours_since_success: connector.hours_since_success,
          last_error: connector.last_error,
          evidence_count: connector.evidences.size,
          recent_runs: connector.collection_runs.recent.limit(5).map do |r|
            { status: r.status, started_at: r.started_at,
              duration_ms: r.duration_ms, error: r.error_class }
          end
        }
      end
    end
  end
end
