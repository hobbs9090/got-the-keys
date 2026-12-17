require "rails_helper"

RSpec.describe "Rack::Attack API throttles", type: :request do
  around do |example|
    previous_store = Rack::Attack.cache.store
    previous_enabled = Rack::Attack.enabled
    Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new
    Rack::Attack.enabled = true
    example.run
  ensure
    Rack::Attack.cache.store = previous_store
    Rack::Attack.enabled = previous_enabled
  end

  let(:user) { create(:user) }

  it "keys the per-email login limit on JSON bodies" do
    statuses = 6.times.map do |i|
      post "/api/v1/auth/login",
           params: { email: " #{user.email.upcase} ", password: "wrong", device_id: "ios-1" }.to_json,
           headers: api_json_headers("REMOTE_ADDR" => "10.0.0.#{i + 1}")
      response.status
    end
    expect(statuses.last).to eq(429)
  end

  it "returns the JSON error envelope when an API request is throttled" do
    6.times do |i|
      post "/api/v1/auth/login",
           params: { email: user.email, password: "wrong", device_id: "ios-1" }.to_json,
           headers: api_json_headers("REMOTE_ADDR" => "10.0.1.#{i + 1}")
    end
    expect(response).to have_http_status(:too_many_requests)
    expect(response.media_type).to eq("application/json")
    expect(json_body.dig("error", "code")).to eq("rate_limited")
    expect(response.headers["Retry-After"]).to be_present
  end

  it "does not let a junk bearer token escape the anonymous IP limit" do
    matched = Rack::Attack.throttles.fetch("api/anon").block.call(
      Rack::Attack::Request.new(Rack::MockRequest.env_for("/api/v1/properties", "REMOTE_ADDR" => "10.9.9.9", "HTTP_AUTHORIZATION" => "Bearer junk"))
    )
    expect(matched).to eq("10.9.9.9")
  end

  it "only keys the per-user limit on a verified token" do
    forged = JWT.encode({ "sub" => user.id.to_s }, "not-the-real-signing-secret-#{"x" * 32}", "HS256")
    real, _payload = JwtTokenIssuer.issue(user)
    throttle = Rack::Attack.throttles.fetch("api/user").block
    env = ->(token) { Rack::MockRequest.env_for("/api/v1/me", "HTTP_AUTHORIZATION" => "Bearer #{token}") }

    expect(throttle.call(Rack::Attack::Request.new(env.call(forged)))).to be_nil
    expect(throttle.call(Rack::Attack::Request.new(env.call(real)))).to eq(user.id.to_s)
  end
end
