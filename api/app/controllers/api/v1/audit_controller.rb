module Api
  module V1
    class AuditController < ApplicationController
      PAGE = 50
      MAX_PAGE = 200

      def index
        authorize :audit, :index?

        scope = filtered(policy_scope(AuditEvent))
        total = scope.count

        # Paged by sequence rather than offset. The sequence is already
        # monotonic per tenant, so a cursor cannot skip or repeat an event
        # when new ones are appended while somebody is reading.
        scope = scope.where(sequence: ...params[:before].to_i) if params[:before].present?
        events = scope.includes(:actor).order(sequence: :desc).limit(page_size).to_a

        render json: {
          events: events.map { |e| serialize(e) },
          total: total,
          next_before: (events.last.sequence if events.size == page_size),
          actions: policy_scope(AuditEvent).distinct.pluck(:action).sort,
          actors: actors_for_filter
        }
      end

      def verify
        authorize :audit, :verify?
        render json: AuditEvent.verify
      end

      private

      def page_size = params[:limit].present? ? params[:limit].to_i.clamp(1, MAX_PAGE) : PAGE

      def filtered(scope)
        scope = scope.where(action: params[:action_name]) if params[:action_name].present?
        scope = scope.where(actor_id: params[:actor_id]) if params[:actor_id].present?
        scope = scope.where(subject_type: params[:subject_type]) if params[:subject_type].present?
        scope = scope.where(occurred_at: Time.zone.parse(params[:from])..) if params[:from].present?
        scope = scope.where(occurred_at: ..Time.zone.parse(params[:to]).end_of_day) if params[:to].present?
        scope
      end

      def actors_for_filter
        ids = policy_scope(AuditEvent).distinct.pluck(:actor_id).compact
        User.where(id: ids).order(:name).map { |u| { id: u.id, name: u.name } }
      end

      def serialize(event)
        {
          sequence: event.sequence,
          action: event.action,
          actor: event.actor&.name,
          subject_type: event.subject_type,
          subject_id: event.subject_id,
          changeset: event.changeset,
          occurred_at: event.occurred_at,
          # Shown truncated. The full digest is what #verify checks; the
          # screen shows enough of it to be recognisable, not to be retyped.
          digest: event.row_hash&.first(12),
          previous_digest: event.previous_hash&.first(12)
        }
      end
    end
  end
end
