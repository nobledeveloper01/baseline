/**
 * Status pills.
 *
 * The tone is derived from the value rather than passed in, so the same
 * status cannot appear green on one page and amber on another. Each badge
 * carries a dot as well as a colour — the dot is drawn by CSS from the text
 * colour — because colour alone is not a safe way to carry meaning.
 */
const TONE: Record<string, "ok" | "warn" | "bad" | "neutral"> = {
  // Control and clause status
  implemented: "ok",
  established: "ok",
  verified: "ok",
  partial: "warn",
  in_progress: "warn",
  not_implemented: "bad",
  not_started: "bad",
  not_applicable: "neutral",
  // Risk severity
  low: "ok",
  medium: "warn",
  moderate: "warn",
  high: "bad",
  critical: "bad",
  // Evidence and connector state
  live: "ok",
  healthy: "ok",
  unverifiable: "warn",
  stale: "warn",
  expired: "bad",
  orphaned: "bad",
  missing: "bad",
  disabled: "neutral",
  never_run: "neutral",
  // Crosswalk relations
  equivalent: "ok",
  supports: "neutral",
  evidences: "neutral",
  satisfies: "ok",
};

export function Badge({ value, label }: { value: string; label?: string }) {
  const tone = TONE[value] ?? "neutral";
  return (
    <span className={`badge ${tone}`}>{label ?? value.replace(/_/g, " ")}</span>
  );
}

export function YesNo({ value, yes = "yes", no = "no" }:
  { value: boolean; yes?: string; no?: string }) {
  return <span className={`badge ${value ? "ok" : "neutral"}`}>{value ? yes : no}</span>;
}
