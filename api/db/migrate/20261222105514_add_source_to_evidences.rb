class AddSourceToEvidences < ActiveRecord::Migration[8.1]
  def change
    add_column :evidences, :source, :string, null: false, default: "manual"
    add_reference :evidences, :connector, foreign_key: true, null: true
    add_column :evidences, :last_verified_at, :datetime

    add_check_constraint :evidences, "source IN ('manual','automated')",
      name: "evidences_source_valid"
    # Automated evidence must name the connector that produced it, or there is
    # no way to tell whether its source is still alive.
    add_check_constraint :evidences,
      "source = 'manual' OR connector_id IS NOT NULL",
      name: "evidences_automated_has_connector"
  end
end
