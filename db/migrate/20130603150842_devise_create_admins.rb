class DeviseCreateAdmins < ActiveRecord::Migration[4.2]
  def change
    create_table :admins do |t|
      t.string :email
      t.string :encrypted_password

      t.timestamps
    end
  end
end
