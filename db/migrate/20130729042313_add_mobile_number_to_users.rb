class AddMobileNumberToUsers < ActiveRecord::Migration[4.2]
  def change
    add_column :users, :mobile_number, :string
  end
end
