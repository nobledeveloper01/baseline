import { BrowserRouter, Navigate, Route, Routes } from "react-router-dom";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { AuthProvider, useAuth } from "./auth/AuthContext";
import { Layout } from "./components/Layout";
import { Login } from "./pages/Login";
import { Dashboard } from "./pages/Dashboard";
import { Controls } from "./pages/Controls";
import { Admin } from "./pages/Admin";
import { Account } from "./pages/Account";
import { AuditLog } from "./pages/AuditLog";
import { Licence } from "./pages/Licence";
import { Risks } from "./pages/Risks";
import { EvidencePage } from "./pages/EvidencePage";
import { Readiness } from "./pages/Readiness";
import { Clauses } from "./pages/Clauses";
import { Connectors } from "./pages/Connectors";

const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      staleTime: 30_000,
      // A 401 means the token is gone; retrying cannot help and only delays
      // the redirect to the login screen.
      retry: (count, error) =>
        (error as { status?: number }).status === 401 ? false : count < 2,
    },
  },
});

function Routed() {
  const { user } = useAuth();
  if (!user) return <Login />;

  return (
    <Routes>
      <Route element={<Layout />}>
        <Route index element={<Dashboard />} />
        <Route path="licence" element={<Licence />} />
        <Route path="audit" element={<AuditLog />} />
        <Route path="account" element={<Account />} />
        <Route path="admin" element={<Admin />} />
        <Route path="controls" element={<Controls />} />
        <Route path="risks" element={<Risks />} />
        <Route path="evidence" element={<EvidencePage />} />
        <Route path="readiness" element={<Readiness />} />
        <Route path="clauses" element={<Clauses />} />
        <Route path="sources" element={<Connectors />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Route>
    </Routes>
  );
}

export default function App() {
  return (
    <QueryClientProvider client={queryClient}>
      <AuthProvider>
        <BrowserRouter><Routed /></BrowserRouter>
      </AuthProvider>
    </QueryClientProvider>
  );
}
