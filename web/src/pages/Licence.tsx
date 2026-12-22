import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "../api/client";
import { useAuth } from "../auth/AuthContext";
import type { LicenceStatus } from "../api/types";

export function Licence() {
  const { user } = useAuth();
  const qc = useQueryClient();
  const [key, setKey] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [done, setDone] = useState(false);

  const { data, isLoading } = useQuery({ queryKey: ["licence"], queryFn: api.licence });

  const enter = useMutation({
    mutationFn: () => api.enterLicence(key.trim()),
    onSuccess: () => {
      setKey(""); setError(null); setDone(true);
      // Everything the restriction was blocking may now be possible.
      qc.invalidateQueries();
    },
    onError: (e: Error) => { setError(e.message); setDone(false); },
  });

  if (isLoading) return <div className="state">Loading…</div>;

  return (
    <>
      <header className="mb-6">
        <h1 className="text-2xl font-semibold tracking-tight">Licence</h1>
        <p className="mt-1 max-w-3xl text-sm text-slate-600 dark:text-slate-400">
          This installation checks its own licence. The key is signed, so its
          terms cannot be altered after it is issued, and verifying it needs
          no connection to anyone.
        </p>
      </header>

      {data && <StateBanner status={data} />}
      {done && <div className="callout-info mb-4"><strong>Licence updated.</strong></div>}
      {error && <div className="callout-bad mb-4">{error}</div>}

      <div className="grid gap-5 lg:grid-cols-2">
        <div className="card">
          <h2 className="mb-4 text-sm font-semibold">This licence</h2>
          <dl className="space-y-3 text-sm">
            <Field label="Licensed to" value={data?.customer ?? "—"} />
            <Field label="Plan" value={data?.plan ?? "—"} />
            <Field label="Reference" value={data?.licence_id ?? "—"} mono />
            <Field
              label="Expires"
              value={data?.expires_at
                ? new Date(data.expires_at).toLocaleDateString(undefined,
                    { day: "numeric", month: "long", year: "numeric" })
                : "—"}
            />
            <div>
              <dt className="text-xs uppercase tracking-wider text-slate-500 dark:text-slate-400">
                People with access
              </dt>
              <dd className="mt-1">
                <span className={`num text-lg ${data?.over_seats ? "text-rose-600 dark:text-rose-400" : ""}`}>
                  {data?.seats_used ?? 0}
                </span>
                <span className="text-slate-500 dark:text-slate-400">
                  {" "}of {data?.seats ?? "—"}
                </span>
                {data?.seats != null && data.seats > 0 && (
                  <Meter used={data.seats_used} total={data.seats} />
                )}
                <p className="hint">
                  Counts people who can sign in. Revoking access frees a place.
                </p>
              </dd>
            </div>
          </dl>
        </div>

        <div className="card">
          <h2 className="mb-4 text-sm font-semibold">This installation</h2>
          <dl className="space-y-3 text-sm">
            <Field label="Instance" value={data?.instance_id ?? "—"} mono />
            <Field
              label="Last checked in"
              value={data?.last_heartbeat_at
                ? new Date(data.last_heartbeat_at).toLocaleString()
                : "Never"}
            />
            <Field
              label="Check-in result"
              value={data?.last_heartbeat_status ?? "—"}
            />
            {data?.last_heartbeat_detail && (
              <Field label="Detail" value={data.last_heartbeat_detail} />
            )}
          </dl>
          <p className="mt-4 text-xs text-slate-500 dark:text-slate-400">
            The check-in reports this installation's reference, version and the
            number of people with access. It never sends names, addresses,
            evidence or anything from the compliance record. If it cannot
            reach us, nothing changes here: the licence already carries its
            own terms.
          </p>
        </div>
      </div>

      {user?.role === "admin" && (
        <form
          className="card mt-5"
          onSubmit={(e) => { e.preventDefault(); enter.mutate(); }}
        >
          <h2 className="mb-1 text-sm font-semibold">Enter a licence key</h2>
          <p className="mb-4 text-xs text-slate-500 dark:text-slate-400">
            Paste the key exactly as it was sent. It is long; that is normal.
          </p>
          <textarea
            className="field font-mono text-xs"
            rows={4}
            value={key}
            onChange={(e) => setKey(e.target.value)}
            placeholder="BLN1.…"
            aria-label="Licence key"
            spellCheck={false}
          />
          <button className="btn-primary mt-4" disabled={!key.trim() || enter.isPending}>
            {enter.isPending ? "Checking…" : "Apply licence"}
          </button>
        </form>
      )}
    </>
  );
}

function StateBanner({ status }: { status: LicenceStatus }) {
  if (status.state === "ok") {
    return (
      <div className="callout-info mb-5">
        <strong>This licence is in order.</strong>
      </div>
    );
  }

  return (
    <div className={`mb-5 ${status.state === "restricted" ? "callout-bad" : "callout-warn"}`}>
      <strong>
        {status.state === "restricted" ? "Changes are paused." : "Needs attention."}
      </strong>{" "}
      {status.reason}
    </div>
  );
}

function Field({ label, value, mono }: { label: string; value: string; mono?: boolean }) {
  return (
    <div>
      <dt className="text-xs uppercase tracking-wider text-slate-500 dark:text-slate-400">
        {label}
      </dt>
      <dd className={`mt-0.5 ${mono ? "mono break-all text-xs" : ""}`}>{value}</dd>
    </div>
  );
}

function Meter({ used, total }: { used: number; total: number }) {
  const pct = Math.min(100, Math.round((used / total) * 100));
  const over = used > total;
  return (
    <div className="mt-2 h-1.5 w-full overflow-hidden rounded-full bg-slate-200 dark:bg-slate-700">
      <div
        className={`h-full rounded-full ${over ? "bg-rose-500" : pct > 85 ? "bg-amber-500" : "bg-brand-500"}`}
        style={{ width: `${over ? 100 : pct}%` }}
      />
    </div>
  );
}
