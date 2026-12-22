class CreateCollectionRuns < ActiveRecord::Migration[8.1]
  # Every attempt is recorded, including the failures. A product that only
  # stores successful collections cannot distinguish "nothing to report" from
  # "we have not been able to look since the 3rd".
  def change
    create_table :collection_runs do |t|
      t.references :tenant, null: false, foreign_key: true
      t.references :connector, null: false, foreign_key: true
      t.string :status, null: false
      t.datetime :started_at, null: false
      t.datetime :finished_at
      t.integer :evidence_touched, null: false, default: 0
      t.string :error_class
      t.text :error_message
      t.timestamps
    end
    add_index :collection_runs, %i[connector_id started_at]
    add_check_constraint :collection_runs,
      "status IN ('running','succeeded','failed','unconfigured')",
      name: "collection_runs_status_valid"
  end
end
