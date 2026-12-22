import { Fragment, useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { api } from "../api/client";
import { Pager } from "../components/Pager";
import type { Assessment, Evidence } from "../api/types";

const VERDICT_STYLE: Record<Assessment["verdict"], { colour: string; bg: string }> = {
  "meets the specification": { colour: "var(--ok)", bg: "var(--ok-bg)" },
  "needs work": { colour: "var(--warn)", bg: "var(--warn-bg)" },
  "would be rejected": { colour: "var(--danger)", bg: "var(--danger-bg)" },
  "no specification": { colour: "var(--muted)", bg: "transparent" },
};

export function EvidencePage() {
  const [filter, setFilter] = useState<"all" | "live" | "expiring" | "problems">("all");
  const [openId, setOpenId] = useState<number | null>(null);
  const [page, setPage] = useState(1);

  const { data, isLoading } = useQuery({
    queryKey: ["evidences", filter, page],
    queryFn: () => api.evidences({
      ...(filter === "live" ? { live: true } : {}),
      ...(filter === "expiring" ? { expiring_within: 30 } : {}),
      ...(filter === "problems" ? { verdict: "problems" as const } : {}),
      page,
    }),
    // Held only across a page change. Across a filter change it would show
    // the previous filter's rows under the new filter's heading.
    placeholderData: (previous, previousQuery) => {
      const key = previousQuery?.queryKey as unknown[] | undefined;
      return key?.[1] === filter ? previous : undefined;
    },
  });

  // Every filter is the server's now, the verdict one included. Filtering
  // here as well would filter the page rather than the list.
  const rows = data?.evidences ?? [];

  // Counted over the whole selection rather than the page, and before the
  // verdict filter, so the banner can still say how many would be rejected
  // while the reader is looking at everything.
  const rejected = data?.summary.rejected ?? 0;

  return (
    <>
      <div className="pagehead">
        <div>
          <h1>Evidence</h1>
          <p>Not just what is attached — whether it would survive an auditor</p>
        </div>
      </div>

      {rejected > 0 && (
        <div className="callout callout-danger">
          <strong>{rejected} artefact{rejected === 1 ? "" : "s"} would be rejected.</strong>{" "}
          Attached, unexpired, and still not evidence: unapproved, missing the
          period covered, or drawn from a population nobody stated.
        </div>
      )}

      <div className="toolbar">
        <select value={filter} aria-label="Filter evidence"
          onChange={(e) => {
            setFilter(e.target.value as typeof filter);
            setPage(1);
            setOpenId(null);
          }}>
          <option value="all">All evidence</option>
          <option value="problems">Would not pass as-is</option>
          <option value="live">Unexpired only</option>
          <option value="expiring">Lapsing within 30 days</option>
        </select>
        <span className="muted" style={{ fontSize: "var(--t-xs)" }}>
          {data ? `${data.total.toLocaleString()} artefacts` : "\u2026"}
        </span>
      </div>

      <div className="card" style={{ padding: "12px 4px" }}>
        {isLoading ? (
          <div className="state">Loading…</div>
        ) : (
          <table className="gridtable">
            <thead>
              <tr>
                <th style={{ width: "19%" }}>Control</th>
                <th>Title</th>
                <th style={{ width: "15%" }}>Artefact</th>
                <th style={{ width: "12%" }} className="col-optional">Collected</th>
                <th style={{ width: "22%" }}>Would it pass?</th>
              </tr>
            </thead>
            <tbody>
              {rows.map((e) => (
                <Fragment key={e.id}>
                  <tr
                    onClick={() => setOpenId(openId === e.id ? null : e.id)}
                    style={{ cursor: "pointer" }}
                  >
                    <td className="mono">
                      <span className="muted">{openId === e.id ? "▾" : "▸"}</span>{" "}
                      {e.control}
                    </td>
                    <td>{e.title}</td>
                    <td className="muted">{e.kind.replace(/_/g, " ")}</td>
                    <td className="muted num col-optional">{e.collected_on}</td>
                    <td>
                      <Verdict assessment={e.assessment} />
                    </td>
                  </tr>
                  {openId === e.id && (
                    <tr>
                      <td colSpan={5} style={{ background: "var(--surface)" }}>
                        <Detail evidence={e} />
                      </td>
                    </tr>
                  )}
                </Fragment>
              ))}
            </tbody>
          </table>
        )}
        {rows.length === 0 && !isLoading && (
          <div className="state">Nothing matches that filter.</div>
        )}
      </div>

      {data && (
        <Pager page={data.page} pages={data.pages} total={data.total}
               perPage={data.per_page} label="artefacts" onPage={setPage} />
      )}
    </>
  );
}

function Verdict({ assessment }: { assessment: Assessment }) {
  const style = VERDICT_STYLE[assessment.verdict];
  const blocking = assessment.findings.filter((f) => f.severity === "blocking").length;

  return (
    <span style={{ display: "inline-flex", gap: 6, alignItems: "baseline",
                   flexWrap: "wrap" }}>
      <span
        style={{
          color: style.colour, background: style.bg,
          borderRadius: 4, padding: "1px 6px",
          fontSize: "var(--t-xs)", lineHeight: 1.45,
        }}
      >
        {assessment.verdict}
      </span>
      {blocking > 0 && (
        <span className="muted" style={{ fontSize: "var(--t-xs)" }}>
          {blocking} blocking
        </span>
      )}
    </span>
  );
}

function Detail({ evidence }: { evidence: Evidence }) {
  const { assessment, attestation } = evidence;

  return (
    <div style={{ padding: "12px 14px", fontSize: "var(--t-sm)" }}>
      {!assessment.specification_matched && assessment.artefact_type && (
        <p className="muted" style={{ marginTop: 0 }}>
          This record is filed as <em>{evidence.kind.replace(/_/g, " ")}</em>, which
          names no specification exactly, so it was assessed against the
          control's primary one ({assessment.artefact_type.replace(/_/g, " ")}).
          Treat the result as indicative.
        </p>
      )}

      {assessment.findings.length > 0 ? (
        <>
          <h4 style={{ margin: "0 0 6px", fontSize: "var(--t-xs)",
                       textTransform: "uppercase", letterSpacing: ".04em" }}>
            What an auditor would say
          </h4>
          <ul style={{ margin: "0 0 14px", paddingLeft: 18 }}>
            {assessment.findings.map((f) => (
              <li key={f.code} style={{ marginBottom: 5 }}>
                <span
                  style={{
                    color: f.severity === "blocking" ? "var(--danger)" : "var(--warn)",
                    fontSize: "var(--t-xs)", textTransform: "uppercase",
                    letterSpacing: ".04em", marginRight: 6,
                  }}
                >
                  {f.severity}
                </span>
                {f.message}
              </li>
            ))}
          </ul>
        </>
      ) : (
        <p style={{ margin: "0 0 14px", color: "var(--ok)" }}>
          Nothing automatic to flag: it is in date, and every attribute the
          specification requires is recorded.
        </p>
      )}

      {assessment.manual_checks.length > 0 && (
        <>
          <h4 style={{ margin: "0 0 4px", fontSize: "var(--t-xs)",
                       textTransform: "uppercase", letterSpacing: ".04em" }}>
            Still needs a human to check
          </h4>
          <p className="muted" style={{ margin: "0 0 6px", fontSize: "var(--t-xs)" }}>
            Nobody opened the file. These are the things the checks above cannot see.
          </p>
          <ul style={{ margin: "0 0 14px", paddingLeft: 18 }}>
            {assessment.manual_checks.map((c) => (
              <li key={c} style={{ marginBottom: 3 }}>{c}</li>
            ))}
          </ul>
        </>
      )}

      <h4 style={{ margin: "0 0 6px", fontSize: "var(--t-xs)",
                   textTransform: "uppercase", letterSpacing: ".04em" }}>
        Recorded with this artefact
      </h4>
      <dl style={{ display: "grid", gridTemplateColumns: "auto 1fr",
                   gap: "3px 14px", margin: 0, fontSize: "var(--t-xs)" }}>
        <Fact label="Source" value={evidence.source === "automated"
          ? `collected by ${evidence.connector ?? "a connector"}`
          : "attached by hand"} />
        <Fact label="Approved" value={attestation.approved_by
          ? `${attestation.approved_by} on ${attestation.approved_on}`
          : null} />
        <Fact label="Period covered" value={attestation.period_start
          ? `${attestation.period_start} to ${attestation.period_end}`
          : null} />
        <Fact label="Sample" value={attestation.sample_size != null
          ? `${attestation.sample_size} of ${attestation.population_size}`
          : null} />
        <Fact label="From system" value={attestation.source_system} />
      </dl>
    </div>
  );
}

function Fact({ label, value }: { label: string; value: string | null }) {
  return (
    <>
      <dt className="muted">{label}</dt>
      <dd style={{ margin: 0, color: value ? "inherit" : "var(--muted)" }}>
        {value ?? "not recorded"}
      </dd>
    </>
  );
}
