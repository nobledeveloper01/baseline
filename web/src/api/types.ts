// Mirrors the Rails serializers in app/serializers. Kept hand-written rather
// than generated: the API surface is small, and a generated client would hide
// the shape behind tooling for no gain at this size.

export type Role = "admin" | "contributor" | "auditor";

export type AdoptionStatus =
  | "not_implemented" | "partial" | "implemented" | "not_applicable";

export type RiskBand = "low" | "moderate" | "high" | "critical";

export interface SessionUser {
  id: number;
  name: string;
  email: string;
  role: Role;
  tenant: string;
}

export interface Coverage {
  in_scope: number;
  implemented: number;
  evidenced: number;
  verifiable: number;
  /** What a client puts on a slide. */
  implemented_pct: number;
  /** What an assessor will accept. Always <= implemented_pct. */
  evidenced_pct: number;
  /**
   * Evidenced, and the source behind that evidence is still reporting.
   * Always <= evidenced_pct. This is the number that falls, on its own,
   * when a collection pipeline dies quietly.
   */
  verifiable_pct: number;
  unevidenced_controls: string[];
  unverifiable_controls: { control: string; reason: string[] }[];
}

export interface Dashboard {
  tenant: { name: string; slug: string };
  coverage: Coverage;
  risk_bands: Partial<Record<RiskBand, number>>;
  risks_above_appetite: number;
  reviews_overdue: number;
  evidence_expiring_30d: number;
  recent_activity: Array<{
    action: string; subject: string; at: string; actor: string | null;
  }>;
}

export interface Risk {
  id: number;
  reference: string;
  title: string;
  description?: string;
  category: string | null;
  status: "open" | "treated" | "accepted" | "closed";
  treatment: "accept" | "mitigate" | "transfer" | "avoid";
  inherent: { likelihood: number; impact: number; score: number | null };
  residual: { likelihood: number | null; impact: number | null; score: number | null };
  effective_score: number | null;
  band: RiskBand;
  owner: { id: number; name: string } | null;
  review_due_on: string | null;
  controls?: Array<{
    id: number; reference: string; title: string;
    status: AdoptionStatus; evidenced: boolean;
  }>;
}

export interface ControlAdoption {
  id: number;
  control: {
    id: number; reference: string; code: string;
    title: string; category: string | null; framework: string;
    theme: string | null;
    purpose: string | null;
    guidance: {
      steps: string[];
      evidence_examples: string[];
      pitfalls: string[];
    };
    guided: boolean;
    evidence_specs: EvidenceSpec[];
  };
  status: AdoptionStatus;
  applicable: boolean;
  justification: string | null;
  owner: { id: number; name: string } | null;
  last_reviewed_on: string | null;
  review_due_on: string | null;
  review_overdue: boolean;
  evidence_count: number;
  evidenced: boolean;
  /** Evidence exists and is unexpired, and its source is still reporting. */
  verifiable: boolean;
  /** Implemented and evidenced, but the source behind it has gone quiet. */
  unverifiable: boolean;
}

export interface EvidenceSpec {
  artefact_type: string;
  summary: string;
  must_show: string[];
  rejection_reasons: string[];
  validity_days: number;
  requires: {
    approval: boolean;
    period: boolean;
    sample: boolean;
    source_system: boolean;
  };
}

export interface AssessmentFinding {
  code: string;
  severity: "blocking" | "advisory" | "info";
  message: string;
}

export interface Assessment {
  evidence_id: number;
  control: string;
  artefact_type: string | null;
  specification_matched: boolean;
  verdict:
    | "meets the specification"
    | "needs work"
    | "would be rejected"
    | "no specification";
  findings: AssessmentFinding[];
  /** Criteria a human must check: nobody parsed the artefact itself. */
  manual_checks: string[];
  common_rejections: string[];
}

export interface Evidence {
  id: number;
  title: string;
  kind: string;
  collected_on: string;
  expires_on: string | null;
  expired: boolean;
  verification_state: "verified" | "unverifiable" | "expired" | "orphaned";
  control: string;
  collected_by: string | null;
  source: "manual" | "automated";
  connector: string | null;
  attestation: {
    approved_by: string | null;
    approved_on: string | null;
    period_start: string | null;
    period_end: string | null;
    population_size: number | null;
    sample_size: number | null;
    source_system: string | null;
  };
  assessment: Assessment;
}

export interface FrameworkSummary {
  id: number; code: string; name: string; version: string;
  authority: string | null;
  control_count: number; adopted_count: number; categories: string[];
}

// ---------------------------------------------------------------------------
// ISO 27001: the management system clauses, readiness, and the SoA.
// ---------------------------------------------------------------------------

export type ClauseStatus =
  | "not_started"
  | "in_progress"
  | "established"
  | "verified";

export interface LinkedControl {
  code: string;
  title: string;
  /** satisfies: implementing this is substantially how the clause is met.
   *  supports: contributes without discharging it. evidences: produces the
   *  records the clause requires. */
  relation: "satisfies" | "supports" | "evidences";
  note: string | null;
  status: string | null;
  evidenced: boolean | null;
}

export interface Clause {
  code: string;
  title: string;
  parent_code: string | null;
  depth: number;
  purpose: string | null;
  steps: string[];
  evidence_examples: string[];
  status: ClauseStatus | null;
  owner: string | null;
  notes: string | null;
  last_reviewed_on: string | null;
  /** True for clause 6.1.3, under which the Annex A controls are selected. */
  selects_controls: boolean;
  /** Annex A controls that deliver this clause in practice. */
  controls: LinkedControl[];
}

export interface Gap {
  severity: "blocker" | "gap" | "contradiction";
  kind: "clause" | "control";
  reference: string;
  title: string | null;
  status: string;
  why: string | null;
  action: string | null;
}

export interface Readiness {
  tenant: string;
  assessed_at: string;
  verdict: string;
  clause_summary: Record<ClauseStatus, number>;
  blockers: Gap[];
  contradictions: Gap[];
  clause_gaps: Gap[];
  control_gaps: Gap[];
  next_actions: string[];
}

export interface SoaRow {
  control: string;
  title: string;
  theme: string | null;
  applicable: boolean;
  status: string;
  justification: string | null;
  owner?: string | null;
  evidence_count?: number;
  evidenced?: boolean;
  verifiable?: boolean;
  note?: string;
}

export interface Soa {
  framework: string;
  tenant: string;
  generated_at: string;
  total_controls: number;
  applicable: number;
  excluded: number;
  implemented: number;
  missing_rows: number;
  exclusions: Pick<SoaRow, "control" | "title" | "justification">[];
  controls: SoaRow[];
}

export interface ConnectorSummary {
  id: number;
  name: string;
  kind: string;
  enabled: boolean;
  health: "healthy" | "stale" | "never_run" | "disabled";
  expected_interval_hours: number;
  last_success_at: string | null;
  hours_since_success: number | null;
  last_error: string | null;
  evidence_count: number;
  recent_runs: {
    status: string;
    started_at: string;
    duration_ms: number | null;
    error: string | null;
  }[];
}

export interface ManagedUser {
  id: number;
  name: string;
  email: string;
  role: Role;
  active: boolean;
  deactivated_on: string | null;
  last_seen_at: string | null;
  is_you: boolean;
}

export interface RoleOption {
  value: Role;
  description: string;
}

export interface EvidencePage {
  evidences: Evidence[];
  summary: {
    total: number;
    rejected: number;
    needs_work: number;
    meets: number;
    no_specification: number;
  };
  page: number;
  pages: number;
  total: number;
  per_page: number;
}

export interface AdoptionPage {
  adoptions: ControlAdoption[];
  summary: Dashboard["coverage"];
  categories: { name: string; count: number }[];
  page: number;
  pages: number;
  total: number;
  per_page: number;
}

export interface UserPage {
  users: ManagedUser[];
  page: number;
  pages: number;
  total: number;
  per_page: number;
  summary: { people: number; active: number; administrators: number };
  roles: RoleOption[];
}

export interface AuditEntry {
  sequence: number;
  action: string;
  actor: string | null;
  subject_type: string;
  subject_id: number;
  changeset: Record<string, unknown>;
  occurred_at: string;
  digest: string | null;
  previous_digest: string | null;
}

export interface AuditPage {
  events: AuditEntry[];
  total: number;
  next_before: number | null;
  actions: string[];
  actors: { id: number; name: string }[];
}

export type ChainStatus =
  | { intact: true; events_checked: number; head: string | null }
  | {
      intact: false;
      reason: string;
      broken_at_sequence: number;
      event_id: number;
      action: string;
      detail: string;
    };

export interface LicenceStatus {
  state: "ok" | "warning" | "restricted";
  reason: string | null;
  customer: string | null;
  plan: string | null;
  licence_id: string | null;
  expires_at: string | null;
  seats: number | null;
  seats_used: number;
  over_seats: boolean;
  instance_id: string;
  last_heartbeat_at: string | null;
  last_heartbeat_status: string | null;
  last_heartbeat_detail: string | null;
}
