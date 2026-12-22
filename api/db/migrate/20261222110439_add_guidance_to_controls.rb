class AddGuidanceToControls < ActiveRecord::Migration[8.1]
  def change
    # Annex A's four themes in the 2022 revision.
    add_column :controls, :theme, :string
    # Written here, not quoted from the standard.
    add_column :controls, :purpose, :text
    # { what_it_means:, steps: [], evidence_examples: [], pitfalls: [] }
    add_column :controls, :guidance, :jsonb, null: false, default: {}

    add_index :controls, :theme
  end
end
