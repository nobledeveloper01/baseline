module AuthHelpers
  def auth_headers(user)
    { "Authorization" => "Bearer #{AuthToken.issue(user)}" }
  end

  def json = JSON.parse(response.body)
end
