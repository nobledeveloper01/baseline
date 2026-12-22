class CreateClauseAdoptions < ActiveRecord::Migration[8.1]
  def change
    create_table :clause_adoptions do |t|
      t.references :tenant, null: false, foreign_key: true
      t.references :clause, null: false, foreign_key: true
      t.references :owner, foreign_key: { to_table: :users }
      t.string :status, null: false, default: "not_started"
      t.text :notes
      t.date :last_reviewed_on
      t.timestamps
    end
    add_index :clause_adoptions, %i[tenant_id clause_id], unique: true
    add_check_constraint :clause_adoptions,
      "status IN ('not_started','in_progress','established','verified')",
      name: "clause_adoptions_status_valid"
  end
end
