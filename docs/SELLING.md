# Selling and onboarding Baseline

How a customer goes from interested to running, and what you do at each step.
No payment screens: money is handled outside the product, and the product
only ever sees a licence key.

---

## The licence, in one paragraph

You hold a private signing key. It signs a short statement — who the customer
is, how many people, which plan, when it expires — and that signed statement
*is* the licence key. The application ships with the matching public key, so
a customer's server verifies its own licence with no network call and no
secret of yours on their machine. Changing any term invalidates the
signature, and producing a valid one needs your private key.

**What this does not do.** It is Ruby source on their server. Someone
determined can delete the verification code. Licensing makes overuse
deliberate rather than accidental; the contract is what binds them, and the
check-in is what tells you something is wrong. Do not sell it as DRM, and do
not spend effort trying to make it one — that effort is better spent on the
product.

---

## One-time setup

```
bundle exec rails licence:keypair
```

Prints a public key, written to `api/config/licence_public_key.pem` (commit
it — it ships with the application), and a private key, printed once and
saved nowhere.

**Put the private key in your password manager immediately.** If you lose it,
every licence you have ever issued becomes unrenewable and every customer
needs a new public key shipped to them in a release. If it leaks, anyone can
mint licences and you have to rotate, which means a release plus a reissue
for every customer. It is the single most valuable string in the business.

---

## Selling to the first customer

Do all of this by hand. Self-service signup is a thing to build when the
process is boring, not before — the first few sales are where you learn what
the product is actually being bought for, and a form cannot tell you that.

**1. Agree the terms.** Named organisation, number of people, length (annual
is simplest), and price. Put it in a one-page order form or a short email
both sides reply to. Nigerian companies will often want a proforma invoice
before they can raise a purchase order — ask early, because it sets the
timeline more than anything you do.

**2. Invoice and get paid.** Bank transfer is normal for B2B here and costs
you nothing. For the first customer, take payment before issuing the licence.
Later, once you know the buyer, issuing on a signed order form and invoicing
net-30 closes faster.

**3. Issue the key.**

```
bundle exec rails licence:issue \
  private_key_file=~/.baseline-licence-private-key.pem \
  customer="Northwind Health Ltd" seats=25 months=12
```

Record what you issued — reference, customer, seats, expiry — in a
spreadsheet. That spreadsheet is your licence register until there are enough
customers to justify something better. Two columns matter most: when it
expires, and whether they have actually deployed.

**4. They deploy.** They run it on their own infrastructure. The install
needs Postgres, Ruby, and the two environment variables below. Send the key
in the same message as the install instructions — it is long, and it will be
pasted, so put it in a code block rather than inline where an email client
can break it.

**5. They enter the key.** First administrator signs in, goes to
**Licence**, pastes it, applies. The screen then shows who it is for, the
expiry, and seats used. Until a key is entered the installation is in the
restricted state, which is the right default: a deployment nobody paid for
should not be quietly usable.

**6. Confirm it is live.** Their first check-in appears at your endpoint
within a day. If it never arrives, they have not finished deploying — that
is worth a phone call, because a customer who paid and never deployed is a
customer who churns at renewal and tells people the product did not work.

---

## Running it on their server

| Variable | What it does |
|---|---|
| `BASELINE_LICENCE_ENFORCED=true` | Turns on the restriction. Off outside production so developers are not blocked. |
| `BASELINE_LICENCE_HOME` | Where to check in. Leave unset for an air-gapped customer; everything else still works. |

Daily check-in, from their crontab:

```
0 3 * * * cd /srv/baseline && bundle exec rails licence:heartbeat
```

---

## What the check-in sends

Licence reference, installation id, version, number of people with access,
number of tenants, timestamp. **Nothing else** — no names, no email
addresses, no evidence, nothing from the compliance record. A test asserts
this, because it is the first question a security-conscious buyer asks and
the answer has to stay true as the code changes.

The reply carries a signed verdict. An unsigned reply, a reply signed by
somebody else, or one addressed to a different installation is ignored —
otherwise anyone able to answer DNS on their network could switch off their
compliance tool.

**If the check-in cannot reach you, nothing happens.** The installation keeps
working on the licence it already holds. Your outage must not become their
outage; a compliance tool that stops working because the vendor's server is
down is a tool that gets replaced.

---

## When a licence lapses

| State | What the customer sees |
|---|---|
| 30 days before expiry | A warning banner with the date. Long enough for a finance department. |
| Expired, first 3 days | Still a warning. Covers the gap between a renewal being paid and the key being pasted in. |
| Expired, after that | **Changes are paused.** |
| More people than seats | **Changes are paused**, naming how many to revoke. |
| Revoked by you | **Changes are paused**, with your reason shown. |

"Changes are paused" means the record stays readable and exportable, and
nothing can be edited. Not a lockout: this is a compliance record, it could
be mid-audit, and a billing dispute must not become their emergency. They
keep everything they have put in.

Three things always keep working regardless: signing in, changing your own
password, and entering a new licence key. Without the last one the
restriction could not be fixed from inside the application it applies to.

---

## Renewals and revocation

**Renewal** is a new key with a later expiry, pasted in the same screen.
Chase 45 days out, which is 15 days before the banner appears, so the
conversation happens before their staff start seeing warnings.

**Revocation** is for non-payment after the conversation has failed. Mark the
licence revoked at your endpoint; it takes effect at their next check-in.
Entering a fresh genuine key clears it, so a customer who pays can recover
without you touching their database.

An air-gapped customer cannot be revoked at all — their licence simply
expires. Price that in, or sell them shorter terms.

---

## What to build when it hurts

Not before:

- **A licence server.** Right now the endpoint can be a single function that
  looks up a reference and returns a signed verdict. Build the admin UI when
  counting customers on your fingers stops working.
- **Self-service signup and card payments.** Only once the same conversation
  has happened enough times to be scripted.
- **Per-feature licensing.** The key already carries a `plan`; nothing reads
  it yet. Wire it up when you actually have two plans that differ.
- **Usage-based pricing.** The check-in already reports seat counts, so the
  data will be there when you want it.
