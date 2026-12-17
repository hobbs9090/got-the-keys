class AddLanguageToAdmins < ActiveRecord::Migration[4.2]
  def change
    add_column :admins, :language, :string
  end
end
