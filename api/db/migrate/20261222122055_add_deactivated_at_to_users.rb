class AddDeactivatedAtToUsers < ActiveRecord::Migration[8.1]
  # Access is withdrawn by deactivating, not by deleting.
  #
  # Audit events name the person who made each change, and a compliance
  # record whose actor has been erased is worth less than one that says
  # "A. Mensah, who no longer has access". Deleting the row would also break
  # ownership of any risk they held.
  def change
    add_column :users, :deactivated_at, :datetime
    add_index :users, %i[tenant_id deactivated_at]
  end
end
