# Procured inference is the operator's balance, not the publisher's account

On the default inference path the **operator** funds an account-free balance at one aggregator
and holds the credential for it. The harness mints a **capped, expiring session key** from that
credential for each session and revokes it when the session ends. The publisher selects the
models, in the signed bundle (`bundle/inference.toml`, since 2026-09-15; the briefs before
that), and touches neither the money nor the credential.

`ARC-31a` states the mechanism and `SEC-5` rows 2 and 14 state the two tiers. This record holds
the reasoning, the verified facts it rests on, and what it costs.

## The problem this addresses

`SEC-5` row 2 used to read *"Operator (BYO) or publisher (procured)"*, and nothing anywhere said
how a publisher-originated credential reached browser memory. Every unstated answer was bad.
Baking a key into the bundle publishes it to everyone who loads a public download. Fetching one
per session requires something to decide, per request, that *this* operator is entitled to it —
which is an account system with a different name, and
[ADR-0025](./0025-relay-access-is-bought-not-granted.md) rejected exactly that, for exactly this
audience.

## What was verified, 2026-09-05

Against the aggregator's own pages and its live API, not its marketing.

**Credential issuance needs no account.** One unauthenticated `POST` with an empty body returns
a working credential and a key. No email, no password, no signup. The operator's copy is a bearer
value the aggregator itself compares to cash.

**Bitcoin is a first-class funding rail.** Lightning from ten cents, on-chain, Liquid and Monero,
all prepaid and non-withdrawable — plus gift cards bought elsewhere, which means the aggregator
never sees a payment at all. No identity check is documented at any spend level.

**The two-tier split is the aggregator's own design, not a convention layered on top.** Key
management is authenticated by the account credential and **rejects the session key**, verified
by observation. So a session key cannot mint siblings, raise its own cap, or attach a funding
source. Session keys take a spend limit down to one cent, a reset period, and an expiry, and
revocation is immediate and irreversible.

**Exposure is hard-capped.** An exhausted balance returns `402`. There is no credit line, no
overage and no postpaid mode, so a leaked session key costs at most the lesser of the remaining
balance and that key's cap.

**It answers a browser directly.** `Access-Control-Allow-Origin: *` on the preflight, on the
model list, and on the 401, with `Authorization` permitted. This closes what
[ADR-0007](./0007-trust-is-counted-in-two-layers-and-shown.md) recorded as unverified and means
procured inference needs no relay, so `CHN-13` gains no new exposure.

**Its terms permit the arrangement.** No key-sharing, resale, or on-behalf-of prohibition
exists, and the operator markets white-label integration to wallets and exchanges with a named
live partner.

## Considered options

**The publisher holds the account and issues keys to operators.** This is what `ARC-31`'s *"the
operator pays one fee"* implied if the fee went to the publisher, and it is the option a reader
will re-propose, because it sounds like the publisher absorbing complexity on the operator's
behalf. Rejected: something must then decide per session who gets a key, and that decision needs
a durable notion of who is asking. It reintroduces the identity party that ADR-0025 removed from
the relay, in a product whose argument is that no party accumulates a picture of the operator.
It also makes the publisher hold operator funds, which nothing else in this design does.

**The operator brings a provider key and there is no procured path.** Simplest of all, and it is
already the bring-your-own path. Rejected as the *default* because it requires an account at a
model provider — a card, an email, a billing relationship — which is the barrier the product
exists to remove for someone holding only a phone and some bitcoin.

**Hand the session the account credential directly.** Fewer moving parts, no minting, no
revocation to get right. Rejected because that credential is bearer, unrevocable, spends the
whole balance and can attach an auto-refilling wallet. The tiering exists precisely so a session
holds something bounded.

## Consequences

**The Added tier gets smaller than `TRU-A1` described.** The publisher was tolerated in model
selection *because* bring-your-own existed as an escape hatch. It now also handles no money and
issues no credential, so its procured-path role is narrower than the record assumed.

**`SEC-5` gains the only unrevocable row that holds value.** Row 14 holds spendable balance with
no issuer to revoke against. Every other credential in the design can be killed — the seed (row
15) is likewise abandoned rather than revoked, but the keys it derives are removed from every
machine on Replace — while this one can only be spent down or abandoned. That asymmetry is why
row 2 exists at all.

**The recovery sheet now carries money.** `STA-16` exports the account credential, because the
alternative is that a lost phone burns whatever the operator funded, with no path back — the
aggregator's own words are that if you lose it, it is gone. The sheet no longer holds any
machine key — those re-derive from the seed (`STA-22`, ADR-0029) — so the balance is now the
most valuable thing in it. What it must not do is arrive unannounced: a sheet holding balance is
a different object from one holding references, and the export screen says so.

**Replace cannot cover it, and `STA-17` says so.** The flow can revoke the session keys
minted from the credential whose identifiers its store holds and mint no more, which stops the harness and not a thief. The only real
remedy is to move or spend the balance.

**A session key can read the account's usage history.** Timestamps, model names and costs across
every key, with no prompt content. So a session observes that its siblings ran and what they
cost. `SEC-1` binds what a session reaches on machines and is silent about what it learns of
other sessions. There is no remedy at the aggregator and the information carries no address, no
content and no credential, so it is stated in `ARC-31a` rather than solved.

**The retention default is a trap and is handled as one.** The aggregator's web app defaults to
its zero-retention tier and **its API does not**, so a harness that omits the flag gets prompt
retention upstream and is not told. `ARC-31a` requires it on every call and `CNF-71` checks an
outgoing request rather than trusting the default.

**The party is thinly documented, and that is priced rather than smoothed.** No legal entity, no
jurisdiction, no governing law, no forum for the arbitration its terms require; its own About and
Contact pages are linked and return 404; its terms bind the user to a usage policy and a sharing
policy that **do not exist yet** and take effect on posting. There is no status page and no
reliability record. Against that it is visibly a real operation, shipping continuously for
eighteen months, running its own Lightning node. `TRU-E2` states both halves. The reason this is
acceptable is the prepaid bound: the operator's exposure is what the operator chose to fund.

**One thing this record did not fix, settled separately.** The aggregator did not report which
provider served a request when this was checked (2026-09-05), so `ARC-14`'s observed layer had
no source. The layer is now *requested* per member rather than observed — ADR-0007's third
amendment — using this same aggregator's routing object, documented on its `api-docs` page and
absent from its `llms.txt`. On 2026-09-22 its `provider.only` path returned a `provider`
field following the pin: the proxy's own report, and the label stays *requested*
(`docs/findings/2026-09-22-provider-routing.md`, ADR-0007's fourth amendment).

## Amended 2026-11-04: the session key is sealed and revoked at End

[ADR-0052](./0052-no-local-event-ends-a-session.md) changes the key's custody. The procured
session key is no longer held in browser memory only: it is sealed under the data key and
carries on across explicit app Lock, pagehide, reload, worker shutdown and the browser freezing
or discarding the page until End. It is the only credential this changes. The
session still ends, and its key is still revoked, at End; Lock and close no longer end the
session, so they no longer bring revocation. There is still one mint per session: replay
restores the key from its sealed record and never the authority to re-mint, and the key's cap
and original expiry are unchanged. Hidden, frozen and suspended time still counts toward that
expiry, and a paid session still ends at its key's expiry or cap exhaustion.

A key lost before its seal is durable leaves the session held until End or the key's original
expiry: nothing runs, approvals and machines stay, and there is no second mint and no recovery
of the same key. While held, exposure is bounded only conditionally, by the accepted cap where
issuer acceptance was evidenced, with issuer enforcement and automatic top-up off; where
acceptance was unseen, the hard bound is the account balance. Spend stays unaccounted, never
zero. A live paid key now sits encrypted on the phone; that cost was accepted knowingly.
An export never makes the sealed key usable from an import, and an import never revokes it.
The body above records what was decided then.

## Amended 2026-11-11: one automatic renewal at expiry

[ADR-0085](./0085-one-automatic-paid-key-renewal-at-expiry.md) reverses in part "There is still
one mint per session", as an owner-directed amendment that loosens a security rule. Where the
confirmed cap is 50.00 or less, the Start action also confirms one automatic renewal: at the
first key's expiry one more key is minted with the same cap and lifetime, never a third, and cap
exhaustion never renews. Nothing is revoked at renewal; End revokes every key the session minted.
A session's spend is bounded by twice the shown cap, and its paid time can run to two lifetimes.
The prepaid bound, the top-up ban and the two-tier separation are unchanged. The amendment above
and the body record what was decided then.
