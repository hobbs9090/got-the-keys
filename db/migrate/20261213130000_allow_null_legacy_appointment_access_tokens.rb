# Manage links are now stateless signed tokens (see Appointment#manage_token).
# The digest columns only back links emailed before the switch, so new
# appointments leave them empty.
class AllowNullLegacyAppointmentAccessTokens < ActiveRecord::Migration[8.1]
  def change
    change_column_null :appointments, :access_token_digest, true
    change_column_null :appointments, :access_token_expires_at, true
  end
end
