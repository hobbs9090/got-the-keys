require "rails_helper"

RSpec.describe "Api::V1 email confirmation", type: :request do
  describe "POST /api/v1/auth/register" do
    it "reports the account as unconfirmed and sends a confirmation email" do
      expect do
        post "/api/v1/auth/register",
             params: {
               email: "app.user@example.com", password: "changeme123", first_name: "App", last_name: "User",
               mobile_number: "07700 900222", language: "en", terms_of_service: true, device_id: "ios-1"
             }.to_json,
             headers: api_json_headers
      end.to change { ActionMailer::Base.deliveries.count }.by(1)

      expect(response).to have_http_status(:created)
      expect(json_body.dig("user", "email_confirmed")).to be(false)
    end
  end

  describe "POST /api/v1/auth/confirmation" do
    it "resends instructions to an unconfirmed user" do
      user = create(:user, :unconfirmed)

      expect do
        post "/api/v1/auth/confirmation", params: { email: user.email.upcase }.to_json, headers: api_json_headers
      end.to change { ActionMailer::Base.deliveries.count }.by(1)
      expect(response).to have_http_status(:accepted)
    end

    it "returns 202 without sending for unknown or already-confirmed emails" do
      confirmed = create(:user)

      expect do
        post "/api/v1/auth/confirmation", params: { email: "nobody@example.com" }.to_json, headers: api_json_headers
        post "/api/v1/auth/confirmation", params: { email: confirmed.email }.to_json, headers: api_json_headers
      end.not_to change { ActionMailer::Base.deliveries.count }
      expect(response).to have_http_status(:accepted)
    end
  end

  describe "email-matched records" do
    let(:property) { create(:property, listing_state: "published") }
    let(:email) { "claimed@example.com" }
    let!(:offer) { create(:offer, property:, buyer_email: email) }
    let!(:enquiry) { create(:enquiry, property:, customer_email: email) }

    it "are hidden from an unconfirmed account" do
      user = create(:user, :unconfirmed, email: email)

      get "/api/v1/offers", headers: api_auth_headers(user)
      expect(json_body["data"]).to eq([])

      get "/api/v1/enquiries", headers: api_auth_headers(user)
      expect(json_body["data"]).to eq([])

      get "/api/v1/offers/#{offer.public_reference}", headers: api_auth_headers(user)
      expect(response).to have_http_status(:not_found)

      get "/api/v1/me", headers: api_auth_headers(user)
      expect(json_body.dig("user", "email_confirmed")).to be(false)
    end

    it "are returned once the account is confirmed" do
      user = create(:user, email: email)

      get "/api/v1/offers", headers: api_auth_headers(user)
      expect(json_body["data"].map { |o| o["public_reference"] }).to eq([offer.public_reference])
    end
  end
end
