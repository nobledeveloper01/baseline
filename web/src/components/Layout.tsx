import { NavLink, Outlet } from "react-router-dom";
import { useAuth } from "../auth/AuthContext";
import { LicenceBanner } from "./LicenceBanner";
import { useTheme } from "../theme/ThemeContext";

/**
 * Navigation grouped by the question each page answers, rather than one flat
 * list. "Where do we stand" is a different kind of question from "what is
 * the evidence", and a flat list of eight items makes a reader re-read all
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
      { to: "/audit", label: "Audit log" },
    ],
  },
];

function ThemeToggle() {
  const { theme, toggle } = useTheme();
  const next = theme === "dark" ? "light" : "dark";
  return (
    <button
      onClick={toggle}
      className="btn-ghost w-full"
      aria-label={`Switch to ${next} theme`}
      title={`Switch to ${next} theme`}
    >
      {theme === "dark" ? <SunIcon /> : <MoonIcon />}
      <span className="text-xs">{theme === "dark" ? "Light" : "Dark"}</span>
    </button>
  );
}

export function Layout() {
  const { user, signOut } = useAuth();

  // The admin area is hidden from people who cannot use it. The server
  // refuses them regardless; this stops the interface offering a dead end.
  //
  // The licence is the exception: everyone can read it, because the banner
  // that appears when it needs attention appears for everyone, and a link
  // from it to a page they cannot open would be worse than no link.
  const nav = [
    ...NAV,
    {
      group: "Administration",
      items: [
        ...(user?.role === "admin"
          ? [{ to: "/admin", label: "People & access" }]
          : []),
        { to: "/licence", label: "Licence" },
      ],
    },
  ];

  return (
    <div className="min-h-dvh app-wash">
      {/* The width cap belongs on the content, not on the shell. Capping the
          flex container centred the whole thing on a wide display, so the
          sidebar floated in from the left edge with background either side. */}
      <div className="flex">
        <nav
          className="sticky top-0 hidden h-dvh w-60 shrink-0 flex-col border-r
                     border-slate-200 bg-white/70 px-3 py-5 backdrop-blur-xl
                     dark:border-white/10 dark:bg-slate-900/50 lg:flex"
          aria-label="Main"
        >
          <div className="mb-7 flex items-center gap-2.5 px-2">
            <span
              className="grid h-8 w-8 place-items-center rounded-lg bg-brand-600
                         text-sm font-bold text-white shadow-sm shadow-brand-600/30"
              aria-hidden="true"
            >
              B
            </span>
            <span className="text-[15px] font-semibold tracking-tight">Baseline</span>
          </div>

          <div className="flex-1 space-y-6 overflow-y-auto">
            {nav.map((section) => (
              <div key={section.group}>
                <div className="mb-1.5 px-3 text-[10px] font-semibold uppercase
                                tracking-[0.12em] text-slate-400 dark:text-slate-500">
                  {section.group}
                </div>
                {section.items.map((item) => (
                  <NavLink
                    key={item.to}
                    to={item.to}
                    end={"end" in item ? (item.end as boolean) : undefined}
                    className={({ isActive }) =>
                      [
                        "flex items-center gap-2.5 rounded-lg px-3 py-2 text-sm",
                        "transition-colors",
                        isActive
                          ? "bg-brand-50 font-medium text-brand-700 dark:bg-brand-500/15 dark:text-brand-300"
                          : "text-slate-600 hover:bg-slate-100 hover:text-slate-900 dark:text-slate-400 dark:hover:bg-white/5 dark:hover:text-white",
                      ].join(" ")
                    }
                  >
                    {({ isActive }) => (
                      <>
                        {/* A shape as well as a colour, so the active item is
                            not identified by hue alone. */}
                        <span
                          className={`h-1.5 w-1.5 shrink-0 rounded-full ${
                            isActive ? "bg-brand-500" : "bg-slate-300 dark:bg-slate-600"
                          }`}
                          aria-hidden="true"
                        />
                        {item.label}
                      </>
                    )}
                  </NavLink>
                ))}
              </div>
            ))}
          </div>

          <div className="mt-4 space-y-2 border-t border-slate-200 pt-4 dark:border-white/10">
            {/* The person's own name is the way into their own account,
                which is where people look for it. */}
            <NavLink
              to="/account"
              className={({ isActive }) =>
                `block rounded-lg px-2 py-1.5 transition-colors ${
                  isActive
                    ? "bg-brand-50 dark:bg-brand-500/15"
                    : "hover:bg-slate-100 dark:hover:bg-white/5"
                }`
              }
            >
              <div className="truncate text-sm font-medium">{user?.name}</div>
              <div className="truncate text-xs text-slate-500 dark:text-slate-400">
                {user?.role}
                {user?.role === "auditor" && " \u00b7 read only"}
              </div>
            </NavLink>
            <ThemeToggle />
            <button onClick={signOut} className="btn-ghost w-full text-xs">
              Sign out
            </button>
          </div>
        </nav>

        {/* The sidebar is desktop-only; narrow screens get the same links as
            a horizontal strip rather than nothing. */}
        <div className="min-w-0 flex-1">
          <div className="flex items-center gap-2 overflow-x-auto border-b border-slate-200
                          bg-white/70 px-4 py-2 backdrop-blur dark:border-white/10
                          dark:bg-slate-900/50 lg:hidden">
            <span className="mr-1 font-semibold">Baseline</span>
            {nav.flatMap((s) => s.items).map((item) => (
              <NavLink
                key={item.to}
                to={item.to}
                end={"end" in item ? (item.end as boolean) : undefined}
                className={({ isActive }) =>
                  `whitespace-nowrap rounded-lg px-2.5 py-1.5 text-xs ${
                    isActive
                      ? "bg-brand-50 font-medium text-brand-700 dark:bg-brand-500/15 dark:text-brand-300"
                      : "text-slate-600 dark:text-slate-400"
                  }`
                }
              >
                {item.label}
              </NavLink>
            ))}
          </div>

          <LicenceBanner />

          {/* Capped so prose does not run to absurd line lengths, but wide
              enough that a 2560px display does not leave a visible void
              between the sidebar and the content. Tables want the room. */}
          <main className="mx-auto w-full max-w-[1800px] px-5 py-6 sm:px-8 sm:py-8">
            <Outlet />
          </main>
        </div>
      </div>
    </div>
  );
}

function SunIcon() {
  return (
    <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor"
         strokeWidth="2" strokeLinecap="round" aria-hidden="true">
      <circle cx="12" cy="12" r="4" />
      <path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4" />
    </svg>
  );
}

function MoonIcon() {
  return (
    <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor"
         strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d="M21 12.8A9 9 0 1 1 11.2 3a7 7 0 0 0 9.8 9.8z" />
    </svg>
  );
}
