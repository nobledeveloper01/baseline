import { useQuery } from "@tanstack/react-query";
import { iso } from "../api/client";
import { Badge } from "../components/Badge";
import type { Gap } from "../api/types";

/**
 * The page that answers "are we ready, and if not, what do we do".
 *
 * Deliberately leads with a verdict in words rather than a percentage. An
 * organisation at 95% of Annex A with no internal audit is not 95% ready; it
 * is not ready. A number invites the reader to feel nearly done, which is
 * exactly the misreading this product exists to prevent.
 */
const SEVERITY_COLOUR: Record<Gap["severity"], string> = {
  blocker: "var(--danger)",
  contradiction: "var(--warn)",
  gap: "var(--text-faint)",
};

function GapRow({ gap }: { gap: Gap }) {
  return (
    <div
      style={{
        borderLeft: `3px solid ${SEVERITY_COLOUR[gap.severity]}`,
        padding: "10px 12px",
        marginBottom: 8,
        background: "var(--surface)",
        borderRadius: 4,
      }}
    >
      <div style={{ display: "flex", gap: 8, alignItems: "baseline" }}>
        <strong style={{ fontSize: "var(--t-sm)" }}>{gap.reference}</strong>
        <span style={{ fontSize: "var(--t-sm)", color: "var(--text)" }}>
          {gap.title}
        </span>
        <span
          style={{
            marginLeft: "auto",
            fontSize: "var(--t-xs)",
            color: "var(--muted)",
            letterSpacing: "0.04em",
          }}
        >
          <Badge value={gap.status} />
        </span>
      </div>
      {gap.why && (
        <p style={{ margin: "6px 0 0", fontSize: "var(--t-xs)", color: "var(--muted)" }}>
          {gap.why}
        </p>
      )}
      {gap.action && (
        <p style={{ margin: "6px 0 0", fontSize: "var(--t-xs)" }}>
          <span style={{ color: "var(--muted)" }}>Next: </span>
          {gap.action}
        </p>
      )}
    </div>
  );
}

export function Readiness() {
  const { data, isLoading, error } = useQuery({
    queryKey: ["iso-readiness"],
    queryFn: iso.readiness,
  });

  if (isLoading) return <p>Assessing…</p>;
  if (error) return <p role="alert">Could not load the readiness assessment.</p>;
  if (!data) return null;

  const ready = data.verdict === "no blocking gaps found";
  const summary = data.clause_summary;

  return (
    <div>
      <h1>Certification readiness</h1>

      <div
        style={{
          background: ready ? "var(--ok-bg)" : "var(--danger-bg)",
          border: `1px solid ${ready ? "var(--ok)" : "var(--danger)"}`,
          borderRadius: 6,
          padding: "14px 16px",
          marginBottom: 20,
        }}
      >
        <div style={{ fontSize: "var(--t-num)", fontWeight: 600 }}>
          {data.verdict}
        </div>
        <p style={{ margin: "6px 0 0", fontSize: "var(--t-xs)", color: "var(--muted)" }}>
          Assessed against the ISO/IEC 27001 management system clauses first and
          the Annex A controls second. A gap in a mandatory clause cannot be
          offset by control coverage.
        </p>
      </div>

      <section style={{ marginBottom: 24 }}>
        <h2>Management system</h2>
        <div style={{ display: "flex", gap: 12, flexWrap: "wrap" }}>
          {(["verified", "established", "in_progress", "not_started"] as const).map(
            (status) => (
              <div
                key={status}
                style={{
                  background: "var(--surface)",
                  borderRadius: 4,
                  padding: "8px 14px",
                  minWidth: 110,
                }}
              >
                <div style={{ fontSize: "var(--t-num)", fontWeight: 600 }}>
                  {summary[status] ?? 0}
                </div>
                <div style={{ fontSize: "var(--t-xs)", color: "var(--muted)" }}>
                  {status.replace("_", " ")}
                </div>
              </div>
            ),
          )}
        </div>
      </section>

      {data.next_actions.length > 0 && (
        <section style={{ marginBottom: 24 }}>
          <h2>Do these next</h2>
          <ol style={{ paddingLeft: 20, margin: 0 }}>
            {data.next_actions.map((action, i) => (
              <li key={i} style={{ fontSize: "var(--t-sm)", marginBottom: 6 }}>
                {action}
              </li>
            ))}
          </ol>
        </section>
      )}

      {data.blockers.length > 0 && (
        <section style={{ marginBottom: 24 }}>
          <h2>Blocking ({data.blockers.length})</h2>
          <p style={{ fontSize: "var(--t-xs)", color: "var(--muted)", marginTop: 0 }}>
            Mandatory requirements. Certification is not possible while any of
            these is unmet.
          </p>
          {data.blockers.map((g) => (
            <GapRow key={g.reference} gap={g} />
          ))}
        </section>
      )}

      {data.contradictions.length > 0 && (
        <section style={{ marginBottom: 24 }}>
          <h2>Contradictions ({data.contradictions.length})</h2>
          <p style={{ fontSize: "var(--t-xs)", color: "var(--muted)", marginTop: 0 }}>
            A clause recorded as established while the Annex A control that
            delivers it is not. These are not outstanding work — they are
            claims the evidence does not support, and an auditor who finds one
            stops trusting the rest of the self-assessment.
          </p>
          {data.contradictions.map((g, i) => (
            <GapRow key={`${g.reference}-${i}`} gap={g} />
          ))}
        </section>
      )}

      {data.control_gaps.length > 0 && (
        <section style={{ marginBottom: 24 }}>
          <h2>Implemented without evidence ({data.control_gaps.length})</h2>
          <p style={{ fontSize: "var(--t-xs)", color: "var(--muted)", marginTop: 0 }}>
            The work may well be done. An auditor will still ask to see it.
          </p>
          {data.control_gaps.map((g) => (
            <GapRow key={g.reference} gap={g} />
          ))}
        </section>
      )}

      {data.clause_gaps.length > 0 && (
        <section>
          <h2>Management system gaps ({data.clause_gaps.length})</h2>
          {data.clause_gaps.map((g) => (
            <GapRow key={g.reference} gap={g} />
          ))}
        </section>
      )}
    </div>
  );
}
