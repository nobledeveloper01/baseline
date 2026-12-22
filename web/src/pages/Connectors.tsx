import { useQuery } from "@tanstack/react-query";
import { connectors } from "../api/client";
import type { ConnectorSummary } from "../api/types";

/**
 * Collection sources and whether they are still reporting.
 *
 * The reason this page exists: a source can die quietly — a token expires, a
 * permission is revoked — and the evidence it already produced sits there
 * unexpired, keeping the dashboard green while nobody is actually watching
 * the control. Here a source that has missed its window is shown as stale,
 * and the evidence it produced stops counting toward verifiable coverage.
 */
const HEALTH: Record<ConnectorSummary["health"], { label: string; colour: string }> = {
  healthy: { label: "reporting", colour: "var(--ok)" },
  stale: { label: "stopped reporting", colour: "var(--bad)" },
  never_run: { label: "never run", colour: "var(--warn)" },
  disabled: { label: "disabled", colour: "var(--text-faint)" },
};

export function Connectors() {
  const { data, isLoading, error } = useQuery({
    queryKey: ["connectors"],
    queryFn: connectors.list,
  });

  if (isLoading) return <p>Loading sources…</p>;
  if (error) return <p role="alert">Could not load the connectors.</p>;
  if (!data) return null;

  return (
    <div>
      <h1>Evidence sources</h1>
      <p style={{ color: "var(--muted)", fontSize: "var(--t-sm)", maxWidth: "76ch" }}>
        Automated evidence is only as trustworthy as the source still being
        alive. A source that has not completed a successful run inside its
        expected window is treated as stale, and everything it collected stops
        counting as verifiable — even where that evidence has not expired.
      </p>

      {data.stale_count > 0 && (
        <div
          style={{
            background: "var(--danger-bg)",
            border: "1px solid var(--bad)",
            borderRadius: 6,
            padding: "10px 14px",
            margin: "0 0 18px",
            fontSize: "var(--t-sm)",
          }}
        >
          {data.stale_count} source
          {data.stale_count === 1 ? " has" : "s have"} stopped reporting.
          Verifiable coverage is lower than evidenced coverage by exactly the
          controls they were backing.
        </div>
      )}

      {data.connectors.map((c) => {
        const health = HEALTH[c.health];
        return (
          <div
            key={c.id}
            style={{
              background: "var(--surface)",
              border: "1px solid var(--border)",
              borderLeft: `3px solid ${health.colour}`,
              borderRadius: 6,
              padding: "12px 14px",
              marginBottom: 10,
            }}
          >
            <div style={{ display: "flex", alignItems: "baseline", gap: 10 }}>
              <strong>{c.name}</strong>
              <span style={{ color: health.colour, fontSize: "var(--t-sm)" }}>
                {health.label}
              </span>
              <span
                style={{
                  marginLeft: "auto",
                  fontSize: "var(--t-xs)",
                  color: "var(--muted)",
                }}
              >
                {c.evidence_count} evidence record
                {c.evidence_count === 1 ? "" : "s"}
              </span>
            </div>

            <div
              style={{
                display: "flex",
                gap: 20,
                marginTop: 8,
                fontSize: "var(--t-xs)",
                color: "var(--muted)",
                flexWrap: "wrap",
              }}
            >
              <span>expects every {c.expected_interval_hours}h</span>
              <span>
                last success{" "}
                {c.hours_since_success === null
                  ? "never"
                  : `${c.hours_since_success}h ago`}
              </span>
              <span>{c.kind}</span>
            </div>

            {c.last_error && (
              <p
                style={{
                  margin: "8px 0 0",
                  fontSize: "var(--t-xs)",
                  color: "var(--bad)",
                  fontFamily: "ui-monospace, monospace",
                }}
              >
                {c.last_error}
              </p>
            )}

            {c.recent_runs.length > 0 && (
              <div style={{ marginTop: 8, display: "flex", gap: 4 }}>
                {c.recent_runs.map((r, i) => (
                  <span
                    key={i}
                    title={`${r.status}${r.error ? `: ${r.error}` : ""} — ${new Date(
                      r.started_at,
                    ).toLocaleString()}`}
                    style={{
                      width: 10,
                      height: 10,
                      borderRadius: 2,
                      background:
                        r.status === "succeeded" ? "var(--ok)" : "var(--bad)",
                    }}
                  />
                ))}
                <span
                  style={{
                    fontSize: "var(--t-xs)",
                    color: "var(--text-faint)",
                    marginLeft: 6,
                  }}
                >
                  recent runs
                </span>
              </div>
            )}
          </div>
        );
      })}
    </div>
  );
}
