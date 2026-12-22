import { Fragment, useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { api } from "../api/client";
import type { AuditEntry, ChainStatus } from "../api/types";

/**
 * The record of who changed what, and when.
 *
 * Readable by every role, auditors included. A tamper-evident log that the
 * audited party could keep to themselves would be worth very little.
 */
export function AuditLog() {
  const [actionName, setActionName] = useState("");
  const [actorId, setActorId] = useState("");
  // A stack of cursors, so paging back is possible without re-querying from
  // the top. Each entry is the "before" that produced the page under it.
  const [stack, setStack] = useState<number[]>([]);
  const before = stack.at(-1);
  const [open, setOpen] = useState<number | null>(null);

  const { data, isLoading } = useQuery({
    queryKey: ["audit", actionName, actorId, before],
    queryFn: () => api.audit({ action_name: actionName, actor_id: actorId, before }),
  });

  const chain = useQuery({ queryKey: ["chain"], queryFn: api.verifyChain });

  const reset = (fn: () => void) => { fn(); setStack([]); setOpen(null); };

  return (
    <>
      <header className="mb-5">
        <h1 className="text-2xl font-semibold tracking-tight">Audit log</h1>
        <p className="mt-1 max-w-3xl text-sm text-slate-600 dark:text-slate-400">
          Every change to the record, in the order it happened. Each entry is
          sealed with a digest over its own content and the one before it, so
          an altered or deleted entry breaks the chain from that point on.
        </p>
      </header>

      <ChainBanner status={chain.data} loading={chain.isLoading} />

      <div className="toolbar">
        <select
          value={actionName}
          onChange={(e) => reset(() => setActionName(e.target.value))}
          aria-label="Filter by action"
        >
          <option value="">Every action</option>
          {data?.actions.map((a) => <option key={a} value={a}>{a}</option>)}
        </select>

        <select
          value={actorId}
          onChange={(e) => reset(() => setActorId(e.target.value))}
          aria-label="Filter by person"
        >
          <option value="">Anyone</option>
          {data?.actors.map((a) => (
            <option key={a.id} value={a.id}>{a.name}</option>
          ))}
        </select>

        {(actionName || actorId) && (
          <button
            className="btn-ghost text-xs"
            onClick={() => reset(() => { setActionName(""); setActorId(""); })}
          >
            Clear
          </button>
        )}

        <span className="text-xs text-slate-500 dark:text-slate-400">
          {data ? `${data.total.toLocaleString()} entries` : "…"}
        </span>
      </div>

      <div className="card card-flush overflow-hidden">
        {isLoading ? (
          <div className="state">Loading…</div>
        ) : data && data.events.length === 0 ? (
          <div className="state">No entries match those filters.</div>
        ) : (
          <div className="overflow-x-auto">
            <table className="data">
              <thead>
                <tr>
                  <th className="w-20">#</th>
                  <th className="w-56">When</th>
                  <th className="w-56">Action</th>
                  <th className="w-40">Who</th>
                  <th>Subject</th>
                  <th className="hidden w-32 lg:table-cell">Digest</th>
                </tr>
              </thead>
              <tbody>
                {data?.events.map((e) => (
                  <Fragment key={e.sequence}>
                    <tr
                      className="cursor-pointer"
                      onClick={() => setOpen(open === e.sequence ? null : e.sequence)}
                    >
                      <td className="mono text-slate-400 tabular-nums">{e.sequence}</td>
                      <td className="text-xs text-slate-500 dark:text-slate-400">
                        {new Date(e.occurred_at).toLocaleString()}
                      </td>
                      <td>
                        <ActionLabel action={e.action} />
                      </td>
                      <td className="text-sm">
                        {e.actor ?? <span className="muted italic">system</span>}
                      </td>
                      <td className="mono text-xs">
                        {e.subject_type} #{e.subject_id}
                      </td>
                      <td className="mono hidden text-xs text-slate-400 lg:table-cell">
                        {e.digest}
                      </td>
                    </tr>
                    {open === e.sequence && (
                      <tr>
                        <td colSpan={6} className="detail">
                          <Detail entry={e} />
                        </td>
                      </tr>
                    )}
                  </Fragment>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>

      {data && data.total > 0 && (
        <div className="mt-4 flex flex-wrap items-center justify-between gap-3">
          <p className="text-xs text-slate-500 dark:text-slate-400">
            {data.events.length > 0 && (
              <>
                Entries{" "}
                <span className="tabular-nums">
                  {data.events[data.events.length - 1].sequence.toLocaleString()}
                </span>
                –
                <span className="tabular-nums">
                  {data.events[0].sequence.toLocaleString()}
                </span>{" "}
                of <span className="tabular-nums">{data.total.toLocaleString()}</span>
              </>
            )}
          </p>

          <div className="flex items-center gap-2">
            <button
              className="btn-ghost text-xs"
              disabled={stack.length === 0}
              onClick={() => setStack((s) => s.slice(0, -1))}
            >
              Newer
            </button>
            <button
              className="btn-ghost text-xs"
              disabled={data.next_before == null}
              onClick={() => setStack((s) => [...s, data.next_before!])}
            >
              Older
            </button>
          </div>
        </div>
      )}
    </>
  );
}

/** The verdict a reader came for, stated before the table. */
function ChainBanner({ status, loading }: {
  status: ChainStatus | undefined;
  loading: boolean;
}) {
  if (loading) return <div className="callout mb-4">Checking the chain…</div>;
  if (!status) return null;
  const s = status;

  if (s.intact) {
    return (
      <div className="callout-info mb-4">
        <strong>The chain is intact.</strong>{" "}
        {s.events_checked.toLocaleString()} entries verified, each one sealed
        against the entry before it.{" "}
        <span className="muted">
          This detects tampering; it does not prevent it. Anyone who can write
          to the database can recompute the chain.
        </span>
      </div>
    );
  }

  return (
    <div className="callout-bad mb-4">
      <strong>The chain is broken at entry {s.broken_at_sequence}.</strong>{" "}
      {s.detail}. Every entry from that point on should be treated as
      unreliable.
    </div>
  );
}

/** Actions read as noun.verb; the noun is the useful part at a glance. */
function ActionLabel({ action }: { action: string }) {
  const [subject, ...rest] = action.split(".");
  return (
    <span className="mono text-xs">
      <span className="text-slate-400 dark:text-slate-500">{subject}.</span>
      <span>{rest.join(".")}</span>
    </span>
  );
}

function Detail({ entry }: { entry: AuditEntry }) {
  const changes = Object.entries(entry.changeset ?? {});
  return (
    <div className="px-4 py-4">
      <div className="grid gap-5 md:grid-cols-2">
        <div>
          <h4 className="mb-2 text-[11px] font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400">
            What changed
          </h4>
          {changes.length === 0 ? (
            <p className="text-sm muted">Nothing was recorded beyond the action itself.</p>
          ) : (
            <dl className="space-y-1.5">
              {changes.map(([k, v]) => (
                <div key={k} className="flex gap-3 text-sm">
                  <dt className="mono w-32 shrink-0 text-xs text-slate-500 dark:text-slate-400">
                    {k}
                  </dt>
                  <dd className="mono break-all text-xs">
                    {typeof v === "object" ? JSON.stringify(v) : String(v)}
                  </dd>
                </div>
              ))}
            </dl>
          )}
        </div>

        <div>
          <h4 className="mb-2 text-[11px] font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400">
            Seal
          </h4>
          <dl className="space-y-1.5 text-xs">
            <div className="flex gap-3">
              <dt className="w-32 shrink-0 text-slate-500 dark:text-slate-400">This entry</dt>
              <dd className="mono break-all">{entry.digest}…</dd>
            </div>
            <div className="flex gap-3">
              <dt className="w-32 shrink-0 text-slate-500 dark:text-slate-400">Points back at</dt>
              <dd className="mono break-all">
                {entry.previous_digest === "000000000000"
                  ? <span className="muted">the start of the chain</span>
                  : `${entry.previous_digest}…`}
              </dd>
            </div>
          </dl>
          <p className="mt-3 text-xs text-slate-500 dark:text-slate-400">
            Shown truncated. The full digests are what the chain check compares.
          </p>
        </div>
      </div>
    </div>
  );
}
