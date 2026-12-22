class CreateFrameworks < ActiveRecord::Migration[8.1]
  def change
    create_table :frameworks do |t|
      t.string :code, null: false
      t.string :name, null: false
      t.string :version, null: false
      t.string :authority
      t.text :description
      t.timestamps
    end
    add_index :frameworks, %i[code version], unique: true
  end
end
