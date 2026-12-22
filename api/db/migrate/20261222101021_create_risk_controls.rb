class CreateRiskControls < ActiveRecord::Migration[8.1]
  def change
    create_table :risk_controls do |t|
      t.references :risk, null: false, foreign_key: true
      t.references :control_adoption, null: false, foreign_key: true
      t.string :contribution, null: false, default: "mitigating"
      t.timestamps
    end
    add_index :risk_controls, %i[risk_id control_adoption_id], unique: true
    add_check_constraint :risk_controls,
      "contribution IN ('mitigating','detective','compensating')",
      name: "risk_controls_contribution_valid"
  end
end
