import { NavLink, Outlet } from "react-router-dom";
import { useAuth } from "../auth/AuthContext";

const NAV = [
  { to: "/", label: "Dashboard", end: true },
  { to: "/readiness", label: "Readiness" },
  { to: "/clauses", label: "Management system" },
  { to: "/controls", label: "Annex A controls" },
  { to: "/risks", label: "Risks" },
  { to: "/evidence", label: "Evidence" },
  { to: "/sources", label: "Evidence sources" },
];

export function Layout() {
  const { user, signOut, readOnly } = useAuth();

  return (
    <div className="shell">
      <nav className="sidebar">
        <div className="brand">Base<span>line</span></div>
        {NAV.map((item) => (
          <NavLink key={item.to} to={item.to} end={item.end}
            className={({ isActive }) => `navlink${isActive ? " active" : ""}`}>
            {item.label}
          </NavLink>
        ))}
        <div className="spacer" />
        <div style={{ padding: "8px", fontSize: "var(--t-xs)", color: "var(--text-faint)" }}>
          {user?.name}
          <br />
          {readOnly ? "Auditor — read only" : user?.role}
        </div>
        <button onClick={signOut} style={{ margin: "0 8px 4px" }}>Sign out</button>
      </nav>
      <main className="main"><Outlet /></main>
    </div>
  );
}
