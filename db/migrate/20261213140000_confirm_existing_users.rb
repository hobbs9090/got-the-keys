# Users become :confirmable so email-matched customer records only link to an
# account whose owner has proved the address. Everyone who registered before
# this change is treated as confirmed so nobody loses access to their history.
class ConfirmExistingUsers < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL.squish
      UPDATE users
      SET confirmed_at = COALESCE(created_at, CURRENT_TIMESTAMP)
      WHERE confirmed_at IS NULL
    SQL
  end

  def down
    # Irreversible in practice: we can't tell backfilled rows from genuine
    # confirmations, and un-confirming would hide customers' records.
  end
end
