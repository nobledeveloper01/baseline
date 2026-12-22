class AddRiskCounterToTenants < ActiveRecord::Migration[8.1]
  # A monotonic per-tenant counter. Deriving the next risk reference from
  # MAX(reference) over existing rows looks correct until the highest risk is
  # deleted, at which point the next one reuses that number. References appear
  # in board papers and audit findings, so a reused one makes a written record
  # ambiguous. The counter only ever moves up.
  def up
    add_column :tenants, :risk_counter, :bigint, null: false, default: 0

    # Backfill from the references already issued. Without this, adding the
    # column to a database that holds risks leaves every counter at zero and
    # the next risk created collides with R-0001.
    execute <<~SQL
      UPDATE tenants SET risk_counter = COALESCE((
        SELECT MAX(CAST(SUBSTRING(reference FROM 3) AS INTEGER))
        FROM risks
        WHERE risks.tenant_id = tenants.id
          AND reference ~ '^R-[0-9]+$'
      ), 0)
    SQL
  end

  def down
    remove_column :tenants, :risk_counter
  end
end
