class ApplicationController < ActionController::API
  include Pundit::Authorization

  rescue_from Pundit::NotAuthorizedError, with: :forbidden
  rescue_from ActiveRecord::RecordNotFound, with: :not_found
  rescue_from ActiveRecord::RecordInvalid, with: :unprocessable
  rescue_from TenantScoped::MissingTenantError, with: :unauthenticated

  before_action :authenticate!

  private

  def authenticate!
    token = request.authorization.to_s[/\ABearer (.+)\z/, 1]
    return unauthenticated if token.blank?

    user = AuthToken.user_from(token)
    return unauthenticated if user.nil?

    Current.user = user
    Current.request_id = request.request_id
    touch_last_seen(user)
  rescue AuthToken::InvalidToken
    unauthenticated
  end

  # The admin screen shows when each person was last here, which is how an
  # administrator spots accounts nobody is using any more. Written at most
  # once a quarter of an hour: this runs on every authenticated request, and
  # a write per request to answer a question measured in days is waste.
  #
  # update_column deliberately: no validations, no callbacks, no audit event.
  # Being present is not a change to the compliance record.
  LAST_SEEN_RESOLUTION = 15.minutes

  def touch_last_seen(user)
    return if user.last_seen_at && user.last_seen_at > LAST_SEEN_RESOLUTION.ago

    user.update_column(:last_seen_at, Time.current)
  end

  def current_user = Current.user

  def unauthenticated(_e = nil)
    render json: { error: "unauthenticated" }, status: :unauthorized
  end

  def forbidden(_e = nil)
    render json: { error: "forbidden" }, status: :forbidden
  end

  def not_found(_e = nil)
    render json: { error: "not_found" }, status: :not_found
  end

  def unprocessable(e)
    render json: { error: "invalid", details: e.record.errors.to_hash },
      status: :unprocessable_content
  end
end
