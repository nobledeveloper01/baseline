class AddAttestationToEvidences < ActiveRecord::Migration[8.1]
  # The facts an assessor needs in order to judge a piece of evidence.
  # Held as columns rather than free text because they are checked, not read.
  def change
    add_column :evidences, :approved_by, :string
    add_column :evidences, :approved_on, :date
    add_column :evidences, :period_start, :date
    add_column :evidences, :period_end, :date
    add_column :evidences, :population_size, :integer
    add_column :evidences, :sample_size, :integer
    add_column :evidences, :source_system, :string

    add_check_constraint :evidences,
      "period_start IS NULL OR period_end IS NULL OR period_start <= period_end",
      name: "evidences_period_ordered"
    add_check_constraint :evidences,
      "sample_size IS NULL OR population_size IS NULL OR sample_size <= population_size",
      name: "evidences_sample_within_population"
  end
end
