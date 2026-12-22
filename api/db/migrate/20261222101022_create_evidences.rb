class CreateEvidences < ActiveRecord::Migration[8.1]
  def change
    create_table :evidences do |t|
      t.references :tenant, null: false, foreign_key: true
      t.references :control_adoption, null: false, foreign_key: true
      t.references :collected_by, foreign_key: { to_table: :users }
      t.string :title, null: false
      t.string :kind, null: false, default: "document"
      t.string :storage_key
      t.string :checksum
      t.date :collected_on, null: false
      t.date :expires_on
      t.timestamps
    end
    add_index :evidences, %i[tenant_id control_adoption_id]
    add_index :evidences, :expires_on
    add_check_constraint :evidences,
      "kind IN ('document','screenshot','log_export','attestation','scan_report')",
      name: "evidences_kind_valid"
    add_check_constraint :evidences,
      "expires_on IS NULL OR expires_on >= collected_on",
      name: "evidences_expiry_after_collection"
  end
end
