import type {
  AdoptionPage,
  AuditPage,
  ChainStatus,
  ControlAdoption,
  Dashboard,
  EvidencePage,
  FrameworkSummary,
  LicenceStatus,
  ManagedUser,
  Risk,
  SessionUser,
  UserPage,
} from "./types";

const BASE = import.meta.env.VITE_API_URL ?? "http://127.0.0.1:3999";

const TOKEN_KEY = "baseline.token";
const USER_KEY = "baseline.user";

export class ApiError extends Error {
  // Fields are declared and assigned explicitly rather than as constructor
  // parameter properties: this project builds with `erasableSyntaxOnly`, so
  // TypeScript syntax that emits runtime code is not available.
  readonly status: number;
  readonly details?: Record<string, string[]>;

  constructor(
    status: number,
    message: string,
    details?: Record<string, string[]>,
  ) {
    super(message);
    this.name = "ApiError";
    this.status = status;
    this.details = details;
  }
}

export const token = {
  get: () => localStorage.getItem(TOKEN_KEY),
  set: (t: string) => localStorage.setItem(TOKEN_KEY, t),
  clear: () => {
    localStorage.removeItem(TOKEN_KEY);
    localStorage.removeItem(USER_KEY);
  },
};

export const storedUser = {
  get: (): SessionUser | null => {
    const raw = localStorage.getItem(USER_KEY);
    return raw ? (JSON.parse(raw) as SessionUser) : null;
  },
  set: (u: SessionUser) => localStorage.setItem(USER_KEY, JSON.stringify(u)),
};

async function request<T>(path: string, init: RequestInit = {}): Promise<T> {
  const bearer = token.get();
  const res = await fetch(`${BASE}/api/v1${path}`, {
    ...init,
    headers: {
      "Content-Type": "application/json",
      ...(bearer ? { Authorization: `Bearer ${bearer}` } : {}),
      ...init.headers,
    },
  });

  if (res.status === 401) {
    // The token is gone or expired. Clearing it here means every caller does
    // not have to handle re-authentication separately.
    token.clear();
    throw new ApiError(401, "Your session has expired. Sign in again.");
  }

  if (!res.ok) {
    const body = await res.json().catch(() => ({}));

    // A licence restriction carries its explanation in `message`; `error` is
    // the machine-readable code. Showing the code would tell somebody their
    // change failed without telling them it is a renewal, not a permission.
    if (res.status === 402 && body.message) {
      throw new ApiError(402, body.message);
    }

    throw new ApiError(res.status, body.error ?? res.statusText, body.details);
  }

  return res.status === 204 ? (undefined as T) : ((await res.json()) as T);
}

export const api = {
  login: (tenant: string, email: string, password: string) =>
    request<{ token: string; user: SessionUser }>("/sessions", {
      method: "POST",
      body: JSON.stringify({ tenant, email, password }),
    }),

  dashboard: () => request<Dashboard>("/dashboard"),

  risks: (params: { status?: string; above?: number } = {}) => {
    const q = new URLSearchParams(
      Object.entries(params).filter(([, v]) => v != null)
        .map(([k, v]) => [k, String(v)]),
    );
    return request<{ risks: Risk[] }>(`/risks${q.size ? `?${q}` : ""}`);
  },

  risk: (id: number) => request<{ risk: Risk }>(`/risks/${id}`),

  createRisk: (risk: Partial<Risk> & { title: string }, controlIds: number[] = []) =>
    request<{ risk: Risk }>("/risks", {
      method: "POST",
      body: JSON.stringify({ risk, control_adoption_ids: controlIds }),
    }),

  updateRisk: (id: number, risk: Record<string, unknown>) =>
    request<{ risk: Risk }>(`/risks/${id}`, {
      method: "PATCH",
      body: JSON.stringify({ risk }),
    }),

  adoptions: (
    params: { framework?: string; status?: string; category?: string; page?: number } = {},
  ) => {
    const q = new URLSearchParams();
    if (params.framework) q.set("framework", params.framework);
    if (params.status) q.set("status", params.status);
    if (params.category) q.set("category", params.category);
    if (params.page && params.page > 1) q.set("page", String(params.page));
    return request<AdoptionPage>(`/control_adoptions${q.size ? `?${q}` : ""}`);
  },

  updateAdoption: (id: number, control_adoption: Record<string, unknown>) =>
    request<{ adoption: ControlAdoption }>(`/control_adoptions/${id}`, {
      method: "PATCH",
      body: JSON.stringify({ control_adoption }),
    }),

  evidences: (
    params: {
      live?: boolean; expiring_within?: number;
      verdict?: "problems"; page?: number;
    } = {},
  ) => {
    const q = new URLSearchParams();
    if (params.live) q.set("live", "true");
    if (params.expiring_within) q.set("expiring_within", String(params.expiring_within));
    if (params.verdict) q.set("verdict", params.verdict);
    if (params.page && params.page > 1) q.set("page", String(params.page));
    return request<EvidencePage>(`/evidences${q.size ? `?${q}` : ""}`);
  },

  licence: () => request<LicenceStatus>("/licence"),

  enterLicence: (key: string) =>
    request<LicenceStatus>("/licence", {
      method: "PATCH",
      body: JSON.stringify({ licence: { key } }),
    }),

  audit: (params: Record<string, string | number | undefined> = {}) => {
    const q = new URLSearchParams();
    Object.entries(params).forEach(([k, v]) => {
      if (v !== undefined && v !== "") q.set(k, String(v));
    });
    const qs = q.toString();
    return request<AuditPage>(`/audit${qs ? `?${qs}` : ""}`);
  },

  verifyChain: () => request<ChainStatus>("/audit/verify"),

  changePassword: (current: string, replacement: string) =>
    request<{ token: string }>("/password", {
      method: "PATCH",
      body: JSON.stringify({ password: { current, replacement } }),
    }),

  users: (params: { page?: number; q?: string } = {}) => {
    const q = new URLSearchParams();
    if (params.page && params.page > 1) q.set("page", String(params.page));
    if (params.q) q.set("q", params.q);
    const qs = q.toString();
    return request<UserPage>(`/users${qs ? `?${qs}` : ""}`);
  },

  inviteUser: (body: { name: string; email: string; role: string; password: string }) =>
    request<{ user: ManagedUser }>("/users", {
      method: "POST",
      body: JSON.stringify({ user: body }),
    }),

  updateUser: (id: number, body: { role?: string; active?: boolean }) =>
    request<{ user: ManagedUser }>(`/users/${id}`, {
      method: "PATCH",
      body: JSON.stringify({ user: body }),
    }),

  frameworks: () => request<{ frameworks: FrameworkSummary[] }>("/frameworks"),
};

export const iso = {
  readiness: () => request<import("./types").Readiness>("/iso/readiness"),
  soa: () => request<import("./types").Soa>("/iso/soa"),
  clauses: () =>
    request<{ clauses: import("./types").Clause[] }>("/iso/clauses"),
  updateClause: (code: string, status: string) =>
    request<{ code: string; status: string }>(`/iso/clauses/${code}`, {
      method: "PATCH",
      body: JSON.stringify({ clause_adoption: { status } }),
    }),
};

export const connectors = {
  list: () =>
    request<{
      connectors: import("./types").ConnectorSummary[];
      stale_count: number;
    }>("/connectors"),
};
