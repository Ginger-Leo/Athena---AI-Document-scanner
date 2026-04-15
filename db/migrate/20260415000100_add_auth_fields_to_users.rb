class AddAuthFieldsToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :email, :string
    add_column :users, :password_digest, :string

    change_column_null :users, :name, true

    add_index :users, :email, unique: true
  end
end
