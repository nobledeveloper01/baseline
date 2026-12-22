class AddApplicabilityToControlAdoptions < ActiveRecord::Migration[8.1]
  # The Statement of Applicability is the central ISO 27001 document: for
  # every Annex A control, whether it applies, why, and what you have done
  # about it. Excluding a control is allowed; excluding it without a recorded
  # justification is the single most common audit finding, so the schema
  # refuses that combination rather than leaving it to a form validation.
  def change
    add_column :control_adoptions, :applicable, :boolean,
               null: false, default: true
    add_column :control_adoptions, :justification, :text

    add_check_constraint :control_adoptions,
      "applicable OR (justification IS NOT NULL AND length(trim(justification)) > 0)",
      name: "excluded_controls_need_justification"
  end
end
