class CreateControlAdoptions < ActiveRecord::Migration[8.1]
  def change
    create_table :control_adoptions do |t|
      t.references :tenant, null: false, foreign_key: true
      t.references :control, null: false, foreign_key: true
      t.references :owner, foreign_key: { to_table: :users }
      t.string :status, null: false, default: "not_implemented"
      t.text :implementation_note
      t.date :last_reviewed_on
      t.integer :review_interval_days, null: false, default: 365
      t.timestamps
    end
    add_index :control_adoptions, %i[tenant_id control_id], unique: true
    add_index :control_adoptions, %i[tenant_id status]
    add_check_constraint :control_adoptions,
      "status IN ('not_implemented','partial','implemented','not_applicable')",
      name: "control_adoptions_status_valid"
  end
end
