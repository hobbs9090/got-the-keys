source 'https://rubygems.org'

ruby '3.4.13'

gem 'rails', '~> 8.1.3'
gem 'puma', '~> 7.2'
gem 'bootsnap', require: false
gem 'sprockets-rails'
gem 'cssbundling-rails'
gem 'jsbundling-rails'
gem 'turbo-rails'
gem 'jbuilder', '~> 2.14'
gem 'devise', '~> 5.0'
gem 'devise-jwt', '~> 0.12'
gem 'devise-two-factor', '~> 6.4'
gem 'rack-attack', '~> 6.7'
gem 'rack-cors', '~> 2.0'
gem 'sentry-rails', '~> 6.4'
gem 'sentry-ruby', '~> 6.4'
gem 'kaminari', '~> 1.2'
gem 'jsonapi-serializer', '~> 2.2'
gem 'openai', '~> 0.56.0'
gem 'rqrcode', '~> 3.0'

group :doc do
  gem 'sdoc', require: false
end

gem 'bcrypt', '~> 3.1.18'
gem 'nokogiri', '~> 1.16'
# json 3.x drops the create_additions option that sprockets 4.2 still passes.
gem 'json', '~> 2.19', '>= 2.19.9'

group :development, :test do
  gem 'rspec-rails', '~> 8.0'
  gem 'factory_bot_rails', '~> 6.5'
  gem 'faker', '~> 3.6'
  gem 'sqlite3', '~> 2.1'
  gem 'rswag-specs', '~> 2.13'
end

group :development do
  gem 'brakeman', require: false
  gem 'bundler-audit', require: false
  gem 'foreman', '~> 0.90', require: false
  gem 'capistrano', '~> 3.20'
  gem 'capistrano-passenger', '~> 0.2.1'
  gem 'capistrano-rails', '~> 1.7'
  gem 'bcrypt_pbkdf', '~> 1.1'
  gem 'ed25519', '~> 1.3'
  gem 'net-ssh', '~> 7.3', '>= 7.3.10'
  gem 'letter_opener', '~> 1.10'
  gem 'ruby-lsp', require: false
  gem 'ruby-lsp-rails', require: false
  gem 'rswag-api', '~> 2.13', require: false
  gem 'rswag-ui', '~> 2.13', require: false
end

group :test do
  gem 'allure-rspec', '~> 2.28'
  gem 'capybara', '~> 3.40'
  gem 'rake', '~> 13.0'
  gem 'selenium-webdriver', '~> 4.0'
end

group :staging, :production do
  gem 'letter_opener_web', '~> 3.0'
  gem 'passenger', '~> 6.2', '>= 6.2.2'
  gem 'pg', '~> 1.5'
  gem 'solid_cache'
  gem 'solid_queue'
end

gem "image_processing", "~> 2.0", ">= 2.0.3"
gem "mini_magick", "~> 5.0"
gem "prawn", "~> 2.5"

gem "phony", "~> 3.0"

gem "axe-core-rspec", "~> 4.13", group: :test
gem "axe-core-capybara", "~> 4.13", group: :test
