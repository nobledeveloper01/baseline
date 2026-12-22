class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.references :tenant, null: false, foreign_key: true
      t.string :email, null: false
      t.string :name, null: false
      t.string :password_digest, null: false
      t.string :role, null: false, default: "contributor"
      t.datetime :last_seen_at
      t.timestamps
    end
    # Email is unique per tenant, not globally: the same consultant may hold
    # accounts in two client organisations under one address.
    add_index :users, %i[tenant_id email], unique: true
    add_check_constraint :users,
      "role IN ('admin','contributor','auditor')", name: "users_role_valid"
  end
end
