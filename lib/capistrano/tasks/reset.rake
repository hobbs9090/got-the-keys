namespace :deploy do
  desc 'Rebuilds staging database (purge + schema load) and reloads seed data'
  task :reset => [:set_rails_env] do
    on primary fetch(:migration_role) do
      within release_path do
        with rails_env: fetch(:rails_env) do
          execute :rake, "db:terminate_connections"
          # Purge + schema load + seed rebuilds staging from scratch. Note that on
          # PostgreSQL `db:purge` is implemented as drop + create, so the deploy
          # DB role still needs permission to drop and create the staging
          # database (CREATEDB, and ownership of the database).
          execute :rake, "db:purge"
          execute :rake, "db:schema:load"
          execute :rake, "db:seed"
        end
      end
    end
  end
end