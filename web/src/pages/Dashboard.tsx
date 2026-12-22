import { useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { api } from "../api/client";
import { Badge } from "../components/Badge";
import type { RiskBand } from "../api/types";

const BANDS: RiskBand[] = ["low", "moderate", "high", "critical"];

export function Dashboard() {
  const { data, isLoading, error } = useQuery({
    queryKey: ["dashboard"],
    queryFn: api.dashboard,
  });

  if (isLoading) return <div className="state">Loading…</div>;
  if (error) return <div className="state">Could not load the dashboard.</div>;
  if (!data) return null;

  const { coverage, risk_bands } = data;
  const gap = +(coverage.implemented_pct - coverage.evidenced_pct).toFixed(1);

  return (
    <>
      <div className="pagehead">
        <div>
          <h1>{data.tenant.name}</h1>
          <p>Control coverage and open risk</p>
        </div>
      </div>

      {/* Three numbers, each lower than the last. This is the argument. */}
      <div className="coverage" style={{ marginBottom: 10 }}>
        <div>
          <h3>Implemented</h3>
          <div className="stat">
            <div className="n">{coverage.implemented_pct}%</div>
            <div className="sub">
              {coverage.implemented} of {coverage.in_scope} controls in scope
            </div>
          </div>
          <div className="bar"><i style={{ width: `${coverage.implemented_pct}%` }} /></div>
        </div>
        <div>
          <h3>Evidenced</h3>
          <div className="stat">
            <div className="n">{coverage.evidenced_pct}%</div>
            <div className="sub">
              {coverage.evidenced} with unexpired evidence attached
            </div>
          </div>
          <div className={`bar ${coverage.evidenced_pct >= 80 ? "ok" : "warn"}`}>
            <i style={{ width: `${coverage.evidenced_pct}%` }} />
          </div>
        </div>
        <div>
          <h3>Verifiable</h3>
          <div className="stat">
            <div className="n">{coverage.verifiable_pct}%</div>
            <div className="sub">
              {coverage.verifiable} whose source is still reporting
            </div>
          </div>
          <div className={`bar ${coverage.verifiable_pct >= 80 ? "ok" : "warn"}`}>
            <i style={{ width: `${coverage.verifiable_pct}%` }} />
          </div>
        </div>
        <div className="gap">
          {gap > 0 ? (
            <>
              <strong>{gap} percentage points</strong> of the implemented figure
              cannot currently be evidenced. An assessor will work from the
              lower number.
            </>
          ) : (
            <>Every implemented control has unexpired evidence attached.</>
          )}
        </div>
      </div>

      <div className="grid cols-4" style={{ marginBottom: 10 }}>
        <div className="card stat">
          <h3>Above appetite</h3>
          <div className="n">{data.risks_above_appetite}</div>
          <div className="sub">open risks scoring over 9</div>
        </div>
        <div className="card stat">
          <h3>Reviews overdue</h3>
          <div className="n">{data.reviews_overdue}</div>
          <div className="sub">controls past their review interval</div>
        </div>
        <div className="card stat">
          <h3>Evidence expiring</h3>
          <div className="n">{data.evidence_expiring_30d}</div>
          <div className="sub">lapses within 30 days</div>
        </div>
        <div className="card stat">
          <h3>Unevidenced</h3>
          <div className="n">{coverage.unevidenced_controls.length}</div>
          <div className="sub">implemented, nothing attached</div>
        </div>
      </div>

      <div className="grid cols-2">
        <div className="card">
          <h3>Open risk by band</h3>
          <table>
            <tbody>
              {BANDS.map((band) => (
                <tr key={band}>
                  <td><Badge value={band} /></td>
                  <td className="num">{risk_bands[band] ?? 0}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>

        <div className="card">
          <h3>Recent activity</h3>
          {data.recent_activity.length === 0 ? (
            <p className="muted">Nothing recorded yet.</p>
          ) : (
            <table>
              <tbody>
                {data.recent_activity.map((e, i) => (
                  <tr key={i}>
                    <td className="mono">{e.action}</td>
                    <td className="muted">{e.actor ?? "system"}</td>
                    <td className="muted num">
                      {new Date(e.at).toLocaleDateString()}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      </div>

      {coverage.unverifiable_controls.length > 0 && (
        <div className="card" style={{ marginBottom: 10 }}>
          <h3>Evidenced, but the source stopped reporting</h3>
          <p className="muted" style={{ fontSize: "var(--t-sm)", marginTop: 0 }}>
            This evidence has not expired. The system that produced it has
            stopped answering, so it says nothing about today.
          </p>
          <ul style={{ margin: 0, paddingLeft: 18 }}>
            {coverage.unverifiable_controls.map((u) => (
              <li key={u.control} style={{ fontSize: "var(--t-sm)", marginBottom: 3 }}>
                <span className="mono">{u.control}</span>
                <span className="muted"> — {u.reason.join(", ")}</span>
              </li>
            ))}
          </ul>
        </div>
      )}

      {coverage.unevidenced_controls.length > 0 && (
        <div className="card" style={{ marginTop: 10 }}>
          <h3>Implemented but unevidenced</h3>
          <p>
            These are marked implemented by their owner with no unexpired
            evidence attached. They are the first thing an assessor will ask
            about.
          </p>
          <UnevidencedList refs={coverage.unevidenced_controls} />
        </div>
      )}
    </>
  );
}

/**
 * Forty-nine chips in a block is a wall, not a list: a reader sees volume
 * and stops reading. The first dozen are shown, with the rest a click away,
 * so the count still lands but the page stays legible.
 */
function UnevidencedList({ refs }: { refs: string[] }) {
  const [all, setAll] = useState(false);
  const LIMIT = 12;
  const shown = all ? refs : refs.slice(0, LIMIT);
  const rest = refs.length - shown.length;

  return (
    <>
      <div style={{ display: "flex", flexWrap: "wrap", gap: 6 }}>
        {shown.map((ref) => (
          <span key={ref} className="badge bad mono">{ref}</span>
        ))}
      </div>
      {rest > 0 && (
        <button onClick={() => setAll(true)} style={{ marginTop: 10 }}>
          Show {rest} more
        </button>
      )}
      {all && refs.length > LIMIT && (
        <button onClick={() => setAll(false)} style={{ marginTop: 10 }}>
          Show fewer
        </button>
      )}
    </>
  );
}
