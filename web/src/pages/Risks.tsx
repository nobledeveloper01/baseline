import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api, ApiError } from "../api/client";
import { Badge } from "../components/Badge";
import { useAuth } from "../auth/AuthContext";

export function Risks() {
  const { readOnly } = useAuth();
  const qc = useQueryClient();
  const [status, setStatus] = useState("");
  const [adding, setAdding] = useState(false);
  const [form, setForm] = useState({
    title: "", category: "", inherent_likelihood: 3, inherent_impact: 3,
  });
  const [error, setError] = useState<string | null>(null);

  const { data, isLoading } = useQuery({
    queryKey: ["risks", status],
    queryFn: () => api.risks({ status: status || undefined }),
  });

  const create = useMutation({
    mutationFn: () => api.createRisk(form as never),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ["risks"] });
      qc.invalidateQueries({ queryKey: ["dashboard"] });
      setAdding(false);
      setForm({ title: "", category: "", inherent_likelihood: 3, inherent_impact: 3 });
      setError(null);
    },
    onError: (e: ApiError) => {
      // Surface the server's field errors rather than a generic failure: the
      // residual-exceeds-inherent rule is a real thing a user needs told.
      setError(e.details ? Object.entries(e.details)
        .map(([f, m]) => `${f} ${m.join(", ")}`).join("; ") : e.message);
    },
  });

  return (
    <>
      <div className="pagehead">
        <div>
          <h1>Risk register</h1>
          <p>Ordered by effective score — residual where assessed, inherent where not</p>
        </div>
        {!readOnly && (
          <button className="primary" onClick={() => setAdding((v) => !v)}>
            {adding ? "Cancel" : "Add risk"}
          </button>
        )}
      </div>

      {adding && (
        <div className="card" style={{ marginBottom: 10 }}>
          <h3>New risk</h3>
          <div className="grid cols-2">
            <div className="field">
              <label htmlFor="r-title">Title</label>
              <input id="r-title" value={form.title}
                onChange={(e) => setForm({ ...form, title: e.target.value })} />
            </div>
            <div className="field">
              <label htmlFor="r-cat">Category</label>
              <input id="r-cat" value={form.category}
                onChange={(e) => setForm({ ...form, category: e.target.value })} />
            </div>
            <div className="field">
              <label htmlFor="r-l">Inherent likelihood (1–5)</label>
              <select id="r-l" value={form.inherent_likelihood}
                onChange={(e) => setForm({ ...form, inherent_likelihood: +e.target.value })}>
                {[1, 2, 3, 4, 5].map((n) => <option key={n} value={n}>{n}</option>)}
              </select>
            </div>
            <div className="field">
              <label htmlFor="r-i">Inherent impact (1–5)</label>
              <select id="r-i" value={form.inherent_impact}
                onChange={(e) => setForm({ ...form, inherent_impact: +e.target.value })}>
                {[1, 2, 3, 4, 5].map((n) => <option key={n} value={n}>{n}</option>)}
              </select>
            </div>
          </div>
          <button className="primary" disabled={!form.title || create.isPending}
            onClick={() => create.mutate()}>
            {create.isPending ? "Saving…" : "Save risk"}
          </button>
          {error && <p className="error">{error}</p>}
        </div>
      )}

      <div className="toolbar">
        <select value={status} onChange={(e) => setStatus(e.target.value)}
          aria-label="Filter by status">
          <option value="">All statuses</option>
          {["open", "treated", "accepted", "closed"].map((s) => (
            <option key={s} value={s}>{s}</option>
          ))}
        </select>
      </div>

      <div className="card" style={{ padding: "12px 4px" }}>
        {isLoading ? (
          <div className="state">Loading…</div>
        ) : (
          <table>
            <thead>
              <tr>
                <th>Ref</th><th>Risk</th><th>Band</th>
                <th className="num">Inherent</th><th className="num">Residual</th>
                <th>Treatment</th><th>Status</th><th>Owner</th>
              </tr>
            </thead>
            <tbody>
              {data?.risks.map((r) => (
                <tr key={r.id}>
                  <td className="mono">{r.reference}</td>
                  <td>{r.title}</td>
                  <td><Badge value={r.band} /></td>
                  <td className="num">{r.inherent.score ?? "—"}</td>
                  <td className="num">
                    {r.residual.score ?? <span className="muted">not assessed</span>}
                  </td>
                  <td className="muted">{r.treatment}</td>
                  <td className="muted">{r.status}</td>
                  <td className="muted">{r.owner?.name ?? "—"}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
        {data?.risks.length === 0 && <div className="state">No risks recorded.</div>}
      </div>
    </>
  );
}
