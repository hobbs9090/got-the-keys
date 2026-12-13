require "rails_helper"

# Customer records are linked to accounts by email. Registering doesn't prove
# you own an address, so an unconfirmed account must not see records filed
# under that email (e.g. by a guest or by staff) until it is confirmed.
RSpec.describe "Email confirmation gate", type: :request do
  let(:property) { FactoryBot.create(:property, listing_state: "published") }
  let(:victim_email) { "guest.buyer@example.com" }
  let!(:guest_offer) { FactoryBot.create(:offer, property:, buyer_email: victim_email, notes: "Private chain details") }

  context "with an unconfirmed account registered to someone else's email" do
    let(:squatter) { FactoryBot.create(:user, :unconfirmed, email: victim_email) }

    before { sign_in squatter }

    it "does not show the offer page" do
      get offer_path(guest_offer.public_reference)

      expect(response).to redirect_to(mine_properties_path)
    end

    it "does not list the offer in the customer workspace and asks for confirmation" do
      get mine_properties_path

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include('data-testid="customer-offer-row"')
      expect(response.body).to include(CGI.escapeHTML(I18n.t("ui.account.confirm_email_to_view_records")))
    end

    it "cannot withdraw the offer" do
      patch withdraw_property_offer_path(property, guest_offer)

      expect(guest_offer.reload.status).to eq("received")
    end
  end

  context "once the email is confirmed" do
    let(:owner) { FactoryBot.create(:user, email: victim_email) }

    before { sign_in owner }

    it "shows the offer" do
      get offer_path(guest_offer.public_reference)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(guest_offer.public_reference)
    end

    it "lists it in the customer workspace" do
      get mine_properties_path

      expect(response.body).to include('data-testid="customer-offer-row"')
      expect(response.body).not_to include(CGI.escapeHTML(I18n.t("ui.account.confirm_email_to_view_records")))
    end
  end

  it "sends an unconfirmed user back to the listing after making an offer" do
    buyer = FactoryBot.create(:user, :unconfirmed, email: "new.buyer@example.com")
    sign_in buyer

    expect do
      post property_offers_path(property), params: {
        offer: { confirmed: "1", buyer_name: "New Buyer", buyer_phone: "07700 905100", amount: 575_000 }
      }
    end.to change(Offer, :count).by(1)

    expect(response).to redirect_to(property_path(property))
    expect(flash[:alert]).to eq(I18n.t("ui.account.confirm_email_to_view_records"))
    expect(flash[:notice]).to eq(I18n.t("ui.offers.flash.created"))
  end

  it "sends a confirmed user to the offer after making an offer" do
    buyer = FactoryBot.create(:user, email: "confirmed.buyer@example.com")
    sign_in buyer

    post property_offers_path(property), params: {
      offer: { confirmed: "1", buyer_name: "Confirmed Buyer", buyer_phone: "07700 905101", amount: 575_000 }
    }

    expect(response).to redirect_to(offer_path(Offer.last.public_reference))
  end

  it "emails a confirmation link on web registration" do
    expect do
      post user_registration_path, params: {
        user: {
          first_name: "Rita", last_name: "Reg", mobile_number: "07700 900111", email: "rita@example.com",
          password: "changeme123", password_confirmation: "changeme123", language: "en", terms_of_service: "1"
        }
      }
    end.to change { ActionMailer::Base.deliveries.count }.by(1)

    expect(User.find_by(email: "rita@example.com")).not_to be_confirmed
  end
end
