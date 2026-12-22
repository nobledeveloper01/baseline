module Api
  module V1
    # Managing who has access to the compliance record.
    #
    # Every change here is written to the audit log, because "who could see
    # this, and when" is itself an audit question.
    class UsersController < ApplicationController
      PAGE = 25

      def index
        authorize User

        scope = policy_scope(User).order(:name)
        scope = search(scope, params[:q])
        total = scope.count
        pages = [ (total / PAGE.to_f).ceil, 1 ].max
        # Clamped rather than trusted. A page number past the end would
        # otherwise return an empty table with no way back.
        page = params[:page].to_i.clamp(1, pages)

        render json: {
          users: scope.offset((page - 1) * PAGE).limit(PAGE).map { |u| serialize(u) },
          page: page, pages: pages, total: total, per_page: PAGE,
          # Counted over everyone, not over the page. The tiles answer
          # "how many administrators does this organisation have", and a
          # count of the administrators who happen to be on page one is a
          # different number that looks just as plausible.
          summary: summary,
          roles: User::ROLES.map { |r| { value: r, description: ROLE_NOTES.fetch(r) } }
        }
      end

      def create
        authorize User
        user = administration.invite!(user_params)
        render json: { user: serialize(user) }, status: :created
      rescue Users::Administration::Refused => e
        render json: { error: e.message }, status: :unprocessable_entity
      end

      def update
        authorize User
        user = policy_scope(User).find(params[:id])
        changes = params.require(:user)

        administration.change_role!(user, changes[:role]) if changes[:role].present?
        unless changes[:active].nil?
          if ActiveModel::Type::Boolean.new.cast(changes[:active])
            administration.reactivate!(user)
          else
            administration.deactivate!(user)
          end
        end

        render json: { user: serialize(user.reload) }
      rescue Users::Administration::Refused => e
        render json: { error: e.message }, status: :unprocessable_entity
      end

      private

      ROLE_NOTES = {
        "admin" => "Full access, and the only role that can manage people.",
        "contributor" => "Records control status, risks and evidence. " \
                         "Cannot grant access to anyone.",
        "auditor" => "Reads everything, changes nothing. For external " \
                     "assessors who must not be able to alter what they assess."
      }.freeze

      def administration = Users::Administration.new(Current.user)

      def user_params = params.expect(user: %i[name email role password])

      def summary
        everyone = policy_scope(User)
        active = everyone.where(deactivated_at: nil)
        { people: everyone.count, active: active.count,
          administrators: active.where(role: "admin").count }
      end

      # Name or email, case-insensitively. ILIKE rather than a tsvector: the
      # haystack is one organisation\'s staff list, not a corpus.
      def search(scope, term)
        return scope if term.blank?

        like = "%#{ActiveRecord::Base.sanitize_sql_like(term.to_s.strip)}%"
        scope.where("name ILIKE :q OR email ILIKE :q", q: like)
      end

      def serialize(user)
        {
          id: user.id, name: user.name, email: user.email, role: user.role,
          active: user.deactivated_at.nil?,
          deactivated_on: user.deactivated_at&.to_date,
          last_seen_at: user.last_seen_at,
          is_you: user.id == Current.user.id
        }
      end
    end
  end
end
