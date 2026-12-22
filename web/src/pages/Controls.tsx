import { Fragment, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "../api/client";
import { Badge, YesNo } from "../components/Badge";
import { useAuth } from "../auth/AuthContext";
import { Guidance } from "../components/Guidance";
import type { AdoptionStatus } from "../api/types";

const STATUSES: AdoptionStatus[] =
  ["not_implemented", "partial", "implemented", "not_applicable"];

export function Controls() {
  const { readOnly } = useAuth();
  const qc = useQueryClient();
  const [framework, setFramework] = useState("");
  const [status, setStatus] = useState("");
  // Which control's guidance is open. One at a time: a page with everything
  // expanded is the same as a page with nothing expanded.
  const [openId, setOpenId] = useState<number | null>(null);

  const frameworks = useQuery({ queryKey: ["frameworks"], queryFn: api.frameworks });
  const { data, isLoading } = useQuery({
    queryKey: ["adoptions", framework, status],
    queryFn: () => api.adoptions({ framework: framework || undefined,
                                   status: status || undefined }),
  });

  const update = useMutation({
    mutationFn: ({ id, status }: { id: number; status: string }) =>
      api.updateAdoption(id, { status }),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ["adoptions"] });
      qc.invalidateQueries({ queryKey: ["dashboard"] });
    },
  });

  return (
    <>
      <div className="pagehead">
        <div>
          <h1>Annex A controls</h1>
          <p>
            Your position on each control, whether it can be evidenced, and
            what to do about it. Select a control for guidance.
          </p>
        </div>
      </div>

      {readOnly && (
        <div className="notice">
          You are signed in as an auditor. Everything is readable and nothing
          is editable — the server enforces this, not just this page.
        </div>
      )}

      <div className="toolbar">
        <select value={framework} onChange={(e) => setFramework(e.target.value)}
          aria-label="Filter by framework">
          <option value="">All frameworks</option>
          {frameworks.data?.frameworks.map((f) => (
            <option key={f.code} value={f.code}>
              {f.name} ({f.version})
            </option>
          ))}
        </select>
        <select value={status} onChange={(e) => setStatus(e.target.value)}
          aria-label="Filter by status">
          <option value="">Any status</option>
          {STATUSES.map((s) => (
            <option key={s} value={s}>{s.replace(/_/g, " ")}</option>
          ))}
        </select>
        <div className="spacer" />
        {data && (
          <span className="muted">
            {data.summary.implemented_pct}% implemented ·{" "}
            {data.summary.evidenced_pct}% evidenced ·{" "}
            {data.summary.verifiable_pct}% verifiable
          </span>
        )}
      </div>

      <div className="card" style={{ padding: "12px 4px" }}>
        {isLoading ? (
          <div className="state">Loading…</div>
        ) : (
          <table className="fixed">
            <thead>
              <tr>
                <th style={{ width: "17%" }}>Control</th>
                <th>Title</th>
                <th style={{ width: "21%" }}>Status</th>
                <th style={{ width: "16%" }}>Evidence</th>
                <th className="col-optional" style={{ width: "13%" }}>Review</th>
              </tr>
            </thead>
            <tbody>
              {data?.adoptions.map((a) => (
                <Fragment key={a.id}>
                <tr>
                  <td className="mono">
                    <button
                      onClick={() => setOpenId(openId === a.id ? null : a.id)}
                      aria-expanded={openId === a.id}
                      aria-label={`Guidance for ${a.control.reference}`}
                      style={{
                        background: "none", border: "none", font: "inherit",
                        color: "var(--accent)", cursor: "pointer", padding: 0,
                        minHeight: "auto",
                      }}
                    >
                      {openId === a.id ? "\u25be" : "\u25b8"} {a.control.reference}
                    </button>
                  </td>
                  <td>
                    {a.control.title}
                    {!a.applicable && (
                      <span className="muted" style={{ marginLeft: 6, fontSize: "var(--t-xs)" }}>
                        excluded
                      </span>
                    )}
                  </td>
                  <td>
                    {readOnly ? (
                      <Badge value={a.status} />
                    ) : (
                      <select value={a.status} aria-label={`Status for ${a.control.reference}`}
                        disabled={update.isPending}
                        onChange={(e) =>
                          update.mutate({ id: a.id, status: e.target.value })}>
                        {STATUSES.map((s) => (
                          <option key={s} value={s}>{s.replace(/_/g, " ")}</option>
                        ))}
                      </select>
                    )}
                  </td>
                  <td>
                    {a.status === "implemented" ? (
                      a.unverifiable ? (
                        // Evidence is attached and unexpired, but its source
                        // has stopped reporting. Shown distinctly from both
                        // "evidenced" and "none", because it is neither.
                        <Badge value="moderate" label="source stale" />
                      ) : (
                        <YesNo value={a.evidenced} yes={`${a.evidence_count} live`} no="none" />
                      )
                    ) : (
                      <span className="muted">—</span>
                    )}
                  </td>
                  <td className="muted col-optional">
                    {a.review_overdue
                      ? <Badge value="high" label="overdue" />
                      : a.review_due_on ?? "—"}
                  </td>
                </tr>
                {openId === a.id && (
                  <tr>
                    <td colSpan={5} style={{ background: "var(--surface-2)" }}>
                      <div style={{ padding: "12px 16px" }}>
                        <Guidance adoption={a} />
                      </div>
                    </td>
                  </tr>
                )}
                </Fragment>
              ))}
            </tbody>
          </table>
        )}
        {data?.adoptions.length === 0 && (
          <div className="state">No controls match those filters.</div>
        )}
      </div>
    </>
  );
}
