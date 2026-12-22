# Baseline v2 — differentiation plan

Written after a competitive audit. The findings changed the premise, so the
premise is restated first.

## What the audit found

**The two-numbers idea is not novel.** Drata ships an evidence freshness
report that splits the evidence library into valid, needs-artifact,
expiring-soon and expired, and breaks it down by automated versus manual
collection. Renewal dates drive whether a linked control stays "Ready". The
v1 README claimed most tools report only the implemented figure. That claim
was wrong and is being removed.

**The open-source field is crowded.** Probo (MIT, full GRC lifecycle, GraphQL
and CLI and MCP interfaces), OpenGRC, Openlane, GigaChad GRC, ComplianceOS,
Comp AI (claiming 580+ integrations) and Conformiti (Django and React) are
all active. Competing on breadth is not winnable and is not the goal.

**The real, documented gap is verification, not features.** The recurring
complaint about every platform in this category is that collection fails
silently: a token expires or a permission changes, the feed stops, nobody is
told, and the last good result keeps showing green. One vendor-screening
guide describes tools that automate presentation faster than they automate
verification. A survey found 48% of organisations describe themselves as
continuously audit-ready while 67% still gather a meaningful share of
evidence by hand.

So v2 stops competing on coverage of frameworks and starts competing on
whether the numbers can be trusted at all.

## The four additions

### Phase 9 — Collection that fails loudly

The problem: a dashboard cannot tell the difference between "this control is
fine" and "we stopped looking at this control three weeks ago". Both render
green.

- `Connector` — a configured source of automated evidence, tenant-scoped,
  with an expected collection interval.
- `CollectionRun` — one attempt, with status, duration, error and the count
  of evidence records touched. Every attempt is recorded, including failures.
- Evidence gains `source` (`manual` or `automated`), an optional connector,
  and `last_verified_at`.

The rule that matters: when a connector has not completed a successful run
within its interval, every piece of evidence it produced becomes
**unverifiable**, regardless of its own expiry date. Unverifiable evidence
does not count toward coverage. A stale pipeline therefore makes the number
go *down*, loudly, instead of holding it steady on old data.

Coverage becomes three numbers: implemented, evidenced, and verifiable.

A real connector ships (GitHub branch protection and org security settings),
behind an interface so others can be added. It needs a token to run; without
one it reports as unconfigured rather than pretending to pass, which is the
same honesty rule applied to the demo itself.

### Phase 10 — Coverage over a period, not a day

The problem: SOC 2 Type II asks whether a control operated throughout a
window. A snapshot taken the week before the audit does not answer that, and
a point-in-time dashboard cannot show it.

Each piece of evidence covers an interval, `collected_on` to `expires_on`.
For a control and a window, merge its evidence intervals and subtract them
from the window. What remains is the gap: the days inside the audit period
when that control had nothing current behind it.

- `Coverage::Period` service — interval merging, per-control gap days.
- `GET /api/v1/coverage/period?from=&to=` — per-control gap days, the worst
  offenders first, and a window-level percentage.
- A frontend view showing, per control, where the gaps fall in the window.

This is the question an auditor actually asks, and almost nothing
self-hosted models it.

### Phase 11 — An audit log that can prove it was not edited

The problem: append-only is a property of the application. Anyone with
database access can still rewrite history, and a GRC product's entire value
is that its record is trustworthy.

Each audit event stores a SHA-256 digest over its own content plus the
digest of the previous event in that tenant's chain. Altering any row breaks
every digest after it.

- `AuditEvent#row_hash`, `#previous_hash`, `#sequence`, unique per tenant.
- Appending takes a row lock on the tenant so two concurrent writers cannot
  claim the same predecessor.
- `GET /api/v1/audit/verify` walks the chain and reports either intact, or
  the sequence number of the first broken link.
- A spec that mutates a row directly through SQL and asserts the verifier
  catches it. That spec is the feature.

### Phase 12 — Crosswalk leverage

The problem: a team facing 93 unimplemented controls has no principled way to
choose what to do first.

The 30 mappings already loaded make this computable. For each unimplemented
control, find the controls in other frameworks it maps to that are also
unimplemented, and rank by how many other frameworks one piece of work would
advance.

- `Controls::Leverage` service.
- `GET /api/v1/controls/leverage` — ranked, with the mapped controls named
  and `equivalent` separated from `partial`, because treating a partial
  overlap as full coverage is exactly the error the relation field exists to
  prevent.

### Phase 13 — Honest README

Rewrite the positioning. State what exists commercially, cite it, and
describe Baseline's contribution as what it is: an argument about trusting
the number, with a working implementation. Reviewers respect a candidate who
knows the landscape. An unverified novelty claim is a liability in an
interview, not an asset.

## Order and why

9 first: it changes the coverage calculation, and 10 depends on evidence
carrying a trustworthy source. 11 is independent and can land any time. 12 is
the smallest and is pure read-side. 13 last, once there is something accurate
to describe.

## Definition of done

- Coverage reports three numbers, and killing a connector visibly drops the
  third.
- A period query returns per-control gap days a human can check by hand.
- The verifier detects a row edited directly in SQL.
- Leverage ranks the catalogue and names the mapped controls.
- Every claim in the README is either demonstrable in the running app or
  cited to a source.


## Phase 14 — ISO 27001 in full, and the clause/control link

Added after the audit phases, in response to two requests: guidance so an
organisation knows what to do, and then the question of whether clauses and
controls are connected at all.

**The full standard.** All 93 Annex A controls of ISO/IEC 27001:2022, each
with purpose, implementation steps, the evidence an auditor will expect, and
where it usually goes wrong — 338 steps, 253 evidence examples, 101 pitfalls.
Plus clauses 4 to 10, the management system requirements, with the same
treatment. No text from the published standard is reproduced; titles and
numbering are factual and all guidance is original.

**Readiness rather than a score.** Assessed against the clauses first, because
an organisation at 95% of Annex A still fails if it has never run an internal
audit. Returns ordered blockers with a next action each.

**The Statement of Applicability**, with the two structural failures made
unreachable: an exclusion without justification is refused by a database check
constraint, and a missing row is detected by comparing against the catalogue
rather than iterating over what exists.

**The clause/control link.** The question that prompted it was the right one.
Annex A exists to serve clause 6.1.3, and several clauses are discharged in
practice by specific controls. `ClauseControlLink` records that with a
relation — satisfies, supports, evidences — and only `satisfies` is strong
enough to act on. The payoff is a check nothing else here could make: a clause
recorded as established while the control that delivers it is not, which is a
claim the evidence does not support rather than work outstanding.

Final state: 125 examples, 0 failures. One brakeman warning remains and is
not about this code — see the security note above.


## Phase 15 — Completing the connections, and what evidence has to be

Two questions drove this, and the first had an uncomfortable answer.

**Were all the connections made?** No. An audit of the actual state found 17
of 30 clause requirements linked and 17 of 93 controls appearing in any
crosswalk. Both are now addressed:

| | Before | After |
|---|---|---|
| Clause requirements linked to controls | 17 of 30 | 25 of 30 |
| Clauses with a recorded reason for having none | 0 | 5 |
| Unexplained | 13 | 0 |
| ISO controls in a crosswalk mapping | 17 of 93 | 63 of 93 |

The five deliberate absences matter as much as the links. There is no Annex A
control for "provide resources" or "continually improve", and without
recording that, an unlinked clause is ambiguous — a reader cannot tell a
deliberate absence from an omission, and neither can a completeness check.
`no_control_link_reason` turns "no link" from missing data into an assertion
somebody made.

The remaining 30 unmapped controls have no genuine equivalent in the other
frameworks as seeded, which hold 47 controls between them rather than their
full catalogues. That is a real limitation and is stated rather than papered
over with weak mappings.

**What makes evidence good evidence?** The second question was the better
one. The answer is that the reasons auditors reject evidence are specific and
repeatable, which makes them checkable rather than advisory. `EvidenceRequirement`
holds the specification; `Evidence::Assessment` grades an artefact against it
and returns a verdict with findings. All 93 controls carry a specification,
built from 14 archetypes so the criteria cannot drift apart.

The boundary is deliberate: nothing reads the artefact. Content criteria are
returned for a human, never scored. A tool that claimed to grade a document it
never opened would be making exactly the confident unfounded claim this
project is an argument against.

A vocabulary bug surfaced on the way: evidence kinds and artefact types were
separate lists, so a record could never match the specification written for
it. Unified, with the five original values kept valid and the assessment
reporting when it fell back to a control's primary specification rather than
matching exactly.

Final state: 137 examples, 0 failures; rubocop clean; frontend build clean.


## Phase 16 — Specifications for every framework

Extending evidence specifications beyond ISO 27001 turned out to be three
pieces of work rather than one.

**The specifications themselves.** All 140 controls across four frameworks now
carry one. Archetypes are shared, because what makes an approved policy good
evidence does not change with the standard it is filed against. What changes
is what each framework asks of that artefact, which is held separately in
`FRAMEWORK_RULES`: SOC 2 forces period coverage and sampling because Type II
tests operation over time; CIS caps validity and demands a named source
because it is an implementation benchmark; NIST asks for outcomes.

**Two bugs this surfaced, both mine.**

The guidance panel early-returned when a control had no implementation
guidance, which is every non-ISO control — so all 47 new specifications would
have been invisible in the UI. Guidance and specifications are independent and
are now rendered independently.

Worse: exemptions applied to the forced requirements but not to the note
explaining them, so a SOC 2 policy was exempted from period coverage and then
told in the next line that it must cover a period. A self-contradicting panel
is the exact failure mode this project argues against, and it is now checked
by spec rather than by a careful reader.

**The frameworks were in the catalogue but nobody adopted them.** 47 controls
existed with no adoption row in any tenant, which meant the specifications
would never appear and — more importantly — the crosswalk and leverage engine
had nothing to work on. Adopting them, with status derived from the ISO
crosswalk, made both real:

| | |
|---|---|
| Open controls considered | 76 |
| Carrying leverage (one job, several frameworks) | 32 |
| Claimable: work already done, never claimed | 11 |

The propagation is deliberately partial. Marking every eligible control
implemented produces a perfectly consistent catalogue in which nothing is
ever claimable — which would hide the feature rather than demonstrate it. Two
in five are left open, and those are what the engine reports back.

Final state: 145 examples, 0 failures; rubocop clean; one brakeman warning,
still the Ruby version rather than this code.
