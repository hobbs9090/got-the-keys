require "rails_helper"
require "axe-rspec"

# Runs axe-core (WCAG 2.x A/AA rule sets) against representative public, member and admin pages.
# Complements bin/rails accessibility:lint, which is browser-free and runs on every page.
RSpec.describe "Automated accessibility (axe-core)", type: :system, js: true do
  AXE_TAGS = %i[wcag2a wcag2aa wcag21a wcag21aa wcag22aa best-practice].freeze

  let!(:property) do
    FactoryBot.create(:property, address_line_1: "12 Axe Terrace", town_city: "Tunbridge Wells", postcode: "TN1 1AA")
  end

  def expect_axe_clean
    expect(page).to be_axe_clean.according_to(*AXE_TAGS).excluding("iframe")
  end

  it "keeps the public pages free of axe violations" do
    [root_path, for_sale_index_path, property_path(property), contact_us_path, blog_index_path, new_user_session_path,
     new_user_registration_path, accessibility_index_path].each do |path|
      visit path
      expect(page).to have_css("main")
      expect_axe_clean
    end
  end

  it "keeps the member pages free of axe violations" do
    user = FactoryBot.create(:user, email: "axe-member@example.com", password: "changeme123", password_confirmation: "changeme123")
    visit new_user_session_path
    fill_in "user_email", with: user.email
    fill_in "user_password", with: "changeme123"
    click_button "Sign in"
    expect(page).to have_css('[data-testid="flash-stack"]', wait: 5) # wait for the sign-in redirect before navigating on

    [mine_properties_path, edit_user_registration_path, new_property_appointment_path(property), new_property_offer_path(property)].each do |path|
      visit path
      expect(page).to have_css("main")
      expect_axe_clean
    end
  end

  it "keeps the admin pages free of axe violations" do
    admin = FactoryBot.create(:admin, email: "axe-admin@gotthekeys.com", password: "changeme123", password_confirmation: "changeme123")
    visit new_admin_session_path
    fill_in "admin_email", with: admin.email
    fill_in "admin_password", with: "changeme123"
    click_button "Sign in"
    expect(page).to have_css('[data-testid="flash-stack"]', wait: 5) # wait for the sign-in redirect before navigating on

    [admin_root_path, admin_bookings_path, admin_properties_path, admin_security_path].each do |path|
      visit path
      expect(page).to have_css("main")
      expect_axe_clean
    end
  end
end
