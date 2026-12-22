import type { ControlAdoption, EvidenceSpec } from "../api/types";

/**
 * What to actually do about a control.
 *
 * A compliance tool that reports a control as not implemented and stops there
 * has told the organisation it is failing without telling it anything useful.
 * The three sections answer the three questions that follow: what is this
 * for, what do I do, and what will the auditor ask to see. Pitfalls are
 * included because most of these controls fail in a predictable way.
 */
export function Guidance({ adoption }: { adoption: ControlAdoption }) {
  const { purpose, guidance } = adoption.control;
  const hasAny =
    purpose ||
    guidance.steps.length > 0 ||
    guidance.evidence_examples.length > 0 ||
    guidance.pitfalls.length > 0;

  const specs = adoption.control.evidence_specs;

  // Guidance and evidence specifications are independent. Every framework
  // carries specifications, but only ISO 27001 is annotated with
  // implementation guidance, so an early return on missing guidance would
  // hide the specification for every SOC 2, NIST and CIS control.
  if (!hasAny && specs.length === 0) {
    return (
      <p style={{ margin: 0, fontSize: "var(--t-sm)", color: "var(--muted)" }}>
        Nothing is written for this control yet — neither implementation
        guidance nor an evidence specification.
      </p>
    );
  }

  return (
    <div style={{ maxWidth: "80ch" }}>
      {!hasAny && (
        <p style={{ margin: "0 0 12px", fontSize: "var(--t-sm)",
                    color: "var(--muted)" }}>
          No implementation guidance is written for this control: the ISO 27001
          catalogue is annotated, the other frameworks are imported as code and
          title only. The evidence specification below still applies.
        </p>
      )}
      {purpose && (
        <p style={{ margin: "0 0 12px", fontSize: "var(--t-sm)" }}>{purpose}</p>
      )}

      {!adoption.applicable && adoption.justification && (
        <div
          style={{
            background: "var(--surface)",
            borderLeft: "2px solid var(--text-faint)",
            padding: "8px 10px",
            marginBottom: 12,
            fontSize: "var(--t-sm)",
          }}
        >
          <strong style={{ fontSize: "var(--t-xs)", color: "var(--muted)" }}>
            Excluded from scope.{" "}
          </strong>
          {adoption.justification}
        </div>
      )}

      <Section title="What to do" items={guidance.steps} ordered />
      <Section
        title="Evidence an auditor will expect"
        items={guidance.evidence_examples}
      />
      <Section
        title="Where this usually goes wrong"
        items={guidance.pitfalls}
        tone="var(--warn)"
      />

      {specs.map((spec) => (
        <EvidenceSpecCard key={spec.artefact_type} spec={spec} />
      ))}
    </div>
  );
}

/**
 * What evidence for this control has to BE — not an example of it.
 *
 * The difference matters. "Backup configuration and schedule" is an example;
 * it does not tell you the artefact needs a named source system, that it goes
 * stale after a year, or that assessors reject it when only the successful
 * tests are included. Those are the things that get evidence rejected, so
 * they are stated before collection rather than discovered after.
 */
function EvidenceSpecCard({ spec }: { spec: EvidenceSpec }) {
  const requirements = [
    spec.requires.approval && "a named approver and approval date",
    spec.requires.period && "the period it covers",
    spec.requires.sample && "the population it was drawn from, and the sample size",
    spec.requires.source_system && "the system it came from",
  ].filter(Boolean) as string[];

  return (
    <div
      style={{
        border: "1px solid var(--border)",
        borderRadius: 6,
        padding: "10px 12px",
        marginTop: 14,
        background: "var(--surface)",
      }}
    >
      <div style={{ display: "flex", gap: 8, alignItems: "baseline" }}>
        <strong style={{ fontSize: "var(--t-sm)" }}>
          {spec.artefact_type.replace(/_/g, " ")}
        </strong>
        <span style={{ fontSize: "var(--t-xs)", color: "var(--muted)" }}>
          current for {spec.validity_days} days
        </span>
      </div>
      <p style={{ margin: "4px 0 10px", fontSize: "var(--t-sm)" }}>
        {spec.summary}
      </p>

      {requirements.length > 0 && (
        <p style={{ margin: "0 0 10px", fontSize: "var(--t-xs)", color: "var(--muted)" }}>
          Must record {requirements.join("; ")}. These are checked
          automatically when the evidence is attached.
        </p>
      )}

      <Section title="The artefact must show" items={spec.must_show} />
      <Section
        title="Why this gets rejected"
        items={spec.rejection_reasons}
        tone="var(--bad)"
      />
    </div>
  );
}

function Section({
  title,
  items,
  ordered = false,
  tone,
}: {
  title: string;
  items: string[];
  ordered?: boolean;
  tone?: string;
}) {
  if (items.length === 0) return null;
  const List = ordered ? "ol" : "ul";

  return (
    <div style={{ marginBottom: 12 }}>
      <h4
        style={{
          margin: "0 0 4px",
          fontSize: "var(--t-xs)",
          textTransform: "uppercase",
          letterSpacing: "0.05em",
          color: tone ?? "var(--muted)",
        }}
      >
        {title}
      </h4>
      <List style={{ margin: 0, paddingLeft: 18 }}>
        {items.map((item, i) => (
          <li
            key={i}
            style={{
              fontSize: "var(--t-sm)",
              marginBottom: 3,
              color: tone ? "var(--text-dim)" : undefined,
            }}
          >
            {item}
          </li>
        ))}
      </List>
    </div>
  );
}
