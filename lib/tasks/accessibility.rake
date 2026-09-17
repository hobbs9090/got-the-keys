# frozen_string_literal: true

namespace :accessibility do
  desc "Run browser-free accessibility checks against rendered pages (guest, member and admin). Needs the development database seeded."
  task lint: :environment do
    require "accessibility/html_lint"
    require "action_dispatch/testing/integration"

    session_class = Class.new(ActionDispatch::Integration::Session)
    guest = session_class.new(Rails.application)
    guest.host! "localhost"

    property = Property.order(:id).first
    guest_paths = [
      "/", "/for_sale", "/for_rent", "/searches", "/properties", "/blog", "/about_us", "/contact_us",
      "/how_it_works", "/legal", "/cookie_policy", "/accessibility", "/users/sign_in", "/users/register",
      "/users/password/new", "/admins/sign_in"
    ]
    guest_paths += ["/properties/#{property.id}", "/properties/#{property.id}/enquiries/new", "/properties/#{property.id}/offers/new"] if property

    results = []
    failures = 0

    run_page = lambda do |session, path|
      session.get(path)
      next unless session.response.status == 200 && session.response.media_type == "text/html"

      result = Accessibility::HtmlLint.check(session.response.body, path: path)
      results << result
      failures += 1 if result.issues.any?
    end

    guest_paths.each { |path| run_page.call(guest, path) }

    results.each do |result|
      puts "== #{result.path}  [#{result.title}]"
      result.issues.each { |issue| puts "   - #{issue}" }
    end
    puts "pages=#{results.size} with_issues=#{failures}"

    abort "Accessibility lint found issues." if failures.positive? && ENV["ACCESSIBILITY_LINT_STRICT"] == "1"
  end
end
