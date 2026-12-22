import { createContext, useCallback, useContext, useMemo, useState } from "react";
import type { ReactNode } from "react";
import { useQuery } from "@tanstack/react-query";
import { api, storedUser, token } from "../api/client";
import type { SessionUser } from "../api/types";

interface AuthValue {
  user: SessionUser | null;
  signIn: (tenant: string, email: string, password: string) => Promise<void>;
  signOut: () => void;
  /** Mirrors the server's auditor policy, and the licence. The server is
   *  the enforcement; this only decides whether to render a control that
   *  would be refused. Offering a button that cannot work is a dead end. */
  readOnly: boolean;
  /** Read-only because of the licence rather than the person's role, which
   *  needs a different explanation: renew, not ask an administrator. */
  licenceRestricted: boolean;
}

const AuthContext = createContext<AuthValue | null>(null);

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<SessionUser | null>(() =>
    token.get() ? storedUser.get() : null,
  );

  const signIn = useCallback(async (tenant: string, email: string, password: string) => {
    const res = await api.login(tenant, email, password);
    token.set(res.token);
    storedUser.set(res.user);
    setUser(res.user);
  }, []);

  const signOut = useCallback(() => {
    token.clear();
    setUser(null);
  }, []);

  // Shares its cache with the banner in the layout, so this is one request
  // per session rather than one per component that asks.
  const { data: licence } = useQuery({
    queryKey: ["licence"],
    queryFn: api.licence,
    enabled: user !== null,
    staleTime: 5 * 60 * 1000,
    retry: false,
  });

  const licenceRestricted = licence?.state === "restricted";

  const value = useMemo<AuthValue>(
    () => ({
      user, signIn, signOut, licenceRestricted,
      readOnly: user?.role === "auditor" || licenceRestricted,
    }),
    [user, signIn, signOut, licenceRestricted],
  );

  return <AuthContext value={value}>{children}</AuthContext>;
}

export function useAuth() {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error("useAuth must be used inside AuthProvider");
  return ctx;
}
