import { useState } from "react";
import { useMutation } from "@tanstack/react-query";
import { api, token } from "../api/client";
import { useAuth } from "../auth/AuthContext";

const MINIMUM = 12;

/**
 * Changing your own password.
 *
 * Every role can reach this, including the read-only auditor: their account
 * is theirs even though the compliance record is not.
 */
export function Account() {
  const { user } = useAuth();
  const [current, setCurrent] = useState("");
  const [replacement, setReplacement] = useState("");
  const [confirm, setConfirm] = useState("");
  const [done, setDone] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const change = useMutation({
    mutationFn: () => api.changePassword(current, replacement),
    onSuccess: (res) => {
      // Every other session is refused from here on. This one carries on
      // with the token the server issued after the change.
      token.set(res.token);
      setCurrent(""); setReplacement(""); setConfirm("");
      setError(null); setDone(true);
    },
    onError: (e: Error) => { setError(e.message); setDone(false); },
  });

  const tooShort = replacement.length > 0 && replacement.length < MINIMUM;
  const mismatch = confirm.length > 0 && confirm !== replacement;
  const sameAsOld = replacement.length > 0 && replacement === current;
  const ready = replacement.length >= MINIMUM && !mismatch && !sameAsOld && current.length > 0;

  return (
    <>
      <header className="mb-6">
        <h1 className="text-2xl font-semibold tracking-tight">Your account</h1>
        <p className="mt-1 max-w-2xl text-sm text-slate-600 dark:text-slate-400">
          Signed in as {user?.name} ({user?.email}) with the {user?.role} role.
        </p>
      </header>

      {done && (
        <div className="callout-info mb-4">
          <strong>Password changed.</strong> Anywhere else you were signed in
          has been signed out. This window stays open.
        </div>
      )}
      {error && <div className="callout-bad mb-4">{error}</div>}

      <form
        className="card max-w-md"
        onSubmit={(e) => { e.preventDefault(); change.mutate(); }}
      >
        <h2 className="mb-1 text-sm font-semibold">Change your password</h2>
        <p className="mb-4 text-xs text-slate-500 dark:text-slate-400">
          Changing it signs out every other device. You will stay signed in here.
        </p>

        <div className="space-y-4">
          <div>
            <label className="label" htmlFor="pw-current">Current password</label>
            <input
              id="pw-current" className="field" type="password" required
              value={current} onChange={(e) => setCurrent(e.target.value)}
              autoComplete="current-password"
            />
            <p className="hint">
              Required even though you are signed in, so that an unlocked
              screen is not enough to take the account.
            </p>
          </div>

          <div>
            <label className="label" htmlFor="pw-new">New password</label>
            <input
              id="pw-new" className="field" type="password" required
              value={replacement} onChange={(e) => setReplacement(e.target.value)}
              autoComplete="new-password"
              aria-describedby="pw-new-hint"
              aria-invalid={tooShort || sameAsOld}
            />
            <p id="pw-new-hint" className={
              tooShort || sameAsOld
                ? "mt-1 text-xs text-rose-600 dark:text-rose-400"
                : "hint"
            }>
              {sameAsOld
                ? "This is your current password."
                : tooShort
                  ? `${MINIMUM - replacement.length} more character${
                      MINIMUM - replacement.length === 1 ? "" : "s"} needed.`
                  : `At least ${MINIMUM} characters. Length matters more than symbols.`}
            </p>
          </div>

          <div>
            <label className="label" htmlFor="pw-confirm">Confirm new password</label>
            <input
              id="pw-confirm" className="field" type="password" required
              value={confirm} onChange={(e) => setConfirm(e.target.value)}
              autoComplete="new-password" aria-invalid={mismatch}
            />
            {mismatch && (
              <p className="mt-1 text-xs text-rose-600 dark:text-rose-400">
                These do not match.
              </p>
            )}
          </div>
        </div>

        <button className="btn-primary mt-5 w-full" disabled={!ready || change.isPending}>
          {change.isPending ? "Changing…" : "Change password"}
        </button>
      </form>
    </>
  );
}
