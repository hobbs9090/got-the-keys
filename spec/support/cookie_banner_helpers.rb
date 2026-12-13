# The cookie banner is fixed to the bottom of the viewport and can cover form
# buttons, which makes clicks flaky. Dismiss it in a language-independent way.
module CookieBannerHelpers
  # Records cookie consent so the fixed banner can't intercept clicks. Called
  # from spec/support/system.rb *after* the Chrome driver is selected.
  def preset_cookie_consent
    visit "/up"
    page.driver.browser.manage.add_cookie(name: "gotthekeys_cookie_consent", value: "essential", path: "/")
  end

  def dismiss_cookie_banner_if_present
    return unless page.has_css?('[data-testid="cookie-banner"]', wait: 1)

    within('[data-testid="cookie-banner"]') do
      find("#cookie_preference_essential", visible: false).ancestor("form").find('[type="submit"]').click
    end
    expect(page).to have_no_css('[data-testid="cookie-banner"]', wait: 5)
  end
end

RSpec.configure do |config|
  config.include CookieBannerHelpers, type: :system
end
