import { Fragment, useMemo, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "../api/client";
import { Badge, YesNo } from "../components/Badge";
import { useAuth } from "../auth/AuthContext";
import { Guidance } from "../components/Guidance";
import type { AdoptionStatus, ControlAdoption } from "../api/types";

const STATUSES: AdoptionStatus[] =
  ["not_implemented", "partial", "implemented", "not_applicable"];

/** ISO's four themes read better short; everything else is already short. */
const SHORT: Record<string, string> = {
  "A.5 Organizational controls": "Organizational",
  "A.6 People controls": "People",
  "A.7 Physical controls": "Physical",
  "A.8 Technological controls": "Technological",
};
const shorten = (c: string) => SHORT[c] ?? c;

export function Controls() {
  const { readOnly, licenceRestricted } = useAuth();
  const qc = useQueryClient();
  const [framework, setFramework] = useState("");
  const [status, setStatus] = useState("");
  const [category, setCategory] = useState("");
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

  const adoptions = useMemo(() => data?.adoptions ?? [], [data]);

  // Categories are derived from what is actually loaded rather than hardcoded,
  // because each framework names its own: ISO has four themes, CIS has
  // eighteen control families, NIST has its functions. Counts are shown so a
  // reader can see the shape of the work before choosing a slice.
  const categories = useMemo(() => {
    const counts = new Map<string, number>();
    for (const a of adoptions) {
      const c = a.control.category;
      if (c) counts.set(c, (counts.get(c) ?? 0) + 1);
    }
    return [...counts.entries()].sort((a, b) => a[0].localeCompare(b[0]));
  }, [adoptions]);

  const visible = useMemo(
    () => (category ? adoptions.filter((a) => a.control.category === category) : adoptions),
    [adoptions, category],
  );

  // With no category selected the rows are grouped under headings instead of
  // being run together, which is the complaint that prompted this: a flat
  // list of four hundred controls from four frameworks hides its own shape.
  const groups = useMemo(() => {
    if (category) return [["", visible] as const];
    const m = new Map<string, ControlAdoption[]>();
    for (const a of visible) {
      // Grouped by framework when looking across all of them, by category
      // once one is chosen. The heading answers "what am I looking at" at
      // whichever level the reader is working.
      const key = framework
        ? (a.control.category ?? "Uncategorised")
        : a.control.reference.split(" ")[0];
      if (!m.has(key)) m.set(key, []);
      m.get(key)!.push(a);
    }
    return [...m.entries()].sort((a, b) => a[0].localeCompare(b[0]));
  }, [visible, category, framework]);

  return (
    <>
      <div className="pagehead">
        <div>
          <h1>Controls</h1>
          <p>
            Your position on each control, whether it can be evidenced, and
            what to do about it. Select a control for guidance.
          </p>
        </div>
        {data && (
          <div style={{ textAlign: "right", fontSize: "var(--t-xs)", lineHeight: 1.7,
                        color: "var(--text-faint)", whiteSpace: "nowrap" }}>
            <div><strong style={{ color: "var(--text)" }}>{data.summary.implemented_pct}%</strong> implemented</div>
            <div><strong style={{ color: "var(--text)" }}>{data.summary.evidenced_pct}%</strong> evidenced</div>
            <div><strong style={{ color: "var(--accent)" }}>{data.summary.verifiable_pct}%</strong> verifiable</div>
          </div>
        )}
      </div>

      {readOnly && !licenceRestricted && (
        <div className="callout callout-warn">
          You are signed in as an auditor. Everything is readable and nothing
          is editable — the server enforces this, not just this page.
        </div>
      )}

      {/* Two levels, because they are two different questions. Which
          standard am I looking at, then which part of it. Showing every
          framework's categories at once produced fifty chips across eight
          rows, which is a wall rather than a filter. */}
      <div className="segmented" role="group" aria-label="Filter by framework"
           style={{ marginBottom: 10 }}>
        <button aria-pressed={framework === ""}
                onClick={() => { setFramework(""); setCategory(""); }}>
          All frameworks
        </button>
        {frameworks.data?.frameworks.map((f) => (
          <button key={f.code} aria-pressed={framework === f.code}
                  onClick={() => { setFramework(f.code); setCategory(""); }}>
            {f.name}
          </button>
        ))}
      </div>

      {framework !== "" && categories.length > 1 && (
        <div className="segmented" role="group" aria-label="Filter by category"
             style={{ marginBottom: 12 }}>
          <button aria-pressed={category === ""} onClick={() => setCategory("")}>
            All
            <span className="count">{adoptions.length}</span>
          </button>
          {categories.map(([c, n]) => (
            <button key={c} aria-pressed={category === c} onClick={() => setCategory(c)}>
              {shorten(c)}
              <span className="count">{n}</span>
            </button>
          ))}
        </div>
      )}

      <div className="toolbar">
        <select value={status} onChange={(e) => setStatus(e.target.value)}
          aria-label="Filter by status">
          <option value="">Any status</option>
          {STATUSES.map((s) => (
            <option key={s} value={s}>{s.replace(/_/g, " ")}</option>
          ))}
        </select>
        <span className="muted" style={{ fontSize: "var(--t-xs)" }}>
          {visible.length === adoptions.length
            ? `${visible.length} controls`
            : `${visible.length} of ${adoptions.length} shown`}
        </span>
      </div>

      <div className="card" style={{ padding: "4px 4px 8px" }}>
        {isLoading ? (
          <div className="state">Loading…</div>
        ) : (
          <table className="gridtable">
            <thead>
              <tr>
                <th style={{ width: "17%" }}>Control</th>
                <th>Title</th>
                <th style={{ width: "19%" }}>Status</th>
                <th style={{ width: "15%" }}>Evidence</th>
                <th className="col-optional" style={{ width: "12%" }}>Review</th>
              </tr>
            </thead>
            <tbody>
              {groups.map(([groupName, rows]) => (
                <Fragment key={groupName || "all"}>
                  {groupName && (
                    <tr className="groupheader">
                      <td colSpan={5}>{shorten(groupName)} · {rows.length}</td>
                    </tr>
                  )}
                  {rows.map((a) => (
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
                              minHeight: "auto", textAlign: "left",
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
                              // Evidence is attached and unexpired, but its
                              // source has stopped reporting. Shown distinctly
                              // from both "evidenced" and "none": it is neither.
                              <Badge value="stale" label="source stale" />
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
                          <td colSpan={5} className="detail">
                            <div style={{ padding: "14px 16px" }}>
                              <Guidance adoption={a} />
                            </div>
                          </td>
                        </tr>
                      )}
                    </Fragment>
                  ))}
                </Fragment>
              ))}
            </tbody>
          </table>
        )}
        {visible.length === 0 && !isLoading && (
          <div className="state">No controls match those filters.</div>
        )}
      </div>
    </>
  );
}
