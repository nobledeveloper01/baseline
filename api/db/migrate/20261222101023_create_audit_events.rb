class CreateAuditEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :audit_events do |t|
      t.references :tenant, null: false, foreign_key: true
      t.references :actor, foreign_key: { to_table: :users }
      t.string :action, null: false
      t.string :subject_type, null: false
      t.bigint :subject_id, null: false
      t.jsonb :changeset, null: false, default: {}
      t.datetime :occurred_at, null: false
    end
    add_index :audit_events, %i[tenant_id occurred_at]
    add_index :audit_events, %i[subject_type subject_id]
    add_index :audit_events, :changeset, using: :gin
  end
end
