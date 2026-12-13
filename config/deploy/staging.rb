version_env = {
  "APP_VERSION" => ENV["APP_VERSION"],
  "APP_BUILD_SHA" => ENV["APP_BUILD_SHA"],
  "APP_BUILD_NUMBER" => ENV["APP_BUILD_NUMBER"]
}.reject { |_key, value| value.nil? || value.empty? }

runtime_env = {
  "SECRET_KEY_BASE" => ENV["SECRET_KEY_BASE"],
  "DEVISE_SECRET_KEY" => ENV["DEVISE_SECRET_KEY"],
  "DATABASE_URL" => ENV["DATABASE_URL"],
  "DATABASE_NAME" => ENV.fetch("DATABASE_NAME", "gotthekeys_staging"),
  "DATABASE_HOST" => ENV["DATABASE_HOST"],
  "DATABASE_PORT" => ENV["DATABASE_PORT"],
  "DATABASE_USERNAME" => ENV["DATABASE_USERNAME"],
  "DATABASE_PASSWORD" => ENV["DATABASE_PASSWORD"],
  "SMTP_ADDRESS" => ENV["SMTP_ADDRESS"],
  "SMTP_PORT" => ENV["SMTP_PORT"],
  "SMTP_DOMAIN" => ENV["SMTP_DOMAIN"],
  "SMTP_USERNAME" => ENV["SMTP_USERNAME"],
  "SMTP_PASSWORD" => ENV["SMTP_PASSWORD"],
  "SMTP_AUTHENTICATION" => ENV["SMTP_AUTHENTICATION"],
  "SMTP_STARTTLS_AUTO" => ENV["SMTP_STARTTLS_AUTO"],
  "SENTRY_DSN" => ENV["SENTRY_DSN"],
  "SENTRY_ENVIRONMENT" => ENV["SENTRY_ENVIRONMENT"],
  "SENTRY_RELEASE" => ENV["SENTRY_RELEASE"],
  "SENTRY_TRACES_SAMPLE_RATE" => ENV["SENTRY_TRACES_SAMPLE_RATE"]
}.reject { |_key, value| value.nil? || value.empty? }

# Rails 8.1 lets SECRET_KEY_BASE_DUMMY win over a real SECRET_KEY_BASE, which
# would make migrations and seeds derive Active Record encryption, signed-id and
# Devise keys from a throwaway per-release secret. Only fall back to the dummy
# when no real secret is supplied (staging, until STAGING_SECRET_KEY_BASE is set).
secret_key_env = runtime_env.key?("SECRET_KEY_BASE") ? {} : { "SECRET_KEY_BASE_DUMMY" => "1" }

server ENV.fetch("DEPLOY_HOST"),
       user: ENV.fetch("DEPLOY_USER", ENV.fetch("USER", "deploy")),
       roles: %w[app db web]

set :deploy_to, ENV.fetch("DEPLOY_TO")
set :rails_env, "staging"
set :reset_db_on_deploy, true
set :bundle_without, %w[development test doc production].join(' ')
set :default_env, {
  "PATH" => "$HOME/.local/bin:$HOME/.rbenv/bin:$HOME/.rbenv/shims:/usr/local/bin:/usr/bin:/bin",
  "APP_HOST" => ENV.fetch("APP_HOST"),
  "APP_DEPLOY_TARGET" => ENV.fetch("APP_DEPLOY_TARGET", "staging host"),
  "RAILS_SERVE_STATIC_FILES" => "1"
}.merge(version_env).merge(secret_key_env).merge(runtime_env)
