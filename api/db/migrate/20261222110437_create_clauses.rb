class CreateClauses < ActiveRecord::Migration[8.1]
  # ISO/IEC 27001 has two halves, and most tools only model one of them.
  #
  # Annex A is the control catalogue — the 93 things you might do. Clauses 4
  # to 10 are the management system requirements, and they are the part you
  # are actually certified against. An organisation can implement every
  # control in Annex A and still fail certification because it never defined
  # its scope, ran an internal audit, or held a management review.
  #
  # Clause text itself is copyrighted by ISO and is not reproduced here.
  # Titles and numbering are factual; all guidance is original.
  def change
    create_table :clauses do |t|
      t.string :code, null: false            # "6.1.2"
      t.string :parent_code                  # "6.1"
      t.string :title, null: false
      t.integer :depth, null: false, default: 1
      t.integer :position, null: false, default: 0
      t.boolean :certifiable, null: false, default: true
      t.jsonb :guidance, null: false, default: {}
      t.timestamps
    end
    add_index :clauses, :code, unique: true
    add_index :clauses, :parent_code
  end
end
