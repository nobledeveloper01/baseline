class CreateClauseControlLinks < ActiveRecord::Migration[8.1]
  # Clauses and Annex A controls are not two parallel programmes. Annex A
  # exists to serve clause 6.1.3: you determine the controls your risk
  # treatment needs, compare them against Annex A to check nothing was
  # missed, and record the result as the Statement of Applicability.
  #
  # Beyond that structural relationship, several clauses are discharged in
  # practice by specific controls — clause 7.2 (competence) by A.6.3
  # (training), clause 9.1 (monitoring) by A.8.15 and A.8.16.
  #
  # Modelling the link lets the system catch a contradiction it otherwise
  # cannot see: a clause claimed as established while the controls that
  # actually deliver it are unimplemented.
  def change
    create_table :clause_control_links do |t|
      t.references :clause, null: false, foreign_key: true
      t.references :control, null: false, foreign_key: true
      t.string :relation, null: false, default: "supports"
      t.text :note
      t.timestamps
    end

    add_index :clause_control_links, %i[clause_id control_id], unique: true
    add_check_constraint :clause_control_links,
      "relation IN ('satisfies','supports','evidences')",
      name: "clause_control_links_relation_valid"
  end
end
