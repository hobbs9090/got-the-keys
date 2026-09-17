if defined?(Selenium::WebDriver)
  Selenium::WebDriver.logger.level = :error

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
    # SYSTEM_BROWSER=chrome runs the browser specs in headless Chrome for machines where Firefox is unavailable.
    chrome = ENV.fetch("SYSTEM_BROWSER", "firefox") == "chrome"
    # Headless Chrome counts its own UI in --window-size, so give it extra height to match Firefox's viewport.
    driven_by(:selenium, using: chrome ? :headless_chrome : :headless_firefox, screen_size: chrome ? [1440, 1400] : [1440, 1200])
  end
end
