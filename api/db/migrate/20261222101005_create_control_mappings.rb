class CreateControlMappings < ActiveRecord::Migration[8.1]
  def change
    create_table :control_mappings do |t|
      t.references :source_control, null: false,
        foreign_key: { to_table: :controls }
      t.references :target_control, null: false,
        foreign_key: { to_table: :controls }
      t.string :relation, null: false, default: "equivalent"
      t.text :note
      t.timestamps
    end
    add_index :control_mappings, %i[source_control_id target_control_id],
      unique: true, name: "idx_control_mappings_pair"
    add_check_constraint :control_mappings,
      "relation IN ('equivalent','partial','superset','subset')",
      name: "control_mappings_relation_valid"
    add_check_constraint :control_mappings,
      "source_control_id <> target_control_id",
      name: "control_mappings_not_self"
  end
end
