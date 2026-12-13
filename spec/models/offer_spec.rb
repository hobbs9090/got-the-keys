require "rails_helper"

RSpec.describe Offer do
  it "moves the property to under offer when accepted" do
    property = FactoryBot.create(:property)
    offer = FactoryBot.create(:offer, property:)

    offer.update!(status: "accepted")

    expect(property.reload.listing_state).to eq("under_offer")
    expect(offer.timeline.last.event_type).to eq("accepted")
  end

  it "does not move the property back to published when another accepted offer still exists" do
    property = FactoryBot.create(:property)
    offer_a = FactoryBot.create(:offer, property:)
    offer_b = FactoryBot.create(:offer, property:)

    offer_a.update!(status: "accepted")
    offer_b.update!(status: "accepted")

    offer_a.update!(status: "rejected")

    expect(property.reload.listing_state).to eq("under_offer")
  end

  it "rejects offers that use the property owner's email address" do
    property = FactoryBot.create(:property, user: FactoryBot.create(:user, email: "owner@example.com"))
    offer = FactoryBot.build(
      :offer,
      property:,
      buyer_email: "owner@example.com"
    )

    expect(offer).not_to be_valid
    expect(offer.errors[:buyer_email]).to include(I18n.t("ui.offers.validation.owner_cannot_offer"))
  end

  it "does not move a sold property back to under offer when another offer is accepted" do
    property = FactoryBot.create(:property)
    offer_a = FactoryBot.create(:offer, property:)
    offer_b = FactoryBot.create(:offer, property:)

    offer_a.update!(status: "completed")
    offer_b.update!(status: "accepted")

    expect(property.reload.listing_state).to eq("sold")
  end

  it "unwinds the sale when the completing offer falls through" do
    property = FactoryBot.create(:property)
    offer = FactoryBot.create(:offer, property:)

    offer.update!(status: "completed")
    offer.update!(status: "withdrawn")

    expect(property.reload.listing_state).to eq("published")
  end

  it "leaves a manually sold property alone when an unrelated offer is rejected" do
    property = FactoryBot.create(:property)
    offer = FactoryBot.create(:offer, property:)
    property.update!(listing_state: "sold")

    offer.update!(status: "rejected")

    expect(property.reload.listing_state).to eq("sold")
  end
end
