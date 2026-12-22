/**
 * Tone is derived from the value, never passed in, so the same status cannot
 * be green on one page and amber on another.
 */
const TONE: Record<string, "ok" | "warn" | "bad" | "neutral"> = {
  implemented: "ok", verified: "ok", established: "ok", reporting: "ok",
  active: "ok", admin: "ok", low: "ok", equivalent: "ok", satisfies: "ok",

  partial: "warn", in_progress: "warn", medium: "warn", moderate: "warn",
  stale: "warn", contributor: "warn", supports: "warn",

  not_implemented: "bad", not_started: "bad", high: "bad", critical: "bad",
  missing: "bad", orphaned: "bad", overdue: "bad", inactive: "bad",
  stopped_reporting: "bad",

  not_applicable: "neutral", auditor: "neutral", evidences: "neutral",
};

// Written out in full rather than composed as `badge-${tone}`. Tailwind
// generates only the class names it can see as literal strings in the
// source, so an interpolated name compiles to nothing at all: the badge
// renders with a bare border and no colour.
const CLASS = {
  ok: "badge badge-ok",
  warn: "badge badge-warn",
  bad: "badge badge-bad",
  neutral: "badge badge-neutral",
} as const;

export function Badge({ value, label }: { value: string; label?: string }) {
  return (
    <span className={CLASS[TONE[value] ?? "neutral"]}>
      {label ?? value.replace(/_/g, " ")}
    </span>
  );
}

export function YesNo({ value, yes, no }: { value: boolean; yes: string; no: string }) {
  return <span className={`badge ${value ? "badge-ok" : "badge-bad"}`}>{value ? yes : no}</span>;
}
