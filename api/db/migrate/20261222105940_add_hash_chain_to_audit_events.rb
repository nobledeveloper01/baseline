class AddHashChainToAuditEvents < ActiveRecord::Migration[8.1]
  def up
    add_column :audit_events, :sequence, :bigint
    add_column :audit_events, :row_hash, :string
    add_column :audit_events, :previous_hash, :string
    add_column :tenants, :audit_sequence, :bigint, null: false, default: 0

    # Chain the events that already exist, in the order they were written.
    # Without this the verifier would report every historical row as broken,
    # which would make it useless on the day it shipped.
    say_with_time "chaining existing audit events" do
      execute <<~SQL
        WITH ordered AS (
          SELECT id, tenant_id,
                 ROW_NUMBER() OVER (PARTITION BY tenant_id ORDER BY id) AS seq
          FROM audit_events
        )
        UPDATE audit_events SET sequence = ordered.seq
        FROM ordered WHERE audit_events.id = ordered.id
      SQL

      execute <<~SQL
        UPDATE tenants SET audit_sequence = COALESCE((
          SELECT MAX(sequence) FROM audit_events
          WHERE audit_events.tenant_id = tenants.id
        ), 0)
      SQL
    end

    change_column_null :audit_events, :sequence, false
    add_index :audit_events, %i[tenant_id sequence], unique: true
  end

  def down
    remove_index :audit_events, %i[tenant_id sequence]
    remove_column :audit_events, :sequence
    remove_column :audit_events, :row_hash
    remove_column :audit_events, :previous_hash
    remove_column :tenants, :audit_sequence
  end
end
