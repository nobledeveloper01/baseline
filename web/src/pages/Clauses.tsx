import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { iso } from "../api/client";
import { useAuth } from "../auth/AuthContext";
import type { Clause, ClauseStatus } from "../api/types";

/**
 * Clauses 4 to 10 of ISO/IEC 27001: the management system requirements.
 *
 * This is the half most tools omit, and it is the half you are certified
 * against. Each row carries the guidance written for this project — what the
 * requirement is for, the steps to establish it, and what evidence an auditor
 * will expect — because a requirement list without guidance tells an
 * organisation it is failing without telling it what to do.
 */
const STATUSES: ClauseStatus[] = [
  "not_started",
  "in_progress",
  "established",
  "verified",
];

const STATUS_COLOUR: Record<ClauseStatus, string> = {
  not_started: "var(--text-faint)",
  in_progress: "var(--warn)",
  established: "var(--accent)",
  verified: "var(--ok)",
};

function ClauseRow({ clause }: { clause: Clause }) {
  const [open, setOpen] = useState(false);
  const { readOnly } = useAuth();
  const qc = useQueryClient();

  const mutation = useMutation({
    mutationFn: (status: string) => iso.updateClause(clause.code, status),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ["iso-clauses"] });
      // The readiness verdict is derived from clause state, so it is stale
      // the moment a clause changes.
      qc.invalidateQueries({ queryKey: ["iso-readiness"] });
    },
  });

  const isHeading = clause.parent_code === null;

  if (isHeading) {
    return (
      <tr>
        <td colSpan={4} style={{ paddingTop: 18 }}>
          <div style={{ fontSize: "var(--t-lg)", fontWeight: 600 }}>
            {clause.code}. {clause.title}
          </div>
          {clause.purpose && (
            <p
              style={{
                margin: "4px 0 0",
                fontSize: "var(--t-xs)",
                color: "var(--muted)",
                maxWidth: "76ch",
              }}
            >
              {clause.purpose}
            </p>
          )}
        </td>
      </tr>
    );
  }

  return (
    <>
      <tr>
        <td style={{ whiteSpace: "nowrap", verticalAlign: "top" }}>
          <button
            onClick={() => setOpen((o) => !o)}
            aria-expanded={open}
            style={{
              background: "none",
              border: "none",
              color: "var(--accent)",
              cursor: "pointer",
              padding: "0 6px 0 0",
              font: "inherit",
            }}
          >
            {open ? "▾" : "▸"} {clause.code}
          </button>
        </td>
        <td style={{ verticalAlign: "top" }}>{clause.title}</td>
        <td style={{ verticalAlign: "top", whiteSpace: "nowrap" }}>
          {readOnly ? (
            <span
              style={{
                color: STATUS_COLOUR[clause.status ?? "not_started"],
                fontSize: "var(--t-sm)",
              }}
            >
              {(clause.status ?? "not_started").replace("_", " ")}
            </span>
          ) : (
            <select
              value={clause.status ?? "not_started"}
              disabled={mutation.isPending}
              onChange={(e) => mutation.mutate(e.target.value)}
              style={{ color: STATUS_COLOUR[clause.status ?? "not_started"] }}
            >
              {STATUSES.map((s) => (
                <option key={s} value={s}>
                  {s.replace("_", " ")}
                </option>
              ))}
            </select>
          )}
        </td>
        <td
          className="col-optional"
          style={{
            verticalAlign: "top",
            fontSize: "var(--t-xs)",
            color: "var(--muted)",
          }}
        >
          {clause.last_reviewed_on ?? "—"}
        </td>
      </tr>
      {open && (
        <tr>
          <td colSpan={4} style={{ background: "var(--surface-2)" }}>
            <div style={{ padding: "10px 14px", maxWidth: "80ch" }}>
              {clause.purpose && (
                <p style={{ margin: "0 0 10px", fontSize: "var(--t-sm)" }}>
                  {clause.purpose}
                </p>
              )}
              {clause.steps.length > 0 && (
                <>
                  <h4 style={{ margin: "0 0 4px", fontSize: "var(--t-xs)", textTransform: "uppercase", letterSpacing: "0.05em", color: "var(--muted)" }}>
                    How to establish it
                  </h4>
                  <ul style={{ margin: "0 0 10px", paddingLeft: 18 }}>
                    {clause.steps.map((s, i) => (
                      <li key={i} style={{ fontSize: "var(--t-sm)", marginBottom: 3 }}>
                        {s}
                      </li>
                    ))}
                  </ul>
                </>
              )}
              {clause.selects_controls && (
                <p
                  style={{
                    margin: "0 0 10px",
                    padding: "8px 10px",
                    background: "var(--surface)",
                    borderLeft: "2px solid var(--accent)",
                    fontSize: "var(--t-sm)",
                  }}
                >
                  This is the clause under which the Annex A controls are
                  selected. The Statement of Applicability is its output, and
                  every one of the 93 controls is in scope of this requirement.
                </p>
              )}

              {clause.controls.length > 0 && (
                <>
                  <h4 style={{ margin: "0 0 4px", fontSize: "var(--t-xs)", textTransform: "uppercase", letterSpacing: "0.05em", color: "var(--muted)" }}>
                    Annex A controls that deliver this
                  </h4>
                  <ul style={{ margin: "0 0 10px", paddingLeft: 0, listStyle: "none" }}>
                    {clause.controls.map((c) => {
                      // A clause claimed as established while a satisfying
                      // control is not implemented is a contradiction, so it
                      // is marked here as well as on the readiness page.
                      const claimed =
                        clause.status === "established" ||
                        clause.status === "verified";
                      const conflict =
                        c.relation === "satisfies" &&
                        claimed &&
                        (c.status !== "implemented" || c.evidenced === false);

                      return (
                        <li
                          key={c.code}
                          style={{
                            fontSize: "var(--t-sm)",
                            marginBottom: 5,
                            paddingLeft: 10,
                            borderLeft: `2px solid ${
                              conflict ? "var(--warn)" : "var(--border)"
                            }`,
                          }}
                        >
                          <span className="mono">{c.code}</span>{" "}
                          {c.title}
                          <span
                            style={{
                              marginLeft: 6,
                              fontSize: "var(--t-xs)",
                              color:
                                c.relation === "satisfies"
                                  ? "var(--accent)"
                                  : "var(--text-faint)",
                            }}
                          >
                            {c.relation}
                          </span>
                          <span
                            style={{
                              marginLeft: 6,
                              fontSize: "var(--t-xs)",
                              color: conflict ? "var(--warn)" : "var(--muted)",
                            }}
                          >
                            {c.status?.replace(/_/g, " ") ?? "no entry"}
                            {conflict && " — contradicts this clause"}
                          </span>
                          {c.note && (
                            <div
                              style={{
                                fontSize: "var(--t-xs)",
                                color: "var(--muted)",
                                marginTop: 2,
                              }}
                            >
                              {c.note}
                            </div>
                          )}
                        </li>
                      );
                    })}
                  </ul>
                </>
              )}

              {clause.evidence_examples.length > 0 && (
                <>
                  <h4 style={{ margin: "0 0 4px", fontSize: "var(--t-xs)", textTransform: "uppercase", letterSpacing: "0.05em", color: "var(--muted)" }}>
                    Evidence an auditor will expect
                  </h4>
                  <ul style={{ margin: 0, paddingLeft: 18 }}>
                    {clause.evidence_examples.map((s, i) => (
                      <li key={i} style={{ fontSize: "var(--t-sm)", marginBottom: 3 }}>
                        {s}
                      </li>
                    ))}
                  </ul>
                </>
              )}
            </div>
          </td>
        </tr>
      )}
    </>
  );
}

export function Clauses() {
  const { data, isLoading, error } = useQuery({
    queryKey: ["iso-clauses"],
    queryFn: iso.clauses,
  });

  if (isLoading) return <p>Loading clauses…</p>;
  if (error) return <p role="alert">Could not load the clauses.</p>;
  if (!data) return null;

  const requirements = data.clauses.filter((c) => c.parent_code !== null);
  const done = requirements.filter((c) =>
    ["established", "verified"].includes(c.status ?? ""),
  ).length;

  return (
    <div>
      <h1>Management system</h1>
      <p style={{ color: "var(--muted)", fontSize: "var(--t-sm)", maxWidth: "76ch" }}>
        Clauses 4 to 10 of ISO/IEC 27001. These are the requirements an
        organisation is certified against; Annex A is the control catalogue
        selected to meet them. {done} of {requirements.length} requirements are
        established or verified. Expand a row for guidance.
      </p>

      <table className="gridtable">
        <thead>
          <tr>
            <th style={{ width: "14%" }}>Clause</th>
            <th>Requirement</th>
            <th style={{ width: "17%" }}>Status</th>
            <th className="col-optional" style={{ width: "14%" }}>Last reviewed</th>
          </tr>
        </thead>
        <tbody>
          {data.clauses.map((c) => (
            <ClauseRow key={c.code} clause={c} />
          ))}
        </tbody>
      </table>
    </div>
  );
}
