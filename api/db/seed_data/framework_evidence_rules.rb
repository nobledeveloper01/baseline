# What each framework asks of the SAME artefact. This is the part that would
# be wrong to flatten: SOC 2 and ISO 27001 do not want the same thing from a
# access-control configuration export.
#
# SOC 2 Type II tests whether a control OPERATED THROUGHOUT a period. A
# configuration export proving the control was correct on one afternoon
# satisfies ISO and fails SOC 2, so period coverage and sampling are forced on
# every artefact type that can carry them.
#
# ISO 27001 certifies a management system at a point in time, with surveillance
# afterwards; the archetype defaults already match it.
#
# CIS Controls v8 is a technical implementation benchmark. What matters is that
# the configuration is current and reproducible from a named system, so
# validity windows are shortened rather than lengthened.
#
# NIST CSF 2.0 describes outcomes rather than prescribing artefacts, so it
# takes the defaults and adds nothing.
FRAMEWORK_RULES = {
  "SOC2" => {
    force: { requires_period: true, requires_sample: true },
    # Exempt types where a period or a population is meaningless: a signed
    # agreement is not sampled, and a policy does not cover a date range.
    except: %w[approved_policy procedure_document signed_agreement
               disposal_certificate third_party_report],
    note: "SOC 2 Type II: this artefact must show the control operating " \
          "throughout the period, not on a single day.",
    extra_rejections: [
      "Point-in-time evidence offered for a period the report covers",
      "Sample drawn entirely from the final month, which shows the control " \
      "was fixed before the audit rather than operating all year"
    ]
  },
  "CISV8" => {
    force: { requires_source_system: true },
    except: %w[approved_policy signed_agreement],
    shorten_validity_to: 90,
    note: "CIS v8 is an implementation benchmark: the evidence must be " \
          "current and reproducible from the live system.",
    extra_rejections: [
      "Evidence that the process exists, where the benchmark asks whether " \
      "the configuration is actually in place"
    ]
  },
  "NISTCSF" => {
    note: "NIST CSF 2.0 describes an outcome. The evidence must show the " \
          "outcome achieved, not only that an activity was performed.",
    extra_rejections: [
      "Activity evidence offered where the subcategory asks for an outcome"
    ]
  },
  "ISO27001" => {}
}.freeze
