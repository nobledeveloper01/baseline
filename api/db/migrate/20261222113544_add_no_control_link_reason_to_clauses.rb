class AddNoControlLinkReasonToClauses < ActiveRecord::Migration[8.1]
  # Some clauses are met entirely by management activity and have no Annex A
  # control behind them: there is no control for "provide resources" or for
  # "continually improve".
  #
  # Without recording that, an unlinked clause is ambiguous — a reader cannot
  # tell a deliberate absence from an omission, and neither can a completeness
  # check. Stating the reason turns "no link" from missing data into an
  # assertion somebody made.
  def change
    add_column :clauses, :no_control_link_reason, :text
  end
end
