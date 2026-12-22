import { NavLink, Outlet } from "react-router-dom";
import { useAuth } from "../auth/AuthContext";

/**
 * Navigation grouped by the question each page answers, rather than one flat
 * list. "Where do we stand" is a different kind of question from "what is
 * the evidence", and a flat list of seven items makes a reader re-read all
 * of them every time.
 */
const NAV = [
  {
    group: "Position",
    items: [
      { to: "/", label: "Dashboard", end: true },
      { to: "/readiness", label: "Readiness" },
    ],
  },
  {
    group: "The standard",
    items: [
      { to: "/clauses", label: "Management system" },
      { to: "/controls", label: "Controls" },
    ],
  },
  {
    group: "The proof",
    items: [
      { to: "/evidence", label: "Evidence" },
      { to: "/sources", label: "Evidence sources" },
      { to: "/risks", label: "Risks" },
    ],
  },
];

export function Layout() {
  const { user, signOut, readOnly } = useAuth();

  return (
    <div className="shell">
      <nav className="sidebar">
        <div className="brand">
          <span className="brand-dot" aria-hidden="true" />
          <span>Base<span>line</span></span>
        </div>

        {NAV.map((section) => (
          <div key={section.group}>
            <div className="navgroup">{section.group}</div>
            {section.items.map((item) => (
              <NavLink
                key={item.to}
                to={item.to}
                end={item.end}
                className={({ isActive }) => `navlink${isActive ? " active" : ""}`}
              >
                <span className="dot" aria-hidden="true" />
                {item.label}
              </NavLink>
            ))}
          </div>
        ))}

        <div className="sidefoot">
          <div style={{ fontSize: "var(--t-xs)", marginBottom: 9, lineHeight: 1.45 }}>
            <div style={{ color: "var(--text)", fontWeight: 500 }}>{user?.name}</div>
            <div style={{ color: "var(--text-faint)" }}>
              {readOnly ? "Auditor — read only" : user?.role}
            </div>
          </div>
          <button onClick={signOut} style={{ width: "100%" }}>Sign out</button>
        </div>
      </nav>

      <main className="main"><Outlet /></main>
    </div>
  );
}
