require "json"
require "time"
require "stringio"
require_relative "../lib/release_build_metadata"

# config valid only for current version of Capistrano
lock '3.20.0'

# Application config
set :application, 'got_the_keys'
set :repo_url, ENV.fetch('DEPLOY_REPO_URL', 'git@github.com:hobbs9090/got-the-keys.git')
set :branch, ENV.fetch('DEPLOY_BRANCH', 'main')
set :ssh_options, forward_agent: true

# SSHKit's debug log records every exported default_env value, which includes
# SECRET_KEY_BASE, DEVISE_SECRET_KEY and database/SMTP passwords. Never write
# that log to disk on CI runners.
set :format_options, log_file: (ENV["CI"] ? nil : "log/capistrano.log")

# Default branch is :main
# ask :branch, `git rev-parse --abbrev-ref HEAD`.chomp

# Default deploy_to directory is /var/www/my_app_name
# set :deploy_to, '/var/www/got_the_keys'

# Default value for :scm is :git
# set :scm, :git

# Default value for :format is :pretty
# set :format, :pretty

# Default value for :log_level is :debug
# set :log_level, :debug

# Default value for :pty is false
# set :pty, true

# Default value for :linked_files is []
# set :linked_files, fetch(:linked_files, []).push('config/database.yml', 'config/secrets.yml')

# Persist writable and generated paths across releases.
append :linked_dirs,
       'log',
       'tmp/pids',
       'tmp/cache',
       'tmp/sockets',
       'storage',
       'public/uploads',
       'vendor/bundle',
       'node_modules'

set :passenger_in_gemfile, true
set :passenger_restart_with_touch, true
set :bundle_without, %w[development test doc].join(' ')

# Default value for default_env is {}
# set :default_env, { path: "/opt/ruby/bin:$PATH" }

# Default value for keep_releases is 5
set :keep_releases, 3

namespace :deploy do
  desc "Reset and reseed the database when the stage requires it"
  task :reset_if_configured do
    invoke "deploy:reset" if fetch(:reset_db_on_deploy, false)
  end

  desc "Copies uploads stranded inside earlier release directories into shared/public/uploads"
  task :rescue_release_uploads do
    on roles(:app) do
      shared_uploads = shared_path.join("public", "uploads")
      marker = shared_uploads.join(".release_uploads_rescued")
      next if test("[ -f #{marker} ]")

      execute :mkdir, "-p", shared_uploads

      # Before public/uploads was a linked dir, each release kept its own
      # uploads. Copy newest release first with no-clobber, so the newest copy
      # of each file wins. Runs once; the marker stops later deploys from
      # resurrecting files deleted after the switch.
      release_dirs = capture(:ls, "-1t", releases_path).split
      release_dirs.each do |release|
        release_uploads = releases_path.join(release, "public", "uploads")
        next unless test("[ -d #{release_uploads} ] && [ ! -L #{release_uploads} ]")

        execute :cp, "-an", "#{release_uploads}/.", "#{shared_uploads}/"
      end

      execute :touch, marker
    end
  end

  desc "Signals the Solid Queue worker to restart on the new release"
  task :restart_jobs do
    on roles(:app) do
      # The worker runs as a systemd user service owned by the app user, with a
      # path unit watching this file (see docs/DEPLOYMENT_OPERATIONS.md). The
      # deploy SSH user can't manage another user's services, so it signals by
      # touching the trigger instead.
      trigger = shared_path.join("tmp", "restart-jobs.txt")
      if test("[ -w #{trigger} ]")
        execute :touch, trigger
      else
        warn "Solid Queue restart trigger #{trigger} is missing or not writable; background jobs keep running the previous release."
      end
    end
  end

  desc "Writes deploy build metadata for runtime diagnostics"
  task :write_build_metadata do
    on roles(:app) do
      build_info_path = shared_path.join("storage", "build_info.json")
      execute :mkdir, "-p", shared_path.join("storage")
      previous_metadata = begin
        test("[ -f #{build_info_path} ]") ? JSON.parse(capture(:cat, build_info_path)) : {}
      rescue JSON::ParserError
        {}
      end
      build_metadata = ReleaseBuildMetadata.payload(
        previous_metadata: previous_metadata,
        current_revision: fetch(:current_revision),
        requested_build_sha: ENV["APP_BUILD_SHA"],
        requested_build_number: ENV["APP_BUILD_NUMBER"],
        deployed_at: Time.now.utc.iso8601
      )

      upload! StringIO.new(JSON.pretty_generate(build_metadata)), build_info_path
    end
  end

  after :restart, :clear_cache do
    on roles(:web), in: :groups, limit: 3, wait: 10 do
      # Here we can do anything such as:
      # within release_path do
      #   execute :rake, 'cache:clear'
      # end
    end
  end

end

before "deploy:symlink:linked_dirs", "deploy:rescue_release_uploads"
after "deploy:published", "deploy:reset_if_configured"
before "passenger:restart", "deploy:write_build_metadata"
after "deploy:finished", "deploy:restart_jobs"
