# tau-web

A client-side AI harness that lets someone with only a phone provision and operate real
infrastructure, without trusting any party that could act on their behalf.

**This is the domain glossary. It defines terms and nothing else.** Where a term is governed
by a requirement, the requirement's identifier is given and the rule lives there, not here.
[`00-overview.md`](./00-overview.md) is the entry point.

## Language

### Local lifecycle

**Explicit app Lock** · `STA-23`
The operator's local app-lock action, distinct from locking the device screen.

**End** · `STA-23`
The journaled irreversible end of a session's authority and pending approvals, distinct from
pausing or losing an execution incarnation. Data loss ends by absence, not an End record.

**Session resume** · `STA-23`
Continuation of the same eligible, unended session after a local interruption, with current
execution-incarnation fencing and validation. Import brings ended history instead.

**Ordinary visibility-only hide** · `STA-23`
A visibility change without pagehide, reload or worker loss, outside the seed-backup ceremony.
_Avoid_: closed, ended or lost for a merely hidden surviving page.

### Execution planes

**Cloud plane** · `ARC-3`
Any action taken **off** the operator's machines with a credential they supplied. Carries two
approval modes: a **typed operation**, where an adapter exists and the action is expressed as
structured facts; and an **untyped call**, where none does and the operator approves a scope
instead. One call is neither: the harness's own **inference request**, approved once at
session creation (`ARC-31a`).
_Avoid_: control plane, provisioning layer, API layer

**Box plane** · `ARC-3`
Shell execution on a machine the operator already owns. Command-at-a-time, free-form, never
pre-approved, always recorded.
_Avoid_: data plane, runtime layer, remote shell

**Scope** · `ARC-5`
A permission to act in a class, granted in advance. It names *where a credential goes*, not
what it can do.
_Avoid_: permission, grant, allowance — and **"scope" in its ordinary sense**: what a rule
binds is "what it binds" or "its reach", the extent of a task is its "extent", and a tier that
applies to a capability "says which capability it gates". The word is reserved for the object above.

**Untyped vendor scope** · `SEC-4`
A scope naming the origin of a cloud vendor the bundle has no adapter for. One of the
acceptable weaker modes; the typed adapter is the best practice it stands in for.
_Avoid_: vendor token scope (that is the vendor's own word for what a token may do), raw mode

### Briefs

**Brief** · `ARC-9`
A document of instructions the AI reads and improvises from — prose plus example commands, in
the shape of an agent skill. Not executed verbatim, so what runs is not known before the AI
runs it. Owned by whichever party its content keys on: a brief keyed on a vendor product or a
distribution (install, vendor lockdown) is the harness's; a brief keyed on a tenant's software
(delivery) is the tenant's and lives with its profile (`ADR-0030`).
_Avoid_: script, playbook, runbook, template, "brief 2" (lockdown has two owners and is not
one document)

**Brief library**
The collection of briefs available to a session, shipped inside the signed bundle.

The format is **not** shared with lnrent. That project's *recipes* are executables its daemon
runs with high privilege; briefs are prose that must never be run as written. What is real is
a **layering**: a brief can tell the AI to invoke an lnrent hook as a deterministic tool.

**Goal** · `ARC-11a`
The operator's own instruction for one session, in their words — "launch a VPS paid in
Bitcoin and install Hermes on Omarchy". For its reach, retention, permitted sources (including
explicit personal selection of retained text) and use without a brief, see `ARC-11a`.
_Avoid_: prompt, task, request (a *call*'s word), intent (the journal's *intent record*, `STA-4`)

**Signed bundle** · `SEC-7`, `ARC-32`, `ADR-0031`
The build the origin serves, together with everything compiled into it: briefs, tenant
profiles, the artifact pin and accepted signers, the inference target, the timings. **Until
`OPN-15` closes the bundle is not actually signed**: "ships in the signed bundle" means
compiled into that build from the specification repository at a pinned commit, verifiable
against the published hash once reproducible builds exist. Every use of the phrase inherits
this definition, and the trust display does not say "signed" before then.
_Avoid_: "signed" as a claim the interface makes today; package, release (both suggest an
artifact separate from the served app)

### The specification's own artifacts

The vocabulary below is provisiond-spec's (its ADR-0025), taken verbatim wherever this corpus
has no collision, so that three specifications by one author name one thing one way. The one
fork is forced: bare *model* is the weights here, so the artifact is a *companion* and never a
*model* of any kind.

**Formal companion** · ADR-0032
The Lean package under `tools/formal/` that states selected clauses of requirements as
executable definitions and transitions, and carries their properties as theorems. A formalized
clause's home is its tagged declaration; the requirement keeps its identifier, its MUST, its
rationale and its retained traps, and renders the clause — in a **marked region** once one
covers it, and in prose until then. It is specification, not harness code
(ADR-0031). What it distinguishes is **harness knowledge** — what was durably authorized,
attempted and observed — from **external state** — what a vendor or machine may actually have
done; a theorem about the first never speaks for the second.
_Avoid_: **model** in any form (Lean model, formal model, reference model — *model* is the
weights, and the word is not shared); executable specification (the specification is the
documents); "verified" for anything the companion proves about a machine (it proves nothing
about a machine; `SEC-2`)

**Specification gate**
A command in `tools/` that refuses an inconsistent or invalid specification artifact and is run
by `tools/check-all.sh`. Bare *gate* means this in the [requirement conventions](docs/requirement-conventions.md),
`AGENTS.md` and `tools/`; in a requirement it is qualified, because the corpus also uses
*gate* for what a row or a tier gates, and those are requirements, not checks.
_Avoid_: test (that is a conformance item's word), linter

**Marked region** · ADR-0032
The lines between `<!-- formal: TauWeb.Render.… -->` and `<!-- /formal -->` in a requirement, or
in the normative companion that requirement's body links: a table the formal companion emits and
`tools/check_regions.py` holds to what the named declaration emits. Inside one the declaration is
authoritative and the Markdown is its rendering; outside one the transitional rule holds and the
Markdown is. What a region carries is a table's outcome, never its rationale: the prose beside a
compared token stays the document's, where the citation gates read it. A worked example inside
one is computed by the declaration and illustrates it; it is not a **witness**, which is retained
to refuse a trap.
_Avoid_: generated section (a token-compared region is diffed, not generated), snippet, template

**Witness**
A concrete input or trace, checked by the formal companion, that exhibits a property or its
failure. A negative witness, or counterexample, is a retained trap made executable — what a
"*what this requirement used to say*" paragraph records, run. Not an observation, which is what a
machine or the notify channel reports, and not evidence about a running implementation.
_Avoid_: example (a witness is checked; an example is illustrated), sample, test vector (that is
`credential-vectors-v1.json`'s word for frozen bytes)

**Witness file** · ADR-0032
The companion's serialized witnesses and bounded traces for one module, one file under
`docs/design/` — `allocation-witnesses-v3.json`, `declaration-witnesses-v1.json`,
`relay-witnesses-v1.json`, `dispatch-witnesses-v10.json`, `pins-witnesses-v7.json` and
`authority-witnesses-v6.json`, with
`witness-file-v1.md` describing their schemas — emitted by `lake exe witnesses` and held equal to the emission by
`tools/check_witnesses.py`. Future implementation tests are to read them from the pinned tree;
nothing outside this repository reads witness files today. Never compiled into the build. It
carries harness knowledge and expected outcomes at each step, and never a claim about external
state, a conformance identifier, a timer, or key material.
_Avoid_: trace vector, test vector (that is `credential-vectors-v1.json`'s word for frozen
bytes), fixture unqualified (`07-conformance.md`'s word for any test input; a witness file is
one kind)

**Bound**
The finite range a decided property closes within and a witness file enumerates, stated once
in the declaration the theorem and the emitter share, and rendered into the file. Beyond the
bound is the theorem's statement, not the file's; the file's size is never coverage.
Allocation's is `TauWeb.Allocation.bound`: a number of events over a closed alphabet.
Declaration's is `TauWeb.Declaration.bound`: a sweep of every field through its presences and
observations over a base declaration and machine. Relay's is `TauWeb.Relay.bound`: a number of
events over a closed alphabet, from one opened connection. Dispatch's is
`TauWeb.Dispatch.bound`: a number of events over a closed alphabet, from one journal. Pins's is
`TauWeb.Pins.bound`: the same, from a harness holding no pin. Authority's
`TauWeb.Authority.witnessBound` caps the lengths of its named finite histories only; it has no
exhaustive alphabet or enumeration.
_Avoid_: depth, budget, sample size

**Companion comparison** · ADR-0032
The implementation's test that drives its production core with a witness file's events and
compares each step's outcome. A conformance test of the implementation, and the only sense in
which a witness is evidence about one. It proves no refinement, and sees nothing about external
state, effect ordering or concurrency.
_Avoid_: replay (that is the journal's word, `STA-2`, `STA-7`, and a witness file's traces
contain replay events), differential proof, oracle test

**Assumption**
A named hypothesis a theorem takes as a parameter because its truth is not the theorem's to
establish — a vendor's behaviour, a browser's storage semantics, an aggregator honouring a
request. A theorem's signature shows what it assumes; a companion module that omits something
says so in its docstring.
_Avoid_: axiom (the companion declares none), precondition (that is a requirement's word for a
caller's obligation), trust (that is `05-trust.md`'s word for a party)

**Property**
A proposition about a definition or a trace. A **theorem** is a property with a checked proof
under its stated assumptions; a **decided** property is one closed by finite evaluation within
stated bounds. Neither is evidence about a running implementation; that is a conformance item,
and no `CNF` identifier appears in the companion.
_Avoid_: guarantee, claim (that is `SEC-CLAIM`'s word), invariant (the invariants are
`SEC-1`–`SEC-13`; a property is what a formalized clause must satisfy, never a new invariant)

### Roles

**Harness**
tau-web itself: the program in the operator's browser that runs the model, holds the
credentials, carries out the model's requests on machines as **harness jobs** — the small
helpers it places on a machine to run them included — and shows the cards. The model is never
part of it, and neither is an **operator's application** or anything that tests tau-web.
_Avoid_: app (read as an operator's application), agent (the model is the agent), "harness" for
a test driver

**Session** · `ARC-12`, `SEC-1`
One run of the harness under one set of model weights, responsible for its **bound set** —
one machine by default. One context: whatever any machine of the set returns is read by the
model that commands all of them. (Until 2026-10-05, exactly one machine.) See also *Flagged
ambiguities*.

**Binding** · `SEC-1`
The operator's act that puts one machine into one session's bound set, before any channel
access to that machine. Exclusive per machine: at most one live bound session at a time, retained while dormant
and freed only when the session ends, and taken up in turn by each later session that re-enters a maintained machine.
What a bound session is given is each bound **machine's** own client key (`SEC-5` row 3),
re-derived, and no other; a key is never the session's. Connecting never creates a binding.
_Avoid_: session key (that is the inference key, row 2), session grant, assignment, lease
(all suggest the session owns something; it borrows the machine's)

**Bound set** · `SEC-1`
The machines bound to one session: fixed before contact, grown only by a further operator act
per machine, and shown as one unit of harm, because what the model reads on one can steer what
it runs on another. Named 2026-10-05.
_Avoid_: setup (a setup may span several sessions), group, fleet, cluster

**Footprint** · `SEC-1`
Of a configured model: every machine it has touched, and every machine co-bound with one of
those. Read from the exposure ledger, which records the set each machine was bound in.
_Avoid_: reach (that is what a rule or a credential has), blast radius (that also counts
scopes and placed secrets)

**Operator**
The human at the browser — the person who holds the credentials, approves the operations, and
owns the machines. Deliberately abstract over the tenants: under btc-policy a custody owner
funding a vault, under lnrent a seller renting capacity out. Both of those projects define
their **own** narrower `Operator` for their own domain.
_Avoid_: user, admin, owner, customer

**Post-harness machinery** · `ARC-19`, `ARC-19a`
What a profile may declare, in its post-harness handoff slot, to run after the harness has
finished with the setup. AI-free deterministic code from the signed bundle, on the operator's
device, starting only once every machine of the setup is delivered. It holds no channel to any
machine at any point, and receives at most the credential that slot declares.
_Avoid_: post-setup agent, orchestrator (both suggest something that keeps running)

**Coordinator** · `docs/tenants/btc-policy/profile.md`
btc-policy's *Post-harness machinery*, defined in its profile.

**The btc-policy repository uses this word for a different component** — its operational
relay, trusted until the wrench attack and untrusted after. Different phase, opposite trust
posture. Check the register in the meta project before carrying the term across a repository
boundary.

**Member** · btc-policy vocabulary
A machine running the vault software as part of a federation. Generates its own key material
locally and never exports it. The harness's own word for the same thing is *machine*; the
general files say *member* only where btc-policy's federation is meant.

**Lightweight pentest** · `ARC-17`
A session probing its own machine at delivery. A **competence** check, not an integrity check.
The periodic, outside check is a different object — see **Scanner**.

**Scanner** · `ARC-26`
A run of a specialist model, chosen by the operator, that probes machines' **public surfaces**
through the relay. Not a session: bound to no machine, holding no credential and no channel,
and composing no probe traffic.
_Avoid_: auditor, verifier (that word means the deterministic checklist), watchdog

**Verifier**
A deterministic program that reads a machine and reports its security-relevant state. Useful
for drift and honest mistakes within one machine. Explicitly **not** a defence against a hostile
AI, because it reads what the machine chooses to tell it.

### Tenancy

**Tenant** · `ADR-0016`, `ARC-40`, `ARC-44`
A project whose skill-shaped content is compiled into the signed bundle: briefs that make
installing its software faster and more reliable, and presets for the facts its machines carry.
**Optional** (decided 2026-10-04): a machine needs no tenant, and the model works from the
operator's **goal** alone; a tenant improves that path. Whether a multi-machine tenant such as
btc-policy fits this shape is open (`OPN-27`). The harness never sets a threshold; it isolates
and counts. A tenant's briefs still
ship in the publisher's signed bundle, so the publisher decides which tenants exist — a
bootstrap seat with a stated trajectory, not a property of the design.
_Avoid_: app, plugin, integration, use case

**Tenant profile** · `ADR-0030`, `ARC-44`
A tenant's values for ADR-0030's fixed slots. Three are facts every machine carries anyway —
machine class, access model, delivery declaration — and the rest (vendor products, machine set,
independence bound, secrets and parties, runtime obligations, handoff) bind only where a tenant
needs them. Every machine runs under one: its tenant's, or else the publisher's built-in
**ad-hoc profile**, with maintained access, machine class and provenance resolved under
`ARC-36a`, and an operator-approved per-machine declaration under `ARC-39` (ADR-0034,
ADR-0073).
_Avoid_: tenant config, manifest (lnrent's recipes have manifests; not the same thing),
"the btc-policy section"

**Runtime obligation** · `ARC-35`
Something a tenant must do while the operator's browser is closed — answer a buyer, serve a
peer, meet a deadline. The harness cannot meet one, so a tenant's runtime obligations are its
**machines'**, discharged by its own software with no *harness* credential — a tenant's own
credential on its own machine is permitted (`SEC-5` row 12). A project with an obligation it
cannot move onto a machine is not a fit for this harness.
_Avoid_: background job, daemon work (both describe the mechanism rather than the duty)

**Operator's application** · `ARC-1a`
Software the operator has the harness install that may act on its own on its machine — an
always-on agent such as Hermes, with a model of its own. Not the harness's AI: the harness's
claims cover what its own model does, never what an application does. Named 2026-10-05, when
`ARC-1` was narrowed to the harness's own AI and credentials.
_Avoid_: agent unqualified (the harness's AI is also one), tenant (a tenant is skill-shaped
content in the bundle, not running software)

**Application secret** · `SEC-5` row 12, `ARC-43`
A credential for an operator's application or a tenant's software, placed on its machine by
the harness's `place_secret` job without entering the model's context, and readable afterwards
by any model with root there. Distinct from the declaration's tenant `key_material`.
_Avoid_: tenant secret (the row's old name), harness credential (none ever reaches a machine)

**Watch-only** · `ARC-37`
Holding the public half of a key and nothing else: enough to derive addresses and observe that
payment arrived, never enough to spend. What a multi-tenant machine holds instead of a wallet.
_Avoid_: read-only (too general), cold (that describes where a key is, not whether one is present)

**Delegated obligation** · `ARC-38`
A runtime obligation met at a third party the operator chose, which notifies the machine, rather
than on the machine itself. The disposition that keeps a credential off a box hosting strangers,
at the price of an elective trusted party.
_Avoid_: outsourced, hosted (both suggest the harness arranged it; the operator did)

**Unresolved** · `STA-8`, `STA-24`
The state of a call that may have produced an external effect and has no **terminal record**
— the journal event that ends a call with its outcome, called *terminal record* everywhere
(`SEC-12`, `ARC-31a`; `STA-8` said *terminal event* until 2026-09-16). Left only by evidence
or by a disposition, never by a timer. `STA-20` owns the per-machine box-plane command
hold; `ARC-43` owns delivery_reboot's terminal boot-change collection.
_Avoid_: pending, in flight (both suggest it will settle by itself), failed, timed out (both
assert an outcome nobody has)

**Withdrawal** · `STG-20`
The operator's journaled act naming a dedicated reinstall approval, its entry and its reset
call; distinct from a disposition, from choosing never to issue the reset, and from the end
of the session the approval was rendered for.
_Avoid_: withdrawal of a reset offer — an offer is **withheld**, not withdrawn

**Resource** · `STA-24`
What an intent record names and the unresolved barrier holds on: a machine's **approved
entry** in the setup, to which its allocation index and vendor machine id are associated; or,
for an untyped call, the scope. Assigned or checked by the harness, never taken from the model.
_Avoid_: target (that is a scan's word), machine where the entry is meant, "resource" in the
vendor's sense of one API object

**Disposition** · `STA-24`
The operator's record that ends the unresolved state of the calls it names while their outcome
stays unknown, and names the **continuation** the operator chose. It restricts what those calls
barred — its **reach** — and stands until that continuation is dispatched or the operator
replaces it; one stands per resource, the latest. Distinct from evidence, which resolves; a
disposition resolves nothing, and evidence arriving later does not remove one.
_Avoid_: override, resolution, "mark as done" (a disposition marks nothing done)

**Continuation** · `STA-24`
What a disposition names, chosen by the operator from four: a destructive reinstall,
abandonment, continuing as if done, continuing as if not done. The first two are
**destructive**: each permits only its own flow, which can take several operations and is
dispatched at the one that changes what the machine is running, and each stops every box-plane
job, whoever starts it. The two that continue record what the operator assumed and restrict
nothing.
_Avoid_: next step, retry (a re-issue under a continuation that continues is the operator's
choice and never automatic), recovery flow (the operator names a choice; the flow it stands for,
and that flow's steps, belong to its owner), scope for how far a disposition goes (that is its
reach; *scope* is the credential's)

**Job record** · `STA-20`, `STA-21`
What the machine keeps about one box-plane command: the command **as received**, its output, its
exit code, and whether the process is still alive. Read on reconnect instead of guessing whether
a command finished. Machine-reported and advisory — the browser journal stays authoritative for
what was *sent*, and comparing the two catches honest mistakes, never a hostile machine.
_Avoid_: log, transcript (the transcript is the browser's, and authoritative)

**Delivery declaration** · `ARC-39`
The statement of what must be true of a finished machine — its listening surface, its
service lifecycle, whatever else it needs demonstrated. Its parameters are proposed by the
model from the goal, or preset by a tenant; its measuring procedures are harness-owned. When
it is approved and which copy is in force are `ARC-39`'s (decided 2026-10-04). The harness measures
against it rather than assuming, because machines disagree: one needs a service enabled and
surviving reboot, another needs a node that dies on reboot by design. A difference from the
declaration is the finding. It does not catch hostile use of declared surface, nor a declaration that is itself
wrong, and a vague one buys a weak check. Its structured form is
`docs/design/delivery-declaration-v1.md`, where every field is present as a value, an
explicit empty set, or *unspecified* — and *unspecified* blocks delivery.
_Avoid_: allowlist, firewall rules (both name a mechanism; this is a statement of intent,
which a mechanism then enforces), spec (too broad)

**Delivered** / **handed over with findings** · `ARC-17`
*Delivered*: the delivery check finds no difference from the machine's declaration in force,
and the fixed lockdown checks pass. It is a claim about that machine state, not that the
application works; model-written check reports are outside it. `ARC-43` owns the evidence
labels beside Delivered: "enabled, restart not demonstrated" and "stopped since a restart,
as approved", under its evidence clause. *Handed over with findings*:
the operator takes the machine
while findings stand; it is not delivered and is never described as locked down. What may still
be placed on it, and what clears a finding, are `ARC-17`'s. Named 2026-10-05.
_Avoid_: accepted finding (a finding is never accepted in place of an amendment), waived,
passed with warnings

**Multi-tenant machine** · `ARC-36`
A machine that serves parties the operator has never met — a rented slice, a hosted guest.
Hardening one is a different problem from hardening a single-purpose box, and its network
posture is whatever its declaration states (`ARC-36`).
_Avoid_: shared host, multi-user (neither carries the untrusted-guest sense)

**Access model** · `ARC-27`
Whether a machine remains enterable after delivery — preset by its tenant, and maintained
where none applies. **Maintained** — a later session can go back in. **Sealed** — the door is
welded shut after setup by the tenant's own design, which is why sealing needs a tenant.
_Avoid_: maintenance mode, managed/unmanaged

**Threshold**
How many members must agree. A tenant fact, never the harness's.

**Effective threshold**
The threshold expressed in trust domains rather than in members, per layer. A 3-of-5
federation on five sets of weights behind one proxy is 3-of-5 against backdoored weights and
1-of-1 against a backdoored proxy.

**Honest-majority assumption**
**btc-policy's** security claim, not the harness's: a majority of the models used across a
federation are honest and competent. Byzantine in shape. It needs a threshold to mean anything.
_Avoid_: trustless, verified, provably secure

### The channel

**Retrieve** · `CHN-R1`, `CHN-R7`
A pin route where the browser accepts a vendor-published observation of host keys over TLS
it terminates. For Robot, `CHN-R1` says "A TLS session terminated *inside* the browser and
carried over the relay is not a `fetch`"; that is the pinned tunnel (`CHN-12a`). For LNVPS,
`CHN-R7` says "by direct fetch over TLS terminating in the browser". At the scan the machine, or
whoever answers on its address, presents the key; the relay chooses nothing. The owning routes
state their distinct sources and trust boundaries. A jump host may be pinned by one (`CHN-R6`);
the target that jump host introduces is trusted on first use, not retrieved.
_Avoid_: trust on first use (the relay never chooses the key)

**Attest** · `CHN-R5`
A cloud introduction route for a vendor that takes boot configuration: the browser plants a per-machine sender key in boot
configuration, and the machine's first boot seals its host-key fingerprints under that key and
gift-wraps them to a per-machine recipient key over Nostr. Both keys derive from the seed.
_Avoid_: remote attestation, TPM attestation (the hardware senses; "attestation" for route 5
itself is fine); "the secret" (there are two keys, and neither is stored)

**Notify channel** · `CHN-17`
The one way a machine speaks to the harness: an event, typed untrusted, that never gates and
never acts. Attest is its only use today.
_Avoid_: callback, webhook, command channel (all imply the machine can make something happen)

**Relay set** · `CHN-18`
The publisher's Nostr relay, which is mandatory, plus any public Nostr relays the operator adds.
_Avoid_: "the relay" — that is the TCP bridge, and a sentence that says it about an inbox is
wrong. A Nostr relay is always called that in full.

**Seed** · `STA-22`
The operator's BIP-39 mnemonic, from which every credential the browser derives comes: per
machine, the SSH client key and the two attest keys; per relay pass, the relay key; per
declared handoff, the post-harness credential. Never seen by a session or a machine; never in
the sheet. **This is the harness's seed.** A tenant may have a seed of its own (btc-policy's wallet
seed) which the harness never touches (`SEC-T4`); when both are in play, say *operator seed*
and *wallet seed*.
_Avoid_: master key, root key (both suggest something a session holds), "the user's nsec",
unqualified "seed" in any sentence that also mentions a vault
(a derived key is one of many, and none is the operator's social identity)

**Relay pass** · `CHN-15`, `CHN-16`; owned by [paid-tcp-relay][relay-source] (`PAS-3`)
What is bought: the relay's record of which destinations a relay key may reach, until when, and
how fast. Paid for by invoice, bound to a key, never held as a value. There is no identity
behind it. Its key re-derives from the seed and exported pass index; losing the index can
lose the remaining quota.
_Avoid_: token, subscription, API key (all imply an account or a bearer string); "present the
pass" (one presents the key; the relay finds the pass)

**Relay key** · `CHN-15`, `SEC-5` row 4; owned by [paid-tcp-relay][relay-source] (`PAS-2`)
The keypair the browser derives from the seed for one relay pass. Its public half is what the
relay binds a purchase to and what the LNVPS path hands the publisher; its private half signs
the connection challenge, destination records, and revocation. Never stored, never bearer.
_Avoid_: relay credential (too vague), "the npub" (which of several)

**Publisher discovery key** · `CHN-19`
The compiled publisher signing identity for discovering the default TCP relay; distinct from the
seed-derived holder relay key. The public announcement schema and publisher duties are
[paid-tcp-relay][relay-source] `WIR-14` and `OPR-10`.

**Discovery starting set** · `CHN-19`
The compiled public Nostr endpoints and their named operators used to retrieve publisher
announcements. Separate from the notify relay set of `CHN-18`.

**Relay locator** · `STA-22b`, `CHN-19`
The recorded locator for a holder's relay pass: a publisher discovery key or a direct relay URL.
It locates the service holding that pass; it is not the holder's derived relay key, a destination
authorization or proof of the newest remote announcement.

**Drop-box** — retired. A one-time buffer the browser used to open at the relay before creating
a machine. Replaced by an inbox any Nostr relay provides (`CHN-4`). The name survives only in
the records that rejected relay-side single-use, which still applies to the inbox.

**Attest sender key** / **attest recipient key** · `CHN-7`, `SEC-5` rows 7 and 16
The per-machine pair attest runs on. The sender key's private half rides in boot configuration
and authorizes one introduction — an introduction **credential**, because possession of it lets
an actor seal an arbitrary fingerprint the browser will trust. The recipient key decrypts that
introduction. Both derive from the seed and neither is stored.
_Avoid_: voucher, token, nonce (all understate what the sender key authorizes); MAC secret (the
old mechanism)

**Rescue system** · `CHN-R1`, `STG-4`
The vendor's ephemeral boot environment on a dedicated server, used for installation. It
boots with **fresh host keys every time**, the vendor publishes their fingerprints only after
it has booted, and one activation is consumed by one boot. Never the installed system, and
never the harness's own recovery.
_Avoid_: recovery mode (recovery is the harness's ladder, `ARC-16`), live system, "rescue"
unqualified where the ceremony is meant

**Rescue ceremony** · `STG-4`, `STG-20`
The harness's typed sequence around a rescue system: register the machine's client key with
the vendor, activate rescue, reset, pin the rescue host key from the vendor, install, read
the installed host keys before the reboot, reset again. Deterministic, owned by the harness,
and no part of it belongs in a brief.
_Avoid_: rescue flow, install flow (the install is the brief's part, inside the ceremony)

**Pin** · `SEC-11`, `ARC-25`, `CHN-12a`
A fact about one endpoint, shipped or recorded in advance, that a presented thing is checked
against. Three exist: a **host-key pin** (a fingerprint), an **artifact pin** (a content hash
or a signing key plus revision), and an **issuer pin** (one issuing authority's certificate).
A pin delegates to nothing — a store holding exactly the pinned authority is a pin; a store
holding many authorities is a **trust store**, which is the unpriced object of `CHN-12b`.
_Avoid_: "the pin" unqualified where two kinds are in play; allowlist; whitelist; "root
store" for a store of one (it carries the general-trust sense)

**Trust on first use** · `CHN-R4`, `CHN-2`
Accepting a machine's host key at first contact with no pin to check it against. Where it is
refused and what stands in for it are `CHN-R4`'s and `CHN-R6`'s (decided 2026-10-05).
_Avoid_: TOFU as a "floor" or fallback (it was both until this decision)

**Jump host** · `CHN-R6`
A temporary machine no model has touched, pinned out of band, through which the browser makes
another machine's first contact: the target's SSH handshake runs end to end inside the pinned
outer session, so the relay sees only the outer ciphertext. The jump host itself, its vendor
and the path to the target can still alter that first contact. Outside every bound set.
Decided 2026-10-05.
_Avoid_: bastion (permanent), gateway (terminates traffic), relay (the TCP bridge), "vouches"
(it vouches for nothing: the target's key is taken on trust through it, and shown as that)

**Artifact source** · `ARC-25`, `ARC-25a`, `TRU-E8`, `TRU-E8a`
Wherever the installed system's bits come from: an image, a mirror, a channel. An untrusted
dependency. Both distributions pin the bootstrap by hash and admit additional packages under
explicit signing keys. Alpine selects a repository branch; NixOS also pins its source revision.
The bootstrap hash is not a hash of the installed system.
_Avoid_: image host (too narrow), mirror (too narrow), **the pin** as a synonym for a content
hash (an artifact pin is one of two mechanisms — see **Pin**)

### State and recovery

**Exposure ledger** · `STA-10`
The per-machine history of every configured model that has ever touched it.
_Avoid_: audit log, history (unqualified)

**Recovery sheet** · `STA-16`
A passphrase-wrapped export of the recoverable metadata and inference credential listed in
`STA-16`. Its placement entries identify a machine, application name, distinct secret name,
path and placement time, without value-derived scan material. Application/provider facts are
recorded per machine, with application names unique there by exact equality. The payload
version belongs to `docs/design/credential-format-v1.md`, distinct from its v1 derivation and
encryption-envelope formats.
_Avoid_: backup (unqualified), export file, "the keys" (they are not in it)

**Replace / Restore** · `STA-17`
The two recovery flows, deliberately distinct. **Replace** is a new seed, from which new keys
derive, with the old keys removed from every machine — the default, for a phone that is lost.
**Restore** re-derives the same keys from the same seed and does not revoke — for a phone that
died in hand. A restored seed may use recovered identities but cannot allocate new ones until
Replace, because an old export cannot prove the latest allocation counter (`STA-22b`).

**Placed-secret scan reference** · `SEC-5` row 23
A browser-held per-secret random key, keyed digest and byte length used for exact-value
redaction of output. Encrypted local state, not recovery-sheet content or a machine credential.

**Carried occurrence** · `SEC-5`
`SEC-5` says "a complete exact matching window is a carried occurrence unless every byte
has demonstrated permitted provenance below."
An exact matching window of a placed secret, at a sink `SEC-5` lists, that contains any
byte without the permitted provenance `SEC-5` defines. A window wholly of permitted
provenance is a coincidence, not a carried occurrence; raw machine-output matching keeps
its separate exact-value rule.

**Re-arm** · `ARC-43`
Rebuilding a placed-secret scan reference after it is lost or unusable, from a machine report
or an operator's local paste. A machine-derived reference describes the reported current
bytes, not proof of the originally placed value. Distinct from placement, rotation and
reapproval of restored state.

**Recovery ladder** · `ARC-16`
What happens when a model cannot finish its machine: retry, escalate behind the same proxy,
then destroy and restart under a different domain.

**Action transcript**
A browser-side record of what one session actually did, captured before transmission. It is
**not** evidence about a machine, because no second model may inspect it against that machine.
_Avoid_: audit trail, proof

**Provenance record**
The claim that a machine was provisioned by a specific cloud vendor, configured model and
requested provider. It once claimed the *set* of providers *observed* serving it; the chosen
aggregator reported none when checked on 2026-09-05, and on the `provider.only` path reports one
as its own word (2026-09-22). In the first version a local claim rather than evidence.
_Avoid_: attestation, certificate, lineage

### Waivability

**Non-waivable rule** · `07-conformance.md`, tiering
A rule no operator act sets aside: every item the tiering rule makes BLOCKING, because its harm
is irreversible, would go unseen, could be multiplied by a model retrying on its own, or falls
on someone other than the operator. Named 2026-10-05; `SEC-14` uses it.
_Avoid_: the floor (already used for several other things), hard rule, invariant (the formal
companion's word)

**Acceptable weaker mode** · `SEC-14`
A named weaker mode the operator may accept by its label for one bound set, in place of the
stronger counterpart it stands in for; `SEC-14` holds the closed list, why each mode is on it,
and when one is chosen and restated. That counterpart (a pin, an adapter, a brief) is a **best
practice**: used when available, shown when missing. Named 2026-10-05.
_Avoid_: fallback (a failed check halts, it never falls back), degraded mode, waiver

### Trust and diversity

**Trust tier** · `05-trust.md`
Which kind of trust a party represents. **Unavoidable** — true of any software. **Elective** —
the operator or publisher chose it and could change it. **Added** — the only tier the design
controls and the only one an invariant guards.
_Avoid_: trust score, threat level

**Trust domain** · `ARC-14`
An independent way for an AI to be compromised. Counted at three configured layers — **weights**,
**proxy**, and the **provider** the harness requests per machine.

**Inference provider**
The party that actually serves the weights for a request. **Distinct from the proxy the session
connects to**, and distinct from the party that *made* the weights — as roles; one party may
hold both, as `z-ai` does for its own weights. **Requested** by the harness in each call and
shown under that label. A response on the `provider.only` path carries the aggregator's own
report of the provider (measured 2026-09-22); it is the proxy's word, not an observation of the
serving party, and the aggregator has said it may override the request for some models.
(`X-Provider-Name` is a
different aggregator's header and was recorded while that one was still the candidate.)
_Avoid_: AI provider, model provider, LLM vendor, serving provider; "observed provider" (a
response field is the proxy's report, not an observation)

**Reported provider** · `SEC-9`
What the aggregator's own response says served a request. Neither *requested* — what the
harness sent — nor *observed* — evidence independent of the aggregator: it is the proxy's word
about itself. What the harness does with it is `SEC-9`'s rule, not this entry's.
_Avoid_: served provider (claims what only independent evidence could), observed provider, "the
provider field" (unqualified)

**Model**
The weights behind an inference provider. Two providers may serve the same model, so provider
diversity does not imply model diversity. This distinction is the whole security argument.

**Eligible set** · `ARC-31b`, `ADR-0033`
The models the harness may be pointed at: those carrying the aggregator's zero-retention badge
— open-weights models with a zero-retention endpoint — or named on the publisher's **allowlist**
of proprietary models that route zero-retention; that support tool calls; and that clear the
context floor. Badge membership is a fact about the aggregator's list on a given day; the
allowlist is the publisher's judgement, and says so. Each condition has an owner: the badge is
`ARC-31a`'s, the allowlist `TRU-A1a`'s, the tool calls `ARC-43`'s, the floor `ARC-31b`'s.
**Allowlist** in this sense — the publisher's named admissions to the eligible set — is the one
sanctioned use of the word; the *Avoid* notes under *Delivery declaration* and *Pin* refuse it
for a firewall's or a trust store's sense.
_Avoid_: available models, supported models, "the model list" (that is the aggregator's endpoint)

**Zero-retention badge** vs **zero-retention request** · `ARC-31a`
The **request** is what the harness asks of every call: `provider.zdr: true` in the routing
object, which `retention = "strictest"` in the bundle names. The **badge** is the aggregator's
`privacyLevel` model attribute, a fact about its list on a given day and the eligible set's
filter. A model can route zero-retention on request without carrying the badge; the allowlist
exists for exactly those.
_Avoid_: ZDR as a bare noun (which of the two), "zero-retention model" (says neither which)

**Candidate order** · `ARC-31b`, `ADR-0033`
The ordered model slugs `bundle/inference.toml` carries, each with its maker and requested provider beside it.
Ordered for **availability**: the harness takes the highest-ranked candidate the aggregator
still lists, and the order says nothing about which candidate is stronger. The rule orders it;
the publisher never does by hand.
_Avoid_: fallback chain, preference list, ranking (unqualified), model ladder (the ladder is
`ARC-16`, and it climbs)

**Context floor** · `ARC-31b`
The least listed `context_length` a candidate must clear to be eligible. A publisher value in
the bundle under `session.context_floor`, in tokens.
_Avoid_: "the floor" unqualified, context budget (a budget is spent; a floor is cleared)

**Proposing job** · `ARC-31b`
The scheduled job in this repository that recomputes the eligible set from a fresh snapshot,
probes the allowlist, and opens a pull request when the proposed bundle should change. It
proposes; the publisher merges. Whose credential it runs on is `ARC-31b`'s. It is not a
*harness job* (`ARC-43`), which runs on a machine.
_Avoid_: bot, auto-updater, "the job" unqualified where a harness job is in play

**Collision** · `OVR-6`
Two machines sharing a trust domain at any counted layer, the requested provider included.
Shown, not blocked.

**Procured inference** / **bring-your-own inference** · `ARC-31`, `ARC-31a`
The default path, where the operator funds an account-free balance at one aggregator and the
publisher selects the models — the publisher handling neither the money nor the credential; and
the advanced path, where the operator supplies their own tokens or runs inference locally.

**Inference account credential** vs **session inference key** · `ARC-31a`, `SEC-5` rows 14 and 2
The account credential is the procured path's upper tier: bearer, unrevocable, spendable, and
able to mint keys. A session key is minted from it with a cap and an expiry and revoked when the
session ends. A session holds only the second.
_Avoid_: "the inference key" for either one on its own; API key (says nothing about which tier)

**Application inference key** · `ARC-1b`, `SEC-5` row 24
A key the harness mints from the operator's inference account credential for one **operator's
application**, with its own cap and expiry, at the model's or the operator's request and
once the operator approves it on a card, and places on that
application's machine without it entering the model's context, as an **application secret** is.
Never the session's key, and it outlives the session: it ends when its machine is destroyed, its
expiry passes, or the operator revokes it. Decided 2026-11-16 (ADR-0088).
_Avoid_: session inference key (that one never reaches a machine and ends with the session),
"the application's API key" (says nothing about who minted it)

**Vendor balance credential** vs **vendor recovery credential** · `SEC-5` rows 27 and 28
At a vendor with a prepaid balance and no account, the first spends the balance and is kept in the
encrypted store; the second mints a new one, ends the old one, and is kept by the operator alone.
Decided 2026-12-30 (ADR-0090).
_Avoid_: "the vendor token" for either one; vendor account (there is none)

### Money

**Recurring cost** · `ARC-29`
The machines. Billed by the vendor to the operator: to their own account, or by an invoice
their own wallet pays. The harness never pays it and cannot stop it.

**One-off cost** · `ARC-30`
Inference credits. The harness retrieves an invoice; the operator's wallet pays it. A machine
bought by invoice is paid the same way.

**Settled invoice**
Evidence that the operator has funded credits at a provider. It does **not** prove which machine
used which proxy, because one top-up buys many queries.

### Live testing

**Live test**
One run of the deployed harness on a real machine: a **simulated operator** makes a rough
request, and an **outside check** judges the result afterwards. *Perfect* means it passed with
no **live-test findings**.
_Avoid_: e2e test, rehearsal (the first-stage rehearsal is a different, by-hand exercise)

**Simulated operator**
The operator as a live test plays it: it states rough wants, never a solution, and never supplies
a secret.
_Avoid_: user, test user

**Test driver**
The program that plays the simulated operator — it presses, pays, and runs the outside check.
Never part of the harness.
_Avoid_: harness, test harness, test script

**Outside check**
What the test driver establishes after a live test, from outside the harness, about outcomes
only: the application answers at its address, it comes back after a reboot. Never called
verification ("verify" is reserved).
_Avoid_: end check, verification

**Live-test finding**
A way a live test fell short of the request or of what an operator would expect, without failing
it. Distinct from the findings a delivery is handed over with (`ARC-17`), which are the harness's
own report.
_Avoid_: finding unqualified where a delivery's findings are in play

## Flagged ambiguities

**"App"** names two different things in conversation: the harness ("our app") and the software
an operator has the harness install ("a store app"). Say **harness** for the first and
**operator's application** for the second. *Explicit app Lock* keeps its name.

**"Task"** is the page's word for a session, kept because operators read it more easily. It stays
on the page; everywhere else say **goal** for the operator's words and **session** for the run.

**"Hold"**: qualify `STA-20`'s unresolved-command hold and `ARC-43`'s pending-delivery-check
hold; `STA-24`'s untyped-vendor-scope hold is a separate rule.

**"Instance"** is overloaded and must always be qualified.
- **Session** — one run of the harness under one set of weights, touching only its bound set. Prefer
  this over "AI instance".
- Never use bare "instance" for a virtual machine. Say **machine**.
- "Device" is not a unit of isolation here. Several sessions on one phone is the normal case.

**"Approve"** means two different things and both are in play — an *operation* (structured
facts about one action) or a *scope* (a class of activity, in advance). `ARC-4`.

**"Observation"** is used in several senses, among them these; qualify it where the sense
matters.
- **A machine's word** over the notify channel (`CHN-17`): what a machine tells "is an
  **observation**: typed untrusted, never gating, never acting" (`01-architecture.md`).
- **A copied job record**: before a planned reset `STA-20b` copies tracked commands' records into
  the journal "as **advisory observations**".
- **A publication reading**: one recorded reading of a machine's published host keys, which
  `STA-16` calls "publication observations", as `CHN-R7`, `STA-16` and the recovery sheet's
  installation groups hold it (`docs/design/credential-format-v1.md`).

The entry changes no requirement and no comparison's scope. `CHN-R7` still compares against "any
observation or installed-system pin from any source in any earlier installation of that
machine", and this entry does not say whether `STA-20b`'s copies are among those observations.
`STA-20b`'s "earlier installations' records are read only to withhold it" stands as written.

**"Verify"** is reserved. The product never presents a claim as verified (`SEC-2`). A host key
is *checked against a pin*; an artifact is *checked against a hash*; a scanner *reports*.

## Example dialogue

**Dev:** The AI needs to open port 8333 for the vault. Is that box plane or cloud plane?

**Domain expert:** Both, and they're different acts. Editing `nftables` on the machine is box
plane — free bash, transcript, no modal. Adding a firewall rule at the vendor is cloud plane,
so it's a typed operation and the operator sees a card.

**Dev:** Can't the AI just do it on the box and skip the card?

**Domain expert:** On the box, yes, and that's fine, it only affects a machine the operator
already owns. It cannot reach the vendor's firewall, because the box plane has no path to the
harness's cloud plane.

**Dev:** What if the brief says to resize the machine because it ran out of disk?

**Domain expert:** Then the AI stops and raises a cloud-plane operation, because that one spends
money. The brief can *suggest* it. Only a cloud-plane operation can *do* it — a typed one where
an adapter covers the vendor, an untyped vendor scope's call where none does (`SEC-4`).

**Dev:** Machine 1 looks misconfigured. Can I point the model from machine 2 at it to check?

**Domain expert:** No, and it isn't a policy question — machine 1 accepts machine 1's own
client key and nothing else, and the session bound to machine 2 was never given it, so it
literally cannot log in. That's deliberate. In a vault the only thing protecting the operator
is that no model reaches the threshold, and your audit would hand one model a second
foothold.

**Dev:** So nothing ever checks anyone's work?

**Domain expert:** Nothing goes inside to check. The scanner probes every machine's public
surface from outside — no credential, fixed probes, reports only. The claim is still not "we
verified it." The claim is "no single model provisioned enough members to matter." Those are
different sentences and only the second one is true, so only the second one gets said.

**Dev:** And the AI itself? Do we trust it?

**Domain expert:** Yes, by default — it's the operator's agent and it has root on its machine.
What we don't do is *pretend* otherwise. A tenant that needs the AI kept away from secrets
designs its procedure for that, like btc-policy sealing its nodes. Everywhere else we minimize
what the model can reach and count what's left.

[relay-source]: https://github.com/douglaz/paid-tcp-relay/tree/a32fe8de0a9a972d161221ea606fcee1ba0f3c97
