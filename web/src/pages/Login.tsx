import { useState } from "react";
import { useAuth } from "../auth/AuthContext";

export function Login() {
  const { signIn } = useAuth();
  const [tenant, setTenant] = useState("northwind-health");
  const [email, setEmail] = useState("admin@northwind-health.test");
  const [password, setPassword] = useState("demo-password");
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError(null);
    try {
      await signIn(tenant, email, password);
    } catch {
      // Deliberately one message, matching the server. Telling the user which
      // part was wrong tells anyone which organisations and accounts exist.
      setError("Those credentials were not accepted.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="login">
      <form onSubmit={submit}>
        <div className="card">
          <h1>Base<span style={{ color: "var(--accent)" }}>line</span></h1>
          <p style={{ marginBottom: 18 }}>Risk and controls register</p>

          <div className="field">
            <label htmlFor="tenant">Organisation</label>
            <input id="tenant" value={tenant} autoComplete="organization"
              onChange={(e) => setTenant(e.target.value)} required />
          </div>
          <div className="field">
            <label htmlFor="email">Email</label>
            <input id="email" type="email" value={email} autoComplete="username"
              onChange={(e) => setEmail(e.target.value)} required />
          </div>
          <div className="field">
            <label htmlFor="password">Password</label>
            <input id="password" type="password" value={password}
              autoComplete="current-password"
              onChange={(e) => setPassword(e.target.value)} required />
          </div>

          <button className="primary" type="submit" disabled={busy}
            style={{ width: "100%", marginTop: 6 }}>
            {busy ? "Signing in…" : "Sign in"}
          </button>

          {error && <p className="error">{error}</p>}

          <p className="hint">
            Seeded accounts, password <code>demo-password</code>:<br />
            <code>admin@northwind-health.test</code> — full access<br />
            <code>auditor@northwind-health.test</code> — read only<br />
            <code>admin@kestrel-payments.test</code> — a second tenant
          </p>
        </div>
      </form>
    </div>
  );
}
