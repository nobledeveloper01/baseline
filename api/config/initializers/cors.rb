# The React app is served from a different origin in development (Vite on
# 5173, Rails on 3999), so the API has to opt in explicitly.
#
# Origins come from an environment variable rather than a wildcard. The API
# uses bearer tokens held in the client, not cookies, so credentials are not
# sent cross-origin — but an open CORS policy would still let any page on the
# internet read responses using a token it had obtained, which is exactly the
# amplification step worth closing.
Rails.application.config.middleware.insert_before 0, Rack::Cors do
  allow do
    origins(*ENV.fetch("CORS_ORIGINS", "http://localhost:5173,http://127.0.0.1:5173")
                 .split(","))
    resource "/api/*",
      headers: :any,
      methods: %i[get post patch put delete options],
      expose: %w[Authorization],
      max_age: 600
  end
end
