# Admins never used Devise :validatable, so nothing stopped two admin rows
# sharing an email (sign-in would then pick one arbitrarily). Devise already
# downcases/strips email on save, so a plain unique index is enough and stays
# portable between SQLite (dev/test) and PostgreSQL (staging/production).
class AddUniqueIndexToAdminEmails < ActiveRecord::Migration[8.1]
  def up
    execute "UPDATE admins SET email = LOWER(TRIM(email)) WHERE email IS NOT NULL"

    blank_count = select_value("SELECT COUNT(*) FROM admins WHERE email IS NULL OR email = ''").to_i
    if blank_count.positive?
      raise ActiveRecord::MigrationError, "#{blank_count} admin row(s) have no email; fix them before adding the unique index."
    end

    duplicates = select_values("SELECT email FROM admins GROUP BY email HAVING COUNT(*) > 1")
    if duplicates.any?
      raise ActiveRecord::MigrationError, "Duplicate admin emails must be resolved before adding the unique index: #{duplicates.join(', ')}"
    end

    change_column_null :admins, :email, false
    add_index :admins, :email, unique: true
  end

  def down
    remove_index :admins, :email
    change_column_null :admins, :email, true
  end
end
