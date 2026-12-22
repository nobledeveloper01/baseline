# Baseline

**An ISO/IEC 27001 compliance platform that tells an organisation what to do,
and refuses to show a number it cannot stand behind.**

Rails 8.1 API, React 19 frontend, PostgreSQL 16. Ships with the complete
ISO/IEC 27001:2022 structure — all 93 Annex A controls with written
implementation guidance, and clauses 4 to 10 of the management system — plus
SOC 2, NIST CSF 2.0 and CIS Controls v8 for crosswalk.

Most tools in this category report one number: how many controls have been
ticked. Baseline reports three — implemented, evidenced, and **verifiable** —
and the third falls on its own when a connector stops reporting. A control
nobody can prove is not a control that passed.

| | |
|---|---|
| Frameworks | 4 — ISO/IEC 27001, SOC 2, NIST CSF 2.0, CIS Controls v8 |
| Controls | 413, of which 93 carry written implementation guidance |
| Evidence specifications | 413 — every control states what would be accepted |
| Management system clauses | 37, covering ISO clauses 4 to 10 |
| Tests | 276 examples across 27 files, 0 failures |
| Static analysis | rubocop clean, brakeman 0 warnings |
| Application code | 66 Ruby files, 21 TypeScript files |

```
docker compose up --build        # then http://localhost:5173
```

## Contents

- [What this is, honestly](#what-this-is-honestly)
- [What good evidence actually is](#what-good-evidence-actually-is)
- [Clauses and controls are connected](#clauses-and-controls-are-connected)
- [Running it](#running-it)
- [Access is administered, not assumed](#access-is-administered-not-assumed)
- [Reading the audit log](#reading-the-audit-log)
- [Long lists](#long-lists)
- [Licensing](#licensing)
- [What is worth looking at](#what-is-worth-looking-at)
- [Architecture](#architecture)
- [Security](#security)
- [Tests](#tests)
- [Decisions, including what was rejected](#decisions-including-what-was-rejected)
- [Known gaps](#known-gaps)
- [Status](#status)
- [Copyright and licence](#copyright-and-licence)

## What this is, honestly

This space is crowded. [Vanta](https://www.vanta.com), Drata, Secureframe,
Sprinto and Scrut sell this commercially, and there are at least eight active
open-source alternatives, including [Probo](https://github.com/getprobo/probo),
[OpenGRC](https://github.com/LeeMangold/OpenGRC) and
[ComplianceOS](https://github.com/Sectutor/ComplianceOS). Some claim several
hundred integrations. Baseline has one real one. On feature count it loses to
all of them, and would continue to.

It is not an attempt to win on breadth. It is an argument about two things
most of these tools get wrong, implemented rather than asserted.

**One: a compliance number is only as good as the pipeline behind it.** The
recurring complaint about tools in this category is that
[collection fails silently](https://www.itsecurityguru.org/2026/09/04/compliance-teams-have-gone-continuous-but-their-evidence-gathering-hasnt-caught-up/)
— a token expires, a permission changes, the feed stops, nobody is told, and
the last good result keeps rendering green. A survey found 48% of
organisations describe themselves as continuously audit-ready while
[67% still gather evidence by hand](https://securitybrief.news/story/us-survey-finds-audit-ready-claims-mask-manual-compliance).

So coverage here is three numbers, each lower than the last:

| | |
|---|---|
| **Implemented** | What a client puts on a slide |
| **Evidenced** | Implemented, with unexpired evidence attached |
| **Verifiable** | Evidenced, and the source of that evidence is still reporting |

In the seeded data those are 48.9%, 42.4% and 40.2%. The third number falls
on its own when a connector stops answering, and names the connector that
caused it. Evidence tracking and freshness reporting are not novel — Drata
ships an [evidence freshness report](https://developers.drata.com/developer-portal/v2/skills/compliance-and-audit-readiness/drata-evidence-report/)
and [renewal dates](https://help.drata.com/en/articles/6163983-evidence-renewal-date).
What is unusual is treating a dead *source* as invalidating the evidence it
produced, so the dashboard degrades loudly instead of holding steady.

**Two: a control list without guidance is not help.** Telling an organisation
that A.8.13 is not implemented tells it that it is failing, not what to do.
Every one of the 93 Annex A controls here carries what it is for, the steps to
implement it, the evidence an auditor will expect, and where it usually goes
wrong — 338 steps, 253 evidence examples and 101 pitfalls in total.

## What good evidence actually is

Attaching a file is not evidence. Auditors reject evidence for specific,
repeatable reasons: a screenshot with no date, a filtered view presented as a
whole population, one day of a twelve-month period, nobody approved it, or it
was assembled the morning of the audit.

Those are checkable conditions, so they are modelled as conditions rather
than described in a guidance paragraph nobody reads. Every Annex A control
carries an `EvidenceRequirement`: an artefact type, a validity period, the
attributes the record must carry, what the artefact must show, and why this
kind of evidence commonly gets rejected.

| The specification says | The assessment checks |
|---|---|
| `requires_approval` | A named approver and an approval date |
| `requires_period` | A date range, and whether it is long enough to show consistent operation |
| `requires_sample` | The population and the sample size, against a 10%-or-25-items floor |
| `requires_source_system` | The system it came from, so it can be reproduced |
| `validity_days` | Age against what this artefact type allows — distinct from the record's own expiry |

Each artefact then gets a verdict: **meets the specification**, **needs work**,
or **would be rejected**. One check has no equivalent elsewhere: evidence
approved *after* it was collected, which is the signature of an artefact
assembled for the audit rather than produced during normal operation. It is
advisory rather than blocking, because loose date-keeping explains it as
easily as bad faith.

### Frameworks ask different things of the same artefact

All 140 controls across ISO 27001, SOC 2, NIST CSF 2.0 and CIS v8 carry a
specification. They are not copies of each other, because the frameworks do
not want the same thing:

| Framework | What it changes, and why |
|---|---|
| **SOC 2** | Forces period coverage and sampling. Type II tests whether a control *operated throughout* a period — a configuration export proving it was correct on one afternoon satisfies ISO and fails SOC 2 |
| **CIS v8** | Forces a named source system and caps validity at 90 days. It is an implementation benchmark: what matters is that the configuration is current and reproducible |
| **NIST CSF** | Takes the defaults, and asks for the outcome achieved rather than the activity performed |
| **ISO 27001** | The archetype defaults: certification at a point in time, with surveillance after |

The exemptions matter as much as the rules. A policy is in force or it is
not; it does not cover a date range, so forcing a period on it would produce
a finding nobody could ever clear. `spec/seeds/evidence_specification_rules_spec.rb`
checks that every exempted name is a real archetype — a typo there would fail
silently and tell somebody their security policy must state the period it
covers.

The same spec enforces that an exemption also strips the explanatory note.
Leaving it attached produced exactly one self-contradicting panel during
development: exempt from period coverage, and told in the next line that it
must cover a period.

**What it refuses to do is read the artefact.** It cannot tell whether a
policy document says what it should, and does not pretend to. The `must_show`
criteria are handed back for a human to check, never silently scored. Claiming
to grade content nobody parsed would be the same overclaiming this project
exists to argue against, and `spec/services/evidence/assessment_spec.rb` pins
that behaviour alongside the rest.

Specifications are built from 14 artefact archetypes rather than 93 bespoke
definitions, because the criteria for "an approved policy" do not change with
the control it serves, and duplicating them thirty times would guarantee they
drift. Control-specific additions are layered where they genuinely differ —
A.8.13 requires a restoration actually performed, not merely that backups ran.

## Clauses and controls are connected

They are not two parallel lists, and modelling them as if they were is a
common mistake.

**Clause 6.1.3 is where Annex A comes from.** You determine the controls your
risk treatment needs, compare that set against Annex A to confirm nothing was
missed, and record the result as the Statement of Applicability. Annex A is a
completeness check serving that clause, not a separate programme.

**Several clauses are discharged in practice by specific controls.** Clause
7.2 (competence) is met by A.6.3 (training). Clause 9.1 (monitoring) by A.8.16
and A.8.15. Clause 10.2 (corrective action) by A.5.27. Clause 9.2.1 (internal
audit) by A.5.35.

`ClauseControlLink` records these with a relation:

| Relation | Meaning |
|---|---|
| `satisfies` | Implementing this control is substantially how the clause is met |
| `supports` | Contributes, but does not on its own discharge the clause |
| `evidences` | Produces the records the clause requires |

That distinction earns its keep. A clause recorded as **established** while a
`satisfies` control is unimplemented is a **contradiction** — not outstanding
work, but a claim the evidence does not support, and the sort of thing an
auditor finds by reading the two together. Readiness reports those separately
and ahead of ordinary gaps.

Only `satisfies` links produce a contradiction. A `supports` link is reported
as context, because treating a partial contribution as a hard dependency would
generate confident false findings — precisely the failure this project argues
against. `spec/services/iso/clause_control_link_spec.rb` pins both directions.

The seed ships one real contradiction, for the same reason it ships a dead
connector: clause 7.5.3 is recorded as established while A.5.33, protection of
records, is only partial.

## Running it

```
docker compose up --build
```

Then open <http://localhost:5173>. The API is on 3999.

Without Docker, with Ruby, Node and PostgreSQL already present:

```
bin/setup
```

Seeded accounts, all with the password `demo-password`:

| Account | What it shows |
|---|---|
| `admin@northwind-health.test` | Full access |
| `auditor@northwind-health.test` | Read-only role, enforced server-side |
| `admin@kestrel-payments.test` | A second tenant, to see the isolation |

## Access is administered, not assumed

Users are tenant-owned like every other record. That was not always true: for
as long as users were only ever loaded one at a time during sign-in, the
missing fence was invisible, and the first screen to list people returned
every organisation's together. The regression test removes the fence to prove
it still fails without it.

Administration lives on **People & access**, and the rules there are the ones
that stop an organisation locking itself out:

| Attempt | Result |
|---|---|
| Deactivate your own account | Refused |
| Change your own role | Refused |
| Demote the only active administrator | Refused — a deactivated admin is not cover |
| Read the user list as a contributor or auditor | `403` |

Withdrawing access ends the sessions already running. Without that, *Revoke*
only means "this person stops being able to sign in again", and they keep
reading the record until their token happens to expire. The same applies to a
password change: it signs out every other device, by comparing the time the
token was issued against the time the password changed, so no session store
is needed. Changing it requires the current password even though the request
is already authenticated — otherwise an unlocked screen is enough to take the
account.

A deactivated account fails sign-in with the same message as a wrong
password. Saying "this account was disabled" confirms the address belongs to
a real person at a real organisation.

## Reading the audit log

The **Audit log** screen is readable by every role, auditors included. A
tamper-evident record that the audited party could keep to themselves would
be worth very little.

It states the chain's verdict before the table rather than below it, because
that is what a reader came for, and it says plainly what the chain does and
does not prove: it detects tampering, it does not prevent it. Altering a row
with raw SQL — behind the model, as someone with database access would —
turns the banner red and names the entry where the digests stop agreeing.
That path is covered by a test, so the screen cannot quietly degrade into one
that only ever shows a reassuring green tick.

Paging is by sequence rather than offset. The sequence is already monotonic
per tenant, so a cursor cannot skip or repeat an entry while new ones are
being appended underneath a reader.

## Long lists

The controls list is 413 rows across four catalogues, so it is paged in the
database rather than in the browser. Three things had to move with it, and
each would have been a plausible-looking bug on its own:

- **The coverage figures** follow every filter and never the page. Computed
  from the page, they would change as a reader turned pages, which reads as
  the numbers being wrong rather than as them meaning something else.
- **The category counts** are counted over the framework *before* a category
  is chosen, so the slices a reader did not pick are still there to compare
  against. Counted after, each chip would show its own size and nothing else.
- **The group headings** count the group, not the rows of it that landed on
  this page — otherwise "CISV8 · 50" reads as the size of a framework that
  actually holds 153.

Paging is by catalogue order, stated explicitly in the query. Sorted as text,
A.10 comes before A.9 and 1.10 before 1.2. Offset paging with no ORDER BY is
undefined: it works until the planner changes its mind, and then a control
goes missing between two pages and nobody finds out until an audit.

Evidence pages the same way, with one difference worth stating. Its "would
not pass as-is" filter is a verdict computed per artefact, and that verdict
cannot become a column: it depends on the control's evidence specification
*and* on today's date, so a stored copy would be wrong by the next morning.
Writing the rule in SQL as well as in Ruby would mean two copies of it
drifting apart. So the tenant's evidence is graded in Ruby and paged after —
fine for the hundreds or low thousands of artefacts a tenant accumulates, and
not fine for millions. The fix at that point is a nightly materialised
verdict with the date dependency made explicit, not a cleverer query.

Paging that screen exposed three preloads it had always been missing —
evidence specifications, connectors and frameworks — each costing a query per
artefact. Forty-one artefacts took forty-five queries; they now take five.
A test asserts the cost does not grow with the number of rows, because an
N+1 is invisible at seed scale and ruinous at real scale.

## Licensing

Baseline is sold to run on the customer's own infrastructure, so it has to be
able to check its own licence with no network and no vendor secret on their
server. The key is an Ed25519-signed statement of its own terms — customer,
seats, expiry — verified against a public key that ships with the
application. Altering a term invalidates the signature; producing a valid one
needs a private key that never leaves the vendor.

Stated plainly because it would be dishonest not to: **this detects overuse,
it does not prevent it.** The application is Ruby source on the customer's
server and the verification can be deleted. Licensing makes cheating
deliberate rather than accidental, and the daily check-in makes it visible.
The contract is what binds; this is what tells you.

An expired or exceeded licence **pauses changes** rather than locking anyone
out. The record stays readable and exportable. This is a compliance tool: it
could be in front of an auditor when a renewal is late, and a billing problem
should not become the customer's emergency. Signing in, changing your own
password, and entering a new key always work — the last of those because a
restriction that cannot be fixed from inside the application it applies to is
a trap rather than a control.

The check-in sends a licence reference, an installation id, a version and two
counts. There is a test asserting it carries no names, addresses or evidence,
because that claim has to survive future changes to the code. A revocation is
acted on only when signed by the same key that signs licences, so an outage —
or anyone able to answer DNS on the customer's network — cannot switch off
their compliance tool. If the check-in fails entirely, nothing changes.

Selling, issuing keys, renewals and revocation: [docs/SELLING.md](docs/SELLING.md).

## What is worth looking at

**Collection that fails loudly**
(`app/models/connector.rb`, `app/services/collectors/`). A connector that has
not completed a successful run inside its expected window is stale, and the
evidence it produced becomes unverifiable even though it has not expired.
`last_success_at` moves only on an actual success — that single rule is what
makes a dead pipeline visible. A collector that cannot authenticate reports
`unconfigured` rather than falling back to a stub that passes.
`spec/models/connector_health_spec.rb` is the proof.

**Readiness, not a score** (`app/services/iso/readiness.rb`). An organisation
at 95% of Annex A still fails certification if it has never run an internal
audit, because clause 9.2 is a requirement and Annex A is a menu. Readiness is
assessed against the clauses first, and returns an ordered list of blockers
with the next action for each, rather than a percentage that invites the
reader to feel nearly done.

**Coverage across a period** (`app/services/coverage/period.rb`). SOC 2 Type II
asks whether a control operated throughout a window, which a point-in-time
dashboard cannot answer. Evidence intervals are merged and subtracted from the
window; what remains is the days the control had nothing behind it. Adjacent
intervals join, because evidence expiring on the 15th and replaced on the 16th
is not a gap, and reporting it as one trains people to ignore the report.

**An audit log that can prove it was not edited**
(`app/models/audit_event.rb`). Each event stores a SHA-256 digest over its own
content plus the previous event's digest. `GET /api/v1/audit/verify` walks the
chain and reports the sequence number where it first breaks.
`spec/models/audit_chain_spec.rb` edits rows with raw SQL — content, a deleted
event, a forged insert — and asserts each is caught. It detects tampering; it
does not prevent it, and an attacker with write access could recompute the
chain. Preventing that needs the digests published somewhere they do not
control, which is out of scope and said here rather than glossed over.

**Tenant isolation** (`app/models/concerns/tenant_scoped.rb`). Every
tenant-owned model carries a `default_scope` keyed to the current request's
tenant, and querying one with no tenant set raises rather than returning
everything. Cross-tenant reads require `unscoped_across_tenants`, which is
greppable in review.

**Statement of Applicability** (`app/services/iso/statement_of_applicability.rb`).
The central ISO document: all 93 controls, whether each applies, and why. The
two ways it fails are a missing row and an exclusion without justification.
The second is prevented by a database check constraint, so a console session
cannot bypass it; the first is detected by comparing rows present against the
catalogue rather than iterating over what exists.

**Crosswalk leverage** (`app/services/controls/leverage.rb`). Ranks open
controls by how many frameworks one piece of work would advance, and separately
lists controls whose equivalent is already implemented elsewhere — work already
done that nobody has claimed. `equivalent` and `partial` are never summed.

## Architecture

```
api/     Rails 8.1, API-only
  app/models/concerns/tenant_scoped.rb   the tenancy fence
  app/policies/                          Pundit, default-deny
  app/services/collectors/               evidence collection, and its health
  app/services/coverage/                 point-in-time and period coverage
  app/services/iso/                      readiness, Statement of Applicability
  db/seed_data/                          catalogues and guidance, JSON/YAML
web/     React 19, Vite, TypeScript, TanStack Query
```

### Data model

Shared across tenants: `Framework` → `Control`, `Clause`, and `ControlMapping`
for the crosswalk. Every tenant is assessed against the same ISO text, so the
catalogue is not duplicated per tenant.

Owned by a tenant: `ControlAdoption` (this tenant's SoA entry for one control),
`ClauseAdoption`, `Evidence`, `Connector`, `CollectionRun`, `Risk`,
`AuditEvent`, `User`.

Clause status has four values rather than reusing the control statuses: a
control is implemented or not, while a clause is *established* when it exists
and runs and *verified* once an internal audit has confirmed it works. Those
are different claims, and conflating them is how an organisation concludes
clause 9.2 is done because somebody wrote a plan.

### API

| Method | Path | Notes |
|---|---|---|
| POST | `/api/v1/sessions` | Returns a 12-hour bearer token |
| GET | `/api/v1/dashboard` | Three coverage numbers, risk bands, activity |
| GET | `/api/v1/iso/readiness` | Blockers and next actions |
| GET | `/api/v1/iso/soa` | Statement of Applicability |
| GET/PATCH | `/api/v1/iso/clauses` | Clauses 4–10 with guidance and linked controls |
| GET | `/api/v1/coverage/period?from=&to=` | Per-control gap days |
| GET | `/api/v1/controls/leverage` | Crosswalk leverage and claimable work |
| GET | `/api/v1/audit/verify` | Walks the hash chain |
| GET/POST | `/api/v1/connectors` | Source health; `:id/collect` runs one |
| GET/POST/PATCH | `/api/v1/risks` | No delete route, by design |

## Security

- Bearer tokens carry a user id and an expiry, never a tenant id. A token
  asserting its own tenant would let a tampered payload choose what to read.
- Login returns one message for every failure. Distinguishing "no such tenant"
  from "wrong password" discloses which organisations exist on the platform.
- Pundit policies are default-deny, so a new endpoint without a policy fails
  closed.
- Connector credentials are read from the environment, never stored in the
  config column. A token in a database row is a token in every backup and
  every replica.
- CORS origins come from an environment variable, not a wildcard.
- `bundle exec brakeman` runs in CI.

## Tests

```
cd api && bundle exec rspec
```

145 examples. The ones that may not be skipped:

| File | Covers |
|---|---|
| `models/tenant_isolation_spec.rb` | No leaks by query, by id, or through joins |
| `models/connector_health_spec.rb` | A dead source makes the number fall |
| `models/audit_chain_spec.rb` | Rows edited in raw SQL are detected |
| `services/coverage/period_spec.rb` | Interval merging, hand-checkable |
| `services/iso/readiness_spec.rb` | Clause gaps outrank control coverage |
| `requests/risks_spec.rb` | 401 unauthenticated, 404 cross-tenant, 403 auditor |
| `requests/sessions_spec.rb` | All four failure modes answer identically |
| `services/controls/leverage_spec.rb` | Partial overlaps never counted as equivalent |
| `services/iso/clause_control_link_spec.rb` | Clause claims checked against the controls behind them |
| `services/evidence/assessment_spec.rb` | Every rejection reason, and the refusal to grade unread content |
| `seeds/evidence_specification_rules_spec.rb` | Framework rules are coherent and exemptions do not contradict themselves |

## Decisions, including what was rejected

**Row-scoped tenancy, not a schema per tenant.** Schema-per-tenant makes every
migration O(tenants) and rules out the cross-tenant queries this product exists
to answer.

**Two demo tenants in the seed, not one.** With a single tenant a missing
`WHERE` clause returns exactly the right answer, and every isolation bug hides
until production.

**Clauses modelled separately from controls, then explicitly linked.** Most
tools in this category model Annex A only. Annex A is the menu; clauses 4–10
are what you are certified against, and they are where first-time applicants
actually fail. Keeping them as separate tables with a typed join is what makes
the contradiction check possible — merging them would lose the distinction
between a requirement and the control chosen to meet it.

**A deliberately stale connector in the seed.** A demo where everything is
healthy cannot show the one thing this product does differently.

**No delete route for risks.** A deleted risk is an unanswerable question at
audit time.

**No Devise.** One login endpoint does not justify the dependency surface.

**A counter column rather than `MAX(reference)`.** Deriving the next reference
from the highest existing one reuses a number once the highest risk is deleted.

## Known gaps

- One real connector (GitHub branch protection). The second is a stub that
  raises rather than pretending to pass.
- Evidence stores a `storage_key` and checksum but no upload pipeline.
- Sidekiq is wired up, but the expiry and health sweeps are not yet scheduled.
  They run correctly when invoked and are covered by specs.
- Written guidance covers the 93 ISO controls. SOC 2, NIST CSF and CIS carry
  code, title and an evidence specification, but not the per-control purpose
  and implementation steps. The UI says so rather than implying uniform depth.
- Evidence is graded in Ruby and paged after, which is right for thousands of
  artefacts and wrong for millions. See [Long lists](#long-lists).

## Status

Feature-complete for the argument it is making, and running. The three coverage
numbers, the evidence assessor, the hash-chained audit log, the clause-to-control
map, tenant isolation and the licensing system all work and are covered by tests.
One connector is real; the second is a stub that raises rather than reporting a
pass it cannot support.

It is a portfolio project rather than a product with customers, and
[Known gaps](#known-gaps) is the honest list of what that means.

## Copyright and licence

**No text from the ISO/IEC 27001 standard is reproduced in this repository.**
Control and clause numbering and titles are factual and widely published. All
purpose statements, implementation steps, evidence examples and pitfalls are
original, written for this project. The standard itself is copyrighted by ISO
and must be purchased from them or a national member body.

This matters practically: a public repository containing the standard's text
would be a copyright infringement regardless of intent.
