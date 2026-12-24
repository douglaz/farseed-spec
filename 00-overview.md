# 00 — Overview

tau-web is a client-side AI harness: an application that runs entirely in a phone browser
and provisions real infrastructure on its operator's behalf. Nothing provisions a machine
except the operator's own device — there is no server-side agent and no hosted
orchestrator. It exists so that a non-technical person can stand up and operate machines
whose value depends on not handing any one party the ability to act on all of them.

That is the goal, not an achieved property. Several parties remain trusted, and
[`05-trust.md`](./05-trust.md) names every one of them by hand rather than claiming the
list is empty.

There is no harness code in this repository and there will not be: the implementation is
[`douglaz/farseed`](https://github.com/douglaz/farseed), which pins this one by commit
([ADR-0031](./docs/adr/0031-the-specification-and-the-implementation-are-separate-repositories.md)).
`prototypes/` holds throwaway spikes and, under `spec-checks/`, the durable checks the
implementation's CI runs; `bundle/` holds the publisher-chosen values the build compiles in.
Farseed was previously named tau-web.

## How to read this

| Where | What it holds |
|---|---|
| [`00-overview.md`](./00-overview.md) | The problem, the audience, and the six constraints (`OVR-*`) |
| [`01-architecture.md`](./01-architecture.md) | How the system is put together (`ARC-*`) |
| [`02-channel.md`](./02-channel.md) | Reaching a machine: SSH, the routes to a fingerprint, the relay (`CHN-*`) |
| [`03-state-and-recovery.md`](./03-state-and-recovery.md) | Durable state, crash recovery, and what survives a lost phone (`STA-*`) |
| [`04-security-model.md`](./04-security-model.md) | The invariants, the credential inventory, and the security claim (`SEC-*`) |
| [`05-trust.md`](./05-trust.md) | Who must still be trusted, in three tiers (`TRU-*`) |
| [`06-first-stage.md`](./06-first-stage.md) | The paths, and what each must demonstrate (`STG-*`) |
| [`07-conformance.md`](./07-conformance.md) | What an implementation must show before touching a real account (`CNF-*`) |
| [`08-open-questions.md`](./08-open-questions.md) | Everything still unknown (`OPN-*`) |
| [`CONTEXT.md`](./CONTEXT.md) | The domain glossary. Definitions only |
| [Requirement conventions](docs/requirement-conventions.md) | Identifiers, pointers, withdrawals and specification checks |
| [`docs/adr/`](./docs/adr/) | The decisions, and for most of them the alternatives rejected and why |
| [`docs/review/`](./docs/review/) | Review records, kept as history |
| [`docs/tenants/`](./docs/tenants/) | One profile per tenant, and the built-in ad-hoc profile a machine with no tenant runs under, on ADR-0030's schema |
| [`docs/design/`](./docs/design/) | Design sessions, kept as history — and two normative companions, `credential-format-v1.md` (`STA-22a`) and `delivery-declaration-v1.md` (`ARC-39`); `relay-protocol-v1.md` is retained as history since its move to [paid-tcp-relay][relay-source] |
| [`bundle/`](./bundle/) | Publisher-chosen inputs the implementation compiles in: artifact pin and signers, inference target, timings, the CORS probe (ADR-0031) |
| [`docs/briefs/`](./docs/briefs/) | Draft briefs written from real runs, not yet in any bundle |
| [`docs/findings/`](./docs/findings/) | What the prototypes found when they ran |
| [`docs/archive/`](./docs/archive/) | The original Rust/WASM PWA specification. Superseded as a plan, retained as prior art |
| [`lean-01.md`](./lean-01.md) | The review of the corpus at `9c58b44` that proposed a formal companion; ADR-0032 is its disposition, and its four specification findings were fixed on 2026-09-16 |

[`executive-summary.md`](./executive-summary.md) is a shorter read for someone who wants
the shape without the detail. [`TASKS.md`](./TASKS.md) is the open work.
The [state-machine atlas](./docs/state-machine-atlas.md) routes state, authority and
recovery questions to their owners and displays selected Dispatch witnesses.

**Requirements carry stable identifiers.** `OVR-4` means the same requirement forever,
wherever it moves. Cross-references go by identifier, never by position in a list, because
two renumberings have already cost review rounds spent re-verifying what pointed where.

One document referred to here lives outside this repository: **`ai-vps-harness`**, the
proof of concept, which established that a browser can call a cloud vendor's API directly.
Its `§` numbers are its own. The archived specification's `§` numbers are also its own, and
neither belongs to this document.

**Where this repository and the archived specification disagree, this one wins.** The
archive is the execution layer in far more detail — a Rust-first PWA compiled to
WebAssembly, a harness kernel, an asynchronous Bash interpreter, WASI guests,
capability-scoped tools, a dedicated worker owning mutable state. It carries 15
architectural decisions of its own, 10 numbered invariants, 14 MVP criteria, a 29-crate
workspace and milestones M0 through M6, none of which are the decisions or requirements
recorded here.

## The problem

Agentic AI is desktop-gated. Technical users run real harnesses against the best models and
get an AI that *acts*; everyone else gets a chat box, because installing and configuring a
harness takes technical knowledge and usually a desktop. The people who would gain the most
have only a phone.

**That gap is widening, not closing.** Most people are mobile-only and will stay that way,
and both mobile platforms keep tightening what may be installed outside their stores. The
browser is therefore not a compromise accepted for convenience — it is the last route by
which a non-technical person reaches real compute, and real AI, without a third party
configuring it for them. That is why `OVR-1` is a constraint and not a preference.

The obvious fix is a hosted agent platform, and for one class of task it is unavailable in
principle. Anything whose value depends on *not* trusting a host cannot be delegated to a
host, because the host becomes the party you were trying not to need. Self-custody, key
management, sovereign infrastructure: a vault whose members were all provisioned by one
party has been defeated by that party whatever its intentions, and the same shape recurs
anywhere the point is that nobody else can act for you.

So: a harness that runs in the browser, provisions and operates machines the operator rents
and controls, and makes authenticated calls on their behalf. **It works from the operator's
goal alone** — "launch a VPS paid in Bitcoin and install Hermes on Omarchy" — with no tenant
and no brief keyed on any of it (`ARC-11a`, `ARC-44`). For the LNVPS path, `STG-21` says
"Launch a VPS paid in Bitcoin on plain Arch and install Hermes with its own installer."
For other goals, `STG-21` says "Another operator's goal may name Omarchy".
**Tenants build on it**, and are optional. Each supplies briefs that make installing its
software faster and more reliable, presets for the facts its machines carry, and its own
security requirements
([ADR-0016](./docs/adr/0016-the-harness-isolates-and-counts-tenants-set-thresholds.md)).
Two are intended:

- **[btc-policy](https://github.com/douglaz/btc-policy)** — self-hosted Bitcoin custody:
  multisig plus Miniscript descriptors, a federation of policy co-signers that inspect
  exact PSBTs, delayed sovereign recovery. Standing the federation up means provisioning
  and hardening several machines at several vendors.
- **[lnrent](https://github.com/douglaz/lnrent)** — server rental over Bitcoin. Operators
  run a daemon, publish over Nostr, buyers pay Lightning or Fedimint. An operator who
  cannot stand up the daemon cannot participate, and the project keeps AI out of its
  serving path by design, so any AI help has to live on the user's side.

  **tau-web is the replacement for that project's current provisioning path.** As
  implemented today the daemon holds a cloud vendor token and creates and destroys machines
  itself, which is exactly the arrangement `SEC-3` forbids. Under the replacement the
  harness holds the vendor credential in the browser and provisions through typed
  operations, the daemon holds no cloud credential, and the project's existing provisioning
  scripts move into the harness as briefs and adapters.

  **The operator's machine is then the capacity being sold** — the daemon rents slices of
  the hardware it runs on, so fulfilling an order needs no cloud-plane action and no open
  browser (`ARC-35`, [ADR-0023](./docs/adr/0023-a-tenants-runtime-obligations-belong-to-its-machines.md)).
  That is what makes dedicated hardware the right shape for this tenant rather than merely
  a cheap place to park a control plane.

The second turns out to be load-bearing for the first rather than merely a second tenant,
for the reason given in [`01-architecture.md`](./01-architecture.md#money).

## Who it is for

Someone who is mobile-only and wants a machine — or a service, or an authenticated call —
that is theirs rather than a hosted product's. That is deliberately wider than any single
tenant, and the harness has no narrower answer to give.

**Each tenant's economics differ sharply, and they are tenant facts rather than product
facts.**

- **btc-policy.** 3-of-5 by default
  ([ADR-0008](./docs/adr/0008-three-of-five-default-and-its-economic-floor.md)) means five
  machines, which at roughly €6/month for a small instance including its IPv4 is **about €360
  per year** before inference; a 2-of-3 federation is about €216. At a willingness to pay
  roughly 1% per year for custody, those imply holdings near €36,000 and €22,000. No vault configuration makes sense
  for someone holding €1,000 — the floor is three machines and three machines cost what they
  cost. *That tenant's* target is a non-technical person with meaningful Bitcoin, worth
  stating plainly rather than letting someone discover it after budgeting for a hobby.
- **lnrent.** The arithmetic inverts. An operator is one machine, not five, and dedicated
  hardware is the best value per unit of capacity for rental — so the cost that makes a
  vault expensive makes a rental server sensible.
- **With no tenant.** One machine by default, no threshold, no federation, and none of the
  above: what the machine costs is what its vendor charges.

## System context

```mermaid
flowchart TD
    OP([Operator]) -->|approves, binds sessions| BR
    subgraph PHONE["The operator's phone — everything that decides lives here"]
        BR["Browser bundle<br/>sessions · post-harness machinery · journal · credentials"]
    end
    BR -->|"direct HTTPS, where CORS permits"| INF["Inference proxy<br/>→ inference provider"]
    BR -->|"direct HTTPS, typed operations"| VND["Cloud vendor API"]
    BR -->|"direct HTTPS, untyped calls under an approved scope"| SVC["Third-party service"]
    BR -->|"WebSocket, only what cannot go direct"| RLY["Relay<br/>TCP bridge"]
    BR -->|"subscribes, per-machine inbox"| NR["Nostr relay set<br/>publisher's + operator's"]
    RLY -->|"TCP :22, ciphertext"| M1["Machine 1"]
    RLY -.->|"TCP :22, ciphertext"| M2["Machine n"]
    M1 -->|"one-time attest introduction,<br/>gift-wrapped"| NR
    M1 <-->|"only what each machine's<br/>delivery declaration opens (ARC-39)"| M2
    ART["Artifact source<br/>pinned per distribution"] -->|"pulled during install"| M1
    classDef trusted fill:#e8f0ff,stroke:#4a6fa5
    classDef untrusted fill:#fff4e8,stroke:#a5794a
    class BR trusted
    class RLY,NR,ART untrusted
```

The relay is **direct-first**: it carries only what the browser cannot do alone. See
`CHN-10`.

## Constraints

Six constraints bound every decision here. `OVR-4` holds on every admitted route, because a
first contact with no pin is refused through the relay, and `OVR-6` is counted and displayed
rather than enforced.

**OVR-1** The mobile browser MUST be the runtime. No install, no extension, no native
package, no desktop, no terminal. A normal HTTPS URL on **Android Chrome, which is the only
platform anything is tested on**. iOS Safari is intended and untested: nothing in the design
is Android-specific, but no Apple device is held, so iOS is a hope rather than a predicate,
and no requirement in this corpus is satisfied or failed by it.

**OVR-2** The AI MUST be free to act. Future adversity on a machine is not enumerable in
advance. Restricting the AI's authority to keep it safe breaks the only reason it is there.

**OVR-3** Credentials MUST live only where the credential inventory (`SEC-5`) names, with
the lifetime it states. No credential is written to storage in cleartext, sent to the
application's own origin, included in a model request, or persisted in a log the harness
keeps. Two owners
state where this stops holding. Under an untyped vendor scope, `SEC-4` says "A token the
vendor mints and a root password the vendor generates arrive in a response no adapter reads, so
the model reads them". And an application secret, once placed, is within reach of every model
with root on its machine — `SEC-5` row 12's caveat, which "MUST be stated wherever it is
offered" — and `SEC-5`'s scan concedes "plaintext machine output".

**OVR-4** Beyond the application itself, this product MUST add **one** component in every
session's path — the relay, publisher-run by default and so a capability of an
already-trusted party rather than a new one
([ADR-0019](./docs/adr/0019-the-publisher-operates-the-default-relay.md)) — and it MUST NOT
be able to read or inject. A transport that can only stall or drop is acceptable.

This constrains what the *product introduces*, not trust the operator already carries:
their phone, their cloud vendor, the model they chose. That distinction is the whole of
[`05-trust.md`](./05-trust.md), and stating the constraint any other way makes it
unsatisfiable rather than unsatisfied — everything runs on something. On the default
inference path the publisher additionally selects the models — a wider role for a party
already trusted for the bundle, not a second added party — and bring-your-own inference
removes that role.

**The constraint is unconditional, and trust on first use through the relay would violate
it**: there the relay is trusted at first contact and can have its own key pinned. So that
contact is refused (`CHN-R4`), and a session is admitted only under a route the relay cannot
alter. `CHN-R1` pins from the vendor and is dedicated-only; **`CHN-R2` is dead**; `CHN-R3` is
**abandoned** — user-data stays readable from the vendor's metadata endpoint for the
instance's life, so an injected host key would be permanently re-fetchable by anything on the
machine. Where a vendor takes boot configuration, **`CHN-R5` — attest** — has the machine introduce its own key over
Nostr, or in a host certificate signed by a one-time authority (`CHN-R5a`), under keys the browser
derives from the operator's seed
([ADR-0029](./docs/adr/0029-the-machine-speaks-nostr-and-keys-derive-from-a-seed.md));
the real-first-boot experiment and its limits are in
`docs/findings/2026-10-09-attest-first-boot.md`, and `OPN-3` tracks remaining evidence.
LNVPS takes no buyer boot configuration; `CHN-R7` admits its published host keys as an
installed-system pin on the phase-B comparison
(`docs/findings/2026-10-11-lnvps-phase-b.md`).
Where a vendor has no route
of its own, `CHN-R6` makes the first contact from a jump host inside a session pinned out of
band: the relay sees only that session's ciphertext, and what can alter the contact instead is
the jump host, its vendor and the path to the target — an elective party the operator accepts
by its label (`TRU-E11`), not a component in every session's path. Passing the SSH spike is
necessary and does not by itself satisfy this; the routes are what make it sufficient.

**OVR-5** Where a profile declares an independence bound, the machines of one setup MUST NOT
share a cloud vendor; how they are bound to sessions is `SEC-1`'s. Which model a session there may
be configured with is not ruled here: it is `SEC-1`'s footprint rule, read against the
profile's bound. The vendor owns its machine's memory and disk and is trusted under every
design considered, so two machines at one vendor is one party able to act on both — the
correlated fault a threshold cannot absorb — and one model bound to two of them is the same
fault at the weights layer. Nothing in the design forces vendor sharing, so unlike the proxy
layer this one is enforced: wherever a bound is declared, at one vendor per machine, relaxable
by the tenant toward its profile's independence bound and never past it (ADR-0030). Where no bound is
declared — a machine with no tenant, a tenant with no quorum — nothing here binds: machines may
share a vendor, and a session may hold more than one as `SEC-1` allows. What makes it hard is the account floor
under [`01-architecture.md`](./01-architecture.md#money) — a reason it is expensive, not a
reason it is optional.

**OVR-6** Independence between the machines of one setup MUST be counted per layer and shown,
not enforced. The machines of one bound set are one unit at every layer, and are shown as one
(`SEC-1`); where no independence bound is declared, a configured model's footprint across sets
is counted and shown the same way — where one is, the footprint is the exception, and its rule
is `SEC-1`'s. Weights, proxy and requested provider are counted separately — the third
labelled *requested*, since what a response says about the provider is the proxy's own word
and it may override — and a
collision at any counted layer is displayed rather than blocked
([ADR-0007](./docs/adr/0007-trust-is-counted-in-two-layers-and-shown.md)). Blocking would
make the default configuration impossible, because procured inference routes every machine
through one proxy by design — so at the proxy layer the default product *does* share a
domain, deliberately and visibly. Independence is the security parameter; it is not a
precondition this product can enforce.

## The decisions

Each is a consequence of the ones above it. Where a decision had a real alternative, the
record carries it and the grounds for rejecting it. This document states *what* was decided;
an ADR is where *why* lives.

| ADR | Decision |
|---|---|
| [0001](./docs/adr/0001-briefs-are-instructions-not-scripts.md) | Briefs are instructions the AI reads, not scripts it executes |
| [0002](./docs/adr/0002-cloud-plane-and-box-plane.md) | Cloud-plane actions are typed operations, box-plane actions are free shell |
| [0003](./docs/adr/0003-the-ai-runs-only-in-the-browser.md) | The AI runs only in the browser; a machine is a target, never an actor |
| [0004](./docs/adr/0004-one-model-one-machine.md) | One model, one machine, and an honest-majority assumption |
| [0005](./docs/adr/0005-briefs-ship-in-the-signed-bundle.md) | Briefs ship in the signed app bundle |
| [0006](./docs/adr/0006-single-origin-with-reproducible-builds.md) | One origin, with reproducible builds |
| [0007](./docs/adr/0007-trust-is-counted-in-two-layers-and-shown.md) | Trust is counted per layer, and shown rather than scored |
| [0008](./docs/adr/0008-three-of-five-default-and-its-economic-floor.md) | 3-of-5 as btc-policy's default, and the economic floor it implies |
| [0009](./docs/adr/0009-one-device-concurrent-sessions-batched-approval.md) | One device, concurrent sessions, approvals batched up front |
| [0010](./docs/adr/0010-members-reach-each-other-on-one-authenticated-port.md) | Members reach each other on one authenticated port, everything else denied |
| [0011](./docs/adr/0011-the-ai-delivers-a-locked-down-machine.md) | The AI delivers a locked-down machine and demonstrates it, per vendor |
| [0012](./docs/adr/0012-a-federation-is-created-only-when-every-member-works.md) | A federation is created only when every member works |
| [0013](./docs/adr/0013-ongoing-operation-periodic-pentest-and-advisory-watch.md) | Ongoing operation: periodic pentest and advisory watch |
| [0014](./docs/adr/0014-the-app-relays-invoices-and-never-holds-funds.md) | The app relays invoices and never holds funds |
| [0015](./docs/adr/0015-the-browser-reaches-a-machine-over-pinned-ssh.md) | The browser reaches a machine over SSH, pinned at the application layer |
| [0016](./docs/adr/0016-the-harness-isolates-and-counts-tenants-set-thresholds.md) | The harness isolates and counts; tenants set thresholds |
| [0017](./docs/adr/0017-off-machine-calls-and-scope-approval.md) | Off-machine calls generalize the cloud plane; untyped ones are approved by scope |
| [0018](./docs/adr/0018-first-stage-is-one-lnrent-box-on-dedicated.md) | The first stage is one lnrent box on a dedicated server, over the full channel. Superseded by 0034; the path is the construction test bed |
| [0019](./docs/adr/0019-the-publisher-operates-the-default-relay.md) | The publisher operates the default relay; bring-your-own is the escape hatch |
| [0020](./docs/adr/0020-recovery-roots-in-the-vendor-account.md) | Vendor inventory and seed credentials are separate recovery roots |
| [0021](./docs/adr/0021-the-surface-pentest-is-outside-in.md) | The surface pentest is outside-in, and may use a specialist model |
| [0022](./docs/adr/0022-durable-state-is-an-append-only-journal.md) | Durable state is an append-only journal in origin-private storage |
| [0023](./docs/adr/0023-a-tenants-runtime-obligations-belong-to-its-machines.md) | A tenant's runtime obligations belong to its machines |
| [0024](./docs/adr/0024-the-ssh-client-is-rust-following-a-known-good-configuration.md) | The SSH client is Rust, following a known-good configuration |
| [0025](./docs/adr/0025-relay-access-is-bought-not-granted.md) | Relay access is bought, not granted |
| [0026](./docs/adr/0026-the-coordinator-is-the-tenants-and-runs-after-sealing.md) | The coordinator is the tenant's, and runs after sealing |
| [0027](./docs/adr/0027-the-artifact-pin-is-per-distribution.md) | Bootstrap hashes and package signatures are separate admission steps, on both distributions |
| [0028](./docs/adr/0028-procured-inference-is-the-operators-balance.md) | Procured inference is the operator's balance, not the publisher's account |
| [0029](./docs/adr/0029-the-machine-speaks-nostr-and-keys-derive-from-a-seed.md) | The machine speaks Nostr, and per-machine keys derive from an operator seed |
| [0030](./docs/adr/0030-tenant-specific-rules-live-in-a-tenant-profile.md) | Tenant-specific rules live in a tenant profile with a fixed schema |
| [0031](./docs/adr/0031-the-specification-and-the-implementation-are-separate-repositories.md) | The specification and the implementation are separate repositories, pinned by commit |
| [0032](./docs/adr/0032-the-formal-companion-follows-provisiond-spec.md) | Selected clauses are carried in Lean under `tools/formal/`, on provisiond-spec's decision, by reference |
| [0033](./docs/adr/0033-the-model-is-chosen-by-rule-at-pin-time.md) | The model is chosen by rule at pin time, and the harness falls back only on availability |
| [0034](./docs/adr/0034-general-case-first-tenants-are-optional-skills.md) | The general case comes first: a tenant is an optional skill, and a goal is enough to act on. Supersedes 0018 |
| [0035](./docs/adr/0035-non-waivable-rules-and-acceptable-weaker-modes.md) | Non-waivable rules, and the few weaker modes an operator may accept by name |
| [0036](./docs/adr/0036-first-contact-is-never-trusted-through-the-relay.md) | First contact is never trusted through the relay; a jump host carries it where no route exists |
| [0037](./docs/adr/0037-bound-sets.md) | A session is bound to a set of machines, one by default |
| [0038](./docs/adr/0038-untyped-vendor-scopes.md) | A vendor with no adapter is reached through an untyped vendor scope, on stated conditions |
| [0039](./docs/adr/0039-installed-agents-are-the-operators-applications.md) | An agent the operator installs is the operator's application, not the harness's AI |
| [0040](./docs/adr/0040-stage-one-includes-restore-and-replace.md) | Stage 1 includes Restore and Replace, with manual relay retirement |
| [0041](./docs/adr/0041-secret-scan-rearms-from-machine-reports.md) | The secret scan re-arms from a machine report, with its key kept in the browser |
| [0042](./docs/adr/0042-the-vendor-identity-is-derived-per-machine.md) | The vendor identity is derived per machine |
| [0043](./docs/adr/0043-lnvps-published-host-keys-admit-installed-system-pins.md) | LNVPS published host keys admit installed-system pins |
| [0044](./docs/adr/0044-a-disposition-limits-what-its-calls-barred.md) | A disposition limits what its calls barred, and a destructive one stops the model's commands |
| [0045](./docs/adr/0045-the-installation-label-moves-at-reinstall-dispatch.md) | The installation label moves at reinstall dispatch |
| [0046](./docs/adr/0046-workers-check-the-host-delivered-policy.md) | Workers check the host-delivered policy before unlocking |
| [0047](./docs/adr/0047-seed-backup-completion-is-all-or-zero.md) | Seed-backup completion is all or zero |
| [0048](./docs/adr/0048-an-unresolved-command-holds-its-machine.md) | An unresolved command holds its machine |
| [0049](./docs/adr/0049-running-at-delivery-binds-until-the-boot-changes.md) | Running-at-delivery binds until the boot changes |
| [0050](./docs/adr/0050-destructive-dispositions-stop-every-box-plane-job.md) | A destructive disposition stops every box-plane job and offers the local paste at once |

[relay-source]: https://github.com/douglaz/paid-tcp-relay/tree/a32fe8de0a9a972d161221ea606fcee1ba0f3c97
