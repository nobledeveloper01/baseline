import { Fragment, useMemo, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "../api/client";
import { Badge, YesNo } from "../components/Badge";
import { useAuth } from "../auth/AuthContext";
import { Pager } from "../components/Pager";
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
  const [page, setPage] = useState(1);

  // Any change of filter means a different list, so page 1 is the only
  // sensible place to land. Staying on page 7 of a list that now has two is
  // how a filter looks broken.
  const refilter = (fn: () => void) => { fn(); setPage(1); setOpenId(null); };
  // Which control's guidance is open. One at a time: a page with everything
  // expanded is the same as a page with nothing expanded.
  const [openId, setOpenId] = useState<number | null>(null);

  const frameworks = useQuery({ queryKey: ["frameworks"], queryFn: api.frameworks });
  const { data, isLoading } = useQuery({
    queryKey: ["adoptions", framework, status, category, page],
    queryFn: () => api.adoptions({
      framework: framework || undefined,
      status: status || undefined,
      category: category || undefined,
      page,
    }),
    // Keeps the previous page on screen while the next one loads, instead of
    // collapsing the table to a spinner on every click — but only when the
    // page is what changed. Holding the old data through a *filter* change
    // showed every framework's categories for a moment after picking one
    // framework, which is the wall of chips this screen exists to avoid.
    placeholderData: (previous, previousQuery) => {
      const key = previousQuery?.queryKey as unknown[] | undefined;
      const sameFilters =
        key?.[1] === framework && key?.[2] === status && key?.[3] === category;
      return sameFilters ? previous : undefined;
    },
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

  // Counted by the server over the whole framework, not over this page, and
  // not narrowed by the category already chosen: the counts are there so a
  // reader can see the shape of the work before picking a slice, which needs
  // the other slices to still be visible beside it.
  //
  // Each framework names its own categories — ISO has four themes, CIS
  // eighteen control families, NIST its functions — so they are never
  // hardcoded.
  const categories = data?.categories ?? [];

  // Filtering happens in the database now. Filtering here as well would
  // filter the page rather than the list, which looks identical until the
  // list is longer than a page.
  const visible = adoptions;

  // How many controls the group holds in total, not how many of them landed
  // on this page. "CISV8 · 50" under a heading would otherwise read as the
  // size of the framework, when it is the size of the slice of it currently
  // on screen, and CISV8 has 153.
  const groupTotal = (name: string) =>
    framework
      ? categories.find((c) => c.name === name)?.count
      : frameworks.data?.frameworks.find((f) => f.code === name)?.control_count;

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
                onClick={() => refilter(() => { setFramework(""); setCategory(""); })}>
          All frameworks
        </button>
        {frameworks.data?.frameworks.map((f) => (
          <button key={f.code} aria-pressed={framework === f.code}
                  onClick={() => refilter(() => { setFramework(f.code); setCategory(""); })}>
            {f.name}
          </button>
        ))}
      </div>

      {framework !== "" && categories.length > 1 && (
        <div className="segmented" role="group" aria-label="Filter by category"
             style={{ marginBottom: 12 }}>
          <button aria-pressed={category === ""}
                  onClick={() => refilter(() => setCategory(""))}>
            All
            <span className="count">
              {categories.reduce((sum, c) => sum + c.count, 0)}
            </span>
          </button>
          {categories.map((c) => (
            <button key={c.name} aria-pressed={category === c.name}
                    onClick={() => refilter(() => setCategory(c.name))}>
              {shorten(c.name)}
              <span className="count">{c.count}</span>
            </button>
          ))}
        </div>
      )}

      <div className="toolbar">
        <select value={status}
          onChange={(e) => refilter(() => setStatus(e.target.value))}
          aria-label="Filter by status">
          <option value="">Any status</option>
          {STATUSES.map((s) => (
            <option key={s} value={s}>{s.replace(/_/g, " ")}</option>
          ))}
        </select>
        <span className="muted" style={{ fontSize: "var(--t-xs)" }}>
          {data ? `${data.total.toLocaleString()} controls` : "…"}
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
                      <td colSpan={5}>
                        {shorten(groupName)}
                        {groupTotal(groupName) != null && ` · ${groupTotal(groupName)}`}
                      </td>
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

      {data && (
        <Pager page={data.page} pages={data.pages} total={data.total}
               perPage={data.per_page} label="controls" onPage={setPage} />
      )}
    </>
  );
}
