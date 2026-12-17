class AddPropertiesCountToUsers < ActiveRecord::Migration[4.2]
  def change
    add_column :users, :properties_count, :integer
  end
end
