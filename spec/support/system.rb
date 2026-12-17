if defined?(Selenium::WebDriver)
  Selenium::WebDriver.logger.level = :error

  # Capybara's built-in :selenium driver launches Firefox. Browser specs are
  # Chrome-only, so make every Selenium driver name resolve to headless Chrome
  # — nothing can silently fall back to (or download) Firefox.
  chrome_driver = lambda do |app|
    options = Selenium::WebDriver::Chrome::Options.new
    options.add_argument("--headless=new")
    options.add_argument("--disable-dev-shm-usage")
    options.add_argument("--window-size=1440,1400")
    Capybara::Selenium::Driver.new(app, browser: :chrome, options: options)
  end
  Capybara.register_driver(:selenium, &chrome_driver)
  Capybara.register_driver(:selenium_headless, &chrome_driver)
  Capybara.javascript_driver = :selenium_chrome_headless

  # CHROMEDRIVER_PATH pins the driver binary. Selenium prefers whatever chromedriver sits on PATH, so an
  # outdated one there cannot drive a newer Chrome; this override points at a matching driver instead.
  if ENV["CHROMEDRIVER_PATH"].present?
    Selenium::WebDriver::Chrome::Service.driver_path = ENV["CHROMEDRIVER_PATH"]
  end
end

RSpec.configure do |config|
  config.before(type: :system) do
    driven_by(:rack_test)
  end

  config.before(type: :system, js: true) do
    # Browser specs run in headless Chrome only; selenium-manager fetches a
    # matching chromedriver. Headless Chrome counts its own UI in
    # --window-size, so the extra height gives a ~1440x1200 viewport.
    driven_by(:selenium, using: :headless_chrome, screen_size: [1440, 1400]) do |options|
      # CI containers have a small /dev/shm, which crashes Chrome tabs.
      options.add_argument("--disable-dev-shm-usage")
    end
  end

  # The fixed cookie banner covers buttons near the bottom of the viewport, so
  # where it lands decides whether a click is intercepted — making browser
  # specs order- and layout-dependent. Pre-record consent for JS specs (after
  # the driver above is selected); tag a spec `cookie_banner: true` to see it.
  config.before(type: :system, js: true) do |example|
    preset_cookie_consent unless example.metadata[:cookie_banner]
  end
end
