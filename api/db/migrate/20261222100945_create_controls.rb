class CreateControls < ActiveRecord::Migration[8.1]
  def change
    create_table :controls do |t|
      t.references :framework, null: false, foreign_key: true
      t.string :code, null: false
      t.string :title, null: false
      t.text :description
      t.string :category
      t.timestamps
    end
    add_index :controls, %i[framework_id code], unique: true
    add_index :controls, :category
  end
end
