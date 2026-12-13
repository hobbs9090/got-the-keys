# Capybara 3.40 (the latest release) resets headless Chrome between examples
# with the CDP call Storage.clearDataForOrigin(origin: "*"). Chrome 150+ rejects
# the wildcard ("invalid argument: * is not a valid URL"), which fails every JS
# system spec at teardown when SYSTEM_BROWSER=chrome.
#
# Keep Capybara's behaviour but clear explicitly: all cookies via
# Network.clearBrowserCookies, and local/session storage for the origin the
# example was on (the app server). Remove this once Capybara ships a fix.
require "capybara/selenium/driver"

if defined?(Capybara::Selenium::Driver::ChromeDriver)
  module CapybaraChromeResetCompatibility
    def reset!
      @storage_origin_to_clear = current_http_origin
      super
    ensure
      @storage_origin_to_clear = nil
    end

    def execute_cdp(cmd, params = {})
      return super unless cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"

      super("Network.clearBrowserCookies")
      return if @storage_origin_to_clear.blank?

      storage_types = params[:storageTypes].to_s.split(",") - ["cookies"]
      storage_types << "session_storage" if storage_types.include?("local_storage")
      return if storage_types.empty?

      super(cmd, origin: @storage_origin_to_clear, storageTypes: storage_types.uniq.join(","))
    end

    private

    def current_http_origin
      uri = URI.parse(browser.current_url)
      return unless uri.is_a?(URI::HTTP)

      "#{uri.scheme}://#{uri.host}:#{uri.port}"
    rescue StandardError
      nil
    end
  end

  Capybara::Selenium::Driver::ChromeDriver.prepend(CapybaraChromeResetCompatibility)
end

# Chrome sometimes reports a node that was replaced mid-navigation as a generic
# UnknownError ("Node with given id does not belong to the document") instead
# of StaleElementReferenceError, so Capybara gave up instead of retrying. Treat
# exactly that message as stale; every other UnknownError still fails fast.
module CapybaraChromeDetachedNodeRetry
  DETACHED_NODE_MESSAGE = "does not belong to the document".freeze

  def catch_error?(error, errors = nil)
    return true if error.is_a?(Selenium::WebDriver::Error::UnknownError) && error.message.include?(DETACHED_NODE_MESSAGE)

    super
  end
end

Capybara::Node::Base.prepend(CapybaraChromeDetachedNodeRetry) if defined?(Selenium::WebDriver::Error::UnknownError)
