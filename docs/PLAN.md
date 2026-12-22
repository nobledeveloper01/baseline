# Baseline — build plan

A multi-tenant GRC platform: the software an organisation uses to show it is
secure enough to pass an audit. Rails 8.1 API, React frontend, PostgreSQL 16.

Built as a portfolio piece to demonstrate production Ruby on Rails and React.
The sector is deliberate — the roles this targets are at GRC and compliance
companies, so the domain itself is part of the evidence.

## The product idea

Coverage is reported two ways, and the gap between them is the point.

- `implemented_pct` — controls whose owner has marked them implemented.
- `evidenced_pct` — controls that are implemented **and** have unexpired
  evidence attached.

The second is always lower. In the seeded data it is 26.9% against 53.8%.
That gap is how organisations arrive at an audit believing they are ready.
Most GRC tools report only the first number.

## Status

| Phase | What | State |
|---|---|---|
| 1 | Schema and domain models | Done |
| 2 | Auth, authorisation, tenant fencing | Done |
| 3 | API endpoints and serializers | Done |
| 4 | Seed catalogues (79 real controls) | Done |
| 5 | Test suite | Done — 84 examples, 9 files |
| 6 | React frontend | Done — 5 screens |
| 7 | Docker and CI | Done |
| 8 | README and decision record | Done |

All eight phases complete. Two bugs found and fixed during the build are
recorded in the "Bugs found while building" section below.

## Phase 1 — Schema and domain models (done)

Ten migrations, ten models.

Shared catalogue, not tenant data: `Framework`, `Control`, `ControlMapping`.
Every tenant is assessed against the same ISO text, so duplicating it per
tenant would mean a correction had to be applied N times and could drift.

Tenant-owned: `ControlAdoption` (one tenant's position on one control),
`Risk`, `RiskControl`, `Evidence`, `AuditEvent`, `User`.

Decisions worth defending at interview:

- **Risk scores are Postgres generated columns**, not Ruby methods. A score is
  a pure function of likelihood and impact, so computing it in the application
  would let a row written by a console session disagree with one written
  through the API.
- **Residual score cannot exceed inherent score.** A control cannot make a
  risk more likely or more damaging than leaving it alone.
- **Risk references never get reused.** The next number comes from the highest
  existing reference, not from `COUNT(*)`, so deleting a risk cannot cause
  `R-0007` to refer to two different things across time.
- **Check constraints live in the database**, not only in validations, so data
  loaded by a migration or a console is held to the same rules.

## Phase 2 — Auth and tenant fencing (done)

- JWT bearer tokens, 12-hour expiry, signed with `secret_key_base`. The token
  carries a user id only. It deliberately does **not** carry a tenant id: a
  token asserting its own tenant lets a tampered payload choose what to read.
- `Current` (`ActiveSupport::CurrentAttributes`) holds the request's user and
  tenant.
- `TenantScoped` puts a `default_scope` on every tenant-owned model. Querying
  one with no tenant set **raises** rather than returning everything. Crossing
  tenants requires `unscoped_across_tenants`, which is greppable in review.
- Pundit policies are **default-deny**: every action returns false unless a
  subclass says otherwise, so a new endpoint without a policy fails closed.
- The `auditor` role is read-only by design. External assessors get full read
  access and no way to alter the evidence they are assessing.
- Login returns one message for every failure. Distinguishing "no such tenant"
  from "wrong password" tells an attacker which organisations exist and who
  works there.

## Phase 3 — API (done)

14 routes under `/api/v1`: sessions, risks, control adoptions, evidence,
frameworks, dashboard. Plain serializer objects rather than a serialization
gem — the shapes are few and explicit beats configured here.

## Phase 4 — Seed catalogues (done)

79 controls and 30 cross-framework mappings, from the published standards:

| Framework | Version | Controls |
|---|---|---|
| ISO/IEC 27001 Annex A | 2022 | 32 |
| SOC 2 Trust Services Criteria | 2017 rev. 2022 | 18 |
| NIST Cybersecurity Framework | 2.0 | 15 |
| CIS Critical Security Controls | 8 | 14 |

Mappings carry a relation — `equivalent`, `partial`, `superset`, `subset`.
Treating a partial overlap as equivalent is how a programme claims coverage it
does not have, so the distinction is modelled rather than flattened.

Two demo tenants, not one. With a single tenant in the database a missing
`WHERE` clause returns exactly the right answer, and every isolation bug hides.

## Phase 5 — Test suite (in progress)

Done: `tenant_isolation_spec.rb`, 8 examples. Proves a tenant-scoped query with
no tenant raises; that rows do not leak by id; that a record stamped with
another tenant will not save; that the join table blocks cross-tenant links;
and that the escape hatch restores the fence afterwards.

Still to write:

1. `models/risk_spec.rb` — generated scores, bands, residual-exceeds-inherent
   rejection, reference sequence after a deletion.
2. `models/audit_event_spec.rb` — update and destroy both raise.
3. `models/control_adoption_spec.rb` — `evidenced?` ignores expired evidence,
   `review_overdue?` boundaries.
4. `services/coverage_spec.rb` — an implemented control with only expired
   evidence counts toward implemented and not toward evidenced.
5. `services/risks/create_spec.rb` — audit event written in the same
   transaction; a bad control id rolls the risk back; a duplicate reference
   retries.
6. `requests/sessions_spec.rb` — identical response for unknown tenant,
   unknown user and wrong password.
7. `requests/risks_spec.rb` — 401 without a token, 404 for another tenant's
   risk, 403 when an auditor writes.
8. `jobs/evidence_expiry_sweep_job_spec.rb` — sweeps every tenant and files
   each audit event against the right one.

Target: every spec green, and the isolation and authorisation specs treated as
the ones that may never be skipped.

## Phase 6 — React frontend

Vite, React 19, TypeScript, React Router, TanStack Query. Separate `web/`
app against the JSON API rather than embedded views, because the claim being
evidenced is Rails **and** React, not Rails rendering HTML.

Screens:

1. **Login** — tenant slug, email, password.
2. **Dashboard** — the two coverage numbers side by side, risk bands, overdue
   reviews, evidence expiring within 30 days, recent audit activity.
3. **Controls** — filter by framework and status, change status inline, see
   which controls are implemented but unevidenced.
4. **Risks** — sorted by effective score, with band colouring, and a detail
   view showing linked controls.
5. **Evidence** — attach, list, flag expiring and expired.

Auditors see every screen with controls disabled, matching the server policy.
The frontend repeating the rule is convenience; the server is the enforcement.

## Phase 7 — Docker and CI

- `docker-compose.yml`: api, web, postgres 16, redis 7.
- Working `bin/setup` so a reviewer gets a seeded database in one command.
- GitHub Actions: rubocop, brakeman, rspec against a real Postgres service.

## Phase 8 — README and decision record

README covering what it does, how to run it, the schema, and the API. Plus a
decisions document in the house style — including what was rejected:

- Schema-per-tenant multi-tenancy, rejected: every migration becomes
  O(tenants), and it rules out the cross-tenant queries the product exists to
  answer.
- Devise, rejected: an API with one login endpoint does not need the
  dependency surface.
- Soft-deleting risks, rejected: a deleted risk is an unanswerable question at
  audit time. Risks close, they do not disappear.
- Storing the tenant id in the JWT, rejected: the reason is in Phase 2.

## Definition of done

- `bundle exec rspec` green, isolation and authorisation specs included.
- `docker compose up` gives a working app with seeded data.
- A reviewer can log in as admin and as auditor and see the difference.
- README explains the implemented-versus-evidenced idea without reading code.


## Bugs found while building

Both were caught by tests or by running the thing, not by reading the code.

**The residual-score validation never fired on create.** It compared
`residual_score` to `inherent_score`, which are Postgres generated columns
and therefore still nil on an unsaved record. So the rule that a control
cannot make a risk worse was silently inert at exactly the moment it
mattered. Fixed by computing both from their factors in Ruby.

**Risk references collided after the counter was added.** The counter column
was introduced on a database that already held seeded risks, so every tenant
started at zero while `R-0001` was taken. Creating a risk returned 422. Two
fixes: the migration now backfills the counter from existing references, and
`Risks::Create` retries on a reference clash instead of surfacing it as user
error, because the uniqueness validation catches the race before Postgres
does.

## Security note, not about this code

`brakeman` reports a high-confidence advisory against `.ruby-version`:
Ruby 4.0.5 carries a critical remote code execution vulnerability
(CVE-2026-132825), fixed in 4.0.10. That is the interpreter installed on the
build machine, not a flaw in Baseline. `brew upgrade ruby` clears it; the
pinned version in `.ruby-version` and `api/Dockerfile.dev` should be bumped
together afterwards.
