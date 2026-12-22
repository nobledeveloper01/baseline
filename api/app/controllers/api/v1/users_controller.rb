module Api
  module V1
    # Managing who has access to the compliance record.
    #
    # Every change here is written to the audit log, because "who could see
    # this, and when" is itself an audit question.
    class UsersController < ApplicationController
      def index
        authorize User
        render json: {
          users: policy_scope(User).order(:name).map { |u| serialize(u) },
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
