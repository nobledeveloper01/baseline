class CreateInstallations < ActiveRecord::Migration[8.1]
  def change
    # One row, for the deployment as a whole. Deliberately not tenant-scoped:
    # a licence covers the installation, and every tenant inside it.
    create_table :installations do |t|
      # Identifies this deployment when it checks in, without naming the
      # customer's host or anything else about their network.
      t.string :instance_id, null: false
      t.text :licence_key
      t.datetime :licence_entered_at

      # What the vendor last told us. Kept separately from the key's own
      # claims so a revocation cannot be undone by re-pasting the same key.
      t.datetime :revoked_at
      t.string :revocation_reason
      t.datetime :last_heartbeat_at
      t.string :last_heartbeat_status
      t.string :last_heartbeat_detail

      t.timestamps
    end

    add_index :installations, :instance_id, unique: true
  end
end
