# Rack::Request#params only covers query strings and form bodies. The JSON API
# (and any JSON client of the web endpoints) posts JSON, so read the body too
# or the per-email throttles never see an email at all.
module RackAttackParams
  MAX_JSON_BODY_BYTES = 16 * 1024

  module_function

  def email(req, *path)
    value = req.params.dig(*path) if req.params.is_a?(Hash)
    value = json_body(req).dig(*path) if value.blank? && json_body(req).is_a?(Hash)
    value.is_a?(String) ? value.strip.downcase.presence : nil
  rescue StandardError
    nil
  end

  def json_body(req)
    return req.env["rack_attack.json_body"] if req.env.key?("rack_attack.json_body")

    req.env["rack_attack.json_body"] =
      if req.media_type == "application/json" && req.body
        raw = req.body.read(MAX_JSON_BODY_BYTES)
        req.body.rewind
        raw.present? ? JSON.parse(raw) : nil
      end
  rescue StandardError
    req.body&.rewind rescue nil
    req.env["rack_attack.json_body"] = nil
  end

  # The user id from a *verified* API bearer token, or nil. Unverified claims
  # can't be used for keys: anyone could rotate `sub` to dodge the limit, or
  # forge a victim's `sub` to get them throttled.
  def api_user_id(req)
    return req.env["rack_attack.api_user_id"] if req.env.key?("rack_attack.api_user_id")

    scheme, token = req.env["HTTP_AUTHORIZATION"].to_s.split(" ", 2)
    payload = JwtTokenIssuer.decode(token.to_s.strip) if scheme&.casecmp("bearer")&.zero? && token.present?
    req.env["rack_attack.api_user_id"] = payload && payload["sub"].presence
  end
end

Rack::Attack.throttle("sign_in/ip", limit: 10, period: 5.minutes) do |req|
  req.ip if req.path == "/users/sign_in" && req.post?
end

Rack::Attack.throttle("sign_in/email", limit: 5, period: 5.minutes) do |req|
  if req.path == "/users/sign_in" && req.post?
    RackAttackParams.email(req, "user", "email")
  end
end

Rack::Attack.throttle("admin_sign_in/ip", limit: 5, period: 5.minutes) do |req|
  req.ip if req.path == "/admins/sign_in" && req.post?
end

Rack::Attack.throttle("admin_sign_in/email", limit: 5, period: 5.minutes) do |req|
  if req.path == "/admins/sign_in" && req.post?
    RackAttackParams.email(req, "admin", "email")
  end
end

Rack::Attack.throttle("password_reset/ip", limit: 5, period: 10.minutes) do |req|
  req.ip if req.path == "/users/password" && req.post?
end

Rack::Attack.throttle("password_reset/email", limit: 3, period: 10.minutes) do |req|
  if req.path == "/users/password" && req.post?
    RackAttackParams.email(req, "user", "email")
  end
end

Rack::Attack.throttle("confirmation/ip", limit: 5, period: 10.minutes) do |req|
  req.ip if %w[/users/confirmation /api/v1/auth/confirmation].include?(req.path) && req.post?
end

Rack::Attack.throttle("confirmation/email", limit: 3, period: 10.minutes) do |req|
  next unless req.post?

  if req.path == "/users/confirmation"
    RackAttackParams.email(req, "user", "email")
  elsif req.path == "/api/v1/auth/confirmation"
    RackAttackParams.email(req, "email")
  end
end

Rack::Attack.throttle("account_unlock/ip", limit: 5, period: 10.minutes) do |req|
  req.ip if req.path == "/users/unlock" && req.post?
end

Rack::Attack.throttle("registration/ip", limit: 10, period: 10.minutes) do |req|
  req.ip if req.path == "/users/register" && req.post?
end

# ----------------------------------------------------------------------------
# JSON API throttles. See docs/api/v1-spec.md §8.4.
# ----------------------------------------------------------------------------
Rack::Attack.throttle("api_login/ip", limit: 10, period: 5.minutes) do |req|
  req.ip if req.path == "/api/v1/auth/login" && req.post?
end

Rack::Attack.throttle("api_login/email", limit: 5, period: 5.minutes) do |req|
  if req.path == "/api/v1/auth/login" && req.post?
    RackAttackParams.email(req, "email")
  end
end

Rack::Attack.throttle("api_register/ip", limit: 10, period: 10.minutes) do |req|
  req.ip if req.path == "/api/v1/auth/register" && req.post?
end

Rack::Attack.throttle("api_password/ip", limit: 5, period: 10.minutes) do |req|
  req.ip if req.path == "/api/v1/auth/password" && req.post?
end

Rack::Attack.throttle("api_password/email", limit: 3, period: 10.minutes) do |req|
  if req.path == "/api/v1/auth/password" && req.post?
    RackAttackParams.email(req, "email")
  end
end

Rack::Attack.throttle("api_refresh/ip", limit: 60, period: 1.minute) do |req|
  req.ip if req.path == "/api/v1/auth/refresh" && req.post?
end

# Catch-all for authenticated API requests, keyed by the verified token's user.
Rack::Attack.throttle("api/user", limit: 600, period: 1.minute) do |req|
  RackAttackParams.api_user_id(req) if req.path.start_with?("/api/")
end

# Everything else under /api/ — anonymous browsing, but also requests carrying
# a missing, garbage or expired token — is limited per IP.
Rack::Attack.throttle("api/anon", limit: 300, period: 1.minute) do |req|
  req.ip if req.path.start_with?("/api/") && RackAttackParams.api_user_id(req).nil?
end

Rack::Attack.throttled_responder = ->(req) {
  match_data = req.env["rack.attack.match_data"]
  now        = match_data[:epoch_time]
  retry_after = match_data[:period] - (now % match_data[:period])

  message = "Too many requests. Please try again later."

  if req.path.start_with?("/api/")
    # Same JSON error envelope as the rest of the API (spec §7).
    body = { error: { code: "rate_limited", message: message, request_id: req.env["action_dispatch.request_id"] }.compact }
    [429, { "Content-Type" => "application/json", "Retry-After" => retry_after.to_s }, [body.to_json]]
  else
    [429, { "Content-Type" => "text/plain", "Retry-After" => retry_after.to_s }, [message]]
  end
}
