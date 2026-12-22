import { createContext, useCallback, useContext, useMemo, useState } from "react";
import type { ReactNode } from "react";
import { api, storedUser, token } from "../api/client";
import type { SessionUser } from "../api/types";

interface AuthValue {
  user: SessionUser | null;
  signIn: (tenant: string, email: string, password: string) => Promise<void>;
  signOut: () => void;
  /** Mirrors the server's auditor policy. The server is the enforcement;
   *  this only decides whether to render a disabled control. */
  readOnly: boolean;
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

  const value = useMemo<AuthValue>(
    () => ({ user, signIn, signOut, readOnly: user?.role === "auditor" }),
    [user, signIn, signOut],
  );

  return <AuthContext value={value}>{children}</AuthContext>;
}

export function useAuth() {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error("useAuth must be used inside AuthProvider");
  return ctx;
}
