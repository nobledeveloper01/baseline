import { useEffect, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "../api/client";
import { Badge } from "../components/Badge";
import { useAuth } from "../auth/AuthContext";
import { Pager } from "../components/Pager";
import type { ManagedUser, Role } from "../api/types";

/**
 * Who can see and change the compliance record.
 *
 * Access is withdrawn by deactivating rather than deleting, because audit
 * events name the person who made each change and a record whose actor has
 * been erased is worth less than one that names someone who no longer has
 * access.
 */
export function Admin() {
  const { user } = useAuth();
  const qc = useQueryClient();
  const [inviting, setInviting] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const [page, setPage] = useState(1);
  const [search, setSearch] = useState("");
  // Debounced so a search does not fire a request per keystroke.
  const [query, setQuery] = useState("");
  useEffect(() => {
    const t = setTimeout(() => { setQuery(search); setPage(1); }, 250);
    return () => clearTimeout(t);
  }, [search]);

  const { data, isLoading } = useQuery({
    queryKey: ["users", page, query],
    queryFn: () => api.users({ page, q: query }),
    placeholderData: (previous) => previous,
  });

  const update = useMutation({
    mutationFn: ({ id, ...body }: { id: number; role?: string; active?: boolean }) =>
      api.updateUser(id, body),
    onSuccess: () => { setError(null); qc.invalidateQueries({ queryKey: ["users"] }); },
    onError: (e: Error) => setError(e.message),
  });

  if (user?.role !== "admin") {
    return (
      <div className="callout-warn">
        Only an administrator can manage access. The server enforces this; this
        page is hidden from other roles rather than relied upon to protect it.
      </div>
    );
  }

  const users = data?.users ?? [];
  const admins = data?.summary.administrators ?? 0;

  return (
    <>
      <header className="mb-6 flex flex-wrap items-start justify-between gap-4">
        <div>
          <h1 className="text-2xl font-semibold tracking-tight">People &amp; access</h1>
          <p className="mt-1 max-w-2xl text-sm text-slate-600 dark:text-slate-400">
            Every change on this page is written to the audit log. Who could
            see the record, and when, is itself an audit question.
          </p>
        </div>
        <button className="btn-primary" onClick={() => setInviting((v) => !v)}>
          {inviting ? "Cancel" : "Add person"}
        </button>
      </header>

      {error && <div className="callout-bad mb-4">{error}</div>}

      {admins === 1 && (
        <div className="callout-warn mb-4">
          <strong>One administrator.</strong> If this account is lost, nobody
          can grant access again. Promote a second person before you need to.
        </div>
      )}

      {inviting && (
        <InviteForm
          roles={data?.roles ?? []}
          onDone={() => { setInviting(false); qc.invalidateQueries({ queryKey: ["users"] }); }}
          onError={setError}
        />
      )}

      <div className="grid gap-4 sm:grid-cols-3 mb-5">
        <Tile label="People" value={data?.summary.people ?? 0} note="with an account" />
        <Tile label="Active" value={data?.summary.active ?? 0} note="can sign in today" />
        <Tile label="Administrators" value={admins} note="can manage access" />
      </div>

      <div className="toolbar">
        <input
          className="field max-w-xs"
          type="search"
          placeholder="Search by name or email"
          aria-label="Search people"
          value={search}
          onChange={(e) => setSearch(e.target.value)}
        />
        {query && (
          <button className="btn-ghost text-xs" onClick={() => setSearch("")}>
            Clear
          </button>
        )}
      </div>

      <div className="card card-flush overflow-hidden">
        {isLoading ? (
          <div className="p-10 text-center text-sm text-slate-500">Loading…</div>
        ) : (
          <div className="overflow-x-auto">
            <table className="data">
              <thead>
                <tr>
                  <th>Person</th>
                  <th className="w-44">Role</th>
                  <th className="w-32">Status</th>
                  <th className="hidden w-32 md:table-cell">Last seen</th>
                  <th className="w-28 text-right">Access</th>
                </tr>
              </thead>
              <tbody>
                {users.length === 0 ? (
                  <tr>
                    <td colSpan={5} className="state">
                      Nobody matches that search.
                    </td>
                  </tr>
                ) : users.map((u) => (
                  <Row key={u.id} user={u} roles={data?.roles ?? []}
                       pending={update.isPending} onChange={update.mutate} />
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>

      {data && (
        <Pager page={data.page} pages={data.pages} total={data.total}
               perPage={data.per_page} label="people" onPage={setPage} />
      )}

      <div className="mt-5 grid gap-3 sm:grid-cols-3">
        {(data?.roles ?? []).map((r) => (
          <div key={r.value} className="card p-4">
            <Badge value={r.value} />
            <p className="mt-2 text-xs leading-relaxed text-slate-600 dark:text-slate-400">
              {r.description}
            </p>
          </div>
        ))}
      </div>
    </>
  );
}

function Tile({ label, value, note }: { label: string; value: number; note: string }) {
  return (
    <div className="tile">
      <div className="text-[11px] font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400">
        {label}
      </div>
      <div className="mt-1 text-3xl font-semibold tracking-tight">{value}</div>
      <div className="mt-1 text-xs text-slate-500 dark:text-slate-400">{note}</div>
    </div>
  );
}

function Row({ user, roles, pending, onChange }: {
  user: ManagedUser;
  roles: { value: Role; description: string }[];
  pending: boolean;
  onChange: (v: { id: number; role?: string; active?: boolean }) => void;
}) {
  return (
    <tr className={user.active ? "" : "opacity-55"}>
      <td>
        <div className="font-medium">
          {user.name}
          {user.is_you && (
            <span className="ml-2 text-xs font-normal text-slate-500">you</span>
          )}
        </div>
        <div className="text-xs text-slate-500 dark:text-slate-400">{user.email}</div>
      </td>
      <td>
        {/* Your own role is shown, not offered: changing it is how an
            organisation locks itself out. */}
        {user.is_you ? (
          <Badge value={user.role} />
        ) : (
          <select
            className="field"
            value={user.role}
            disabled={pending}
            aria-label={`Role for ${user.name}`}
            onChange={(e) => onChange({ id: user.id, role: e.target.value })}
          >
            {roles.map((r) => (
              <option key={r.value} value={r.value}>{r.value}</option>
            ))}
          </select>
        )}
      </td>
      <td>
        <Badge value={user.active ? "active" : "inactive"} />
      </td>
      <td className="hidden text-xs text-slate-500 md:table-cell dark:text-slate-400">
        {user.last_seen_at ? new Date(user.last_seen_at).toLocaleDateString() : "never"}
      </td>
      <td className="text-right">
        {user.is_you ? (
          <span className="text-xs text-slate-400">—</span>
        ) : user.active ? (
          <button className="btn-danger text-xs" disabled={pending}
                  onClick={() => onChange({ id: user.id, active: false })}>
            Revoke
          </button>
        ) : (
          <button className="btn-ghost text-xs" disabled={pending}
                  onClick={() => onChange({ id: user.id, active: true })}>
            Restore
          </button>
        )}
      </td>
    </tr>
  );
}

function InviteForm({ roles, onDone, onError }: {
  roles: { value: Role; description: string }[];
  onDone: () => void;
  onError: (m: string) => void;
}) {
  const [form, setForm] = useState({ name: "", email: "", role: "contributor", password: "" });

  const invite = useMutation({
    mutationFn: () => api.inviteUser(form),
    onSuccess: onDone,
    onError: (e: Error) => onError(e.message),
  });

  const set = (k: keyof typeof form) => (e: { target: { value: string } }) =>
    setForm((f) => ({ ...f, [k]: e.target.value }));

  return (
    <form
      className="card mb-5 p-5"
      onSubmit={(e) => { e.preventDefault(); invite.mutate(); }}
    >
      <h2 className="mb-4 text-sm font-semibold">Add someone to this organisation</h2>
      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
        <div>
          <label className="label" htmlFor="inv-name">Name</label>
          <input id="inv-name" className="field" required value={form.name}
                 onChange={set("name")} autoComplete="name" />
        </div>
        <div>
          <label className="label" htmlFor="inv-email">Email</label>
          <input id="inv-email" className="field" type="email" required value={form.email}
                 onChange={set("email")} autoComplete="email" />
        </div>
        <div>
          <label className="label" htmlFor="inv-role">Role</label>
          <select id="inv-role" className="field" value={form.role} onChange={set("role")}>
            {roles.map((r) => (
              <option key={r.value} value={r.value}>{r.value}</option>
            ))}
          </select>
        </div>
        <div>
          <label className="label" htmlFor="inv-pw">Starting password</label>
          <input id="inv-pw" className="field" type="password" required minLength={12}
                 value={form.password} onChange={set("password")}
                 autoComplete="new-password" />
          <p className="mt-1 text-[11px] text-slate-500 dark:text-slate-400">
            At least 12 characters. They should change it when they sign in.
          </p>
        </div>
      </div>
      <div className="mt-4 flex gap-2">
        <button className="btn-primary" disabled={invite.isPending}>
          {invite.isPending ? "Adding…" : "Add person"}
        </button>
      </div>
    </form>
  );
}
