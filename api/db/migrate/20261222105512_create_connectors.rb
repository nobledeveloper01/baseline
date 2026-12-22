class CreateConnectors < ActiveRecord::Migration[8.1]
  def change
    create_table :connectors do |t|
      t.references :tenant, null: false, foreign_key: true
      t.string :name, null: false
      t.string :kind, null: false
      t.jsonb :config, null: false, default: {}
      # How often this source is expected to report. Evidence it produced is
      # treated as unverifiable once a successful run is older than this.
      t.integer :expected_interval_hours, null: false, default: 24
      t.boolean :enabled, null: false, default: true
      t.datetime :last_success_at
      t.datetime :last_attempt_at
      t.string :last_error
      t.timestamps
    end
    add_index :connectors, %i[tenant_id name], unique: true
    add_check_constraint :connectors,
      "kind IN ('github_branch_protection','github_org_security','manual_upload')",
      name: "connectors_kind_valid"
    add_check_constraint :connectors,
      "expected_interval_hours BETWEEN 1 AND 8760",
      name: "connectors_interval_range"
  end
end
