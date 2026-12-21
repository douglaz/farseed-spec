# 08 — Open questions

This owns open decisions and empirical gaps. `TASKS.md` links execution work back here;
`07-conformance.md` owns the acceptance evidence and capability applicability.

Each entry says **what would close it**, because a question without a closure criterion is a
worry rather than a work item, and because the gating set otherwise mixes a twenty-minute
probe with a multi-week spike as though they were the same size.

## Gates by path and capability

Construction admission (`STG-2`) closed with the September 8 installation rehearsal, on the
dedicated path that is now the construction test bed. The stages were re-drawn on 2026-10-05
and removed on 2026-11-04; the order they set is archived, non-normative, in
[`docs/archive/2026-11-04-implementation-order.md`](./docs/archive/2026-11-04-implementation-order.md).
**Probes** run alongside construction:
`OPN-24`, whose paid phase B ran on 2026-10-11, with LNVPS passing its target criteria; `CHN-R7` now admits the LNVPS route.
`OPN-25` is closed by restating the owner's scenario (`STG-21`) on plain Arch. The real-first-boot attest evidence
under `OPN-3` remains relevant to vendors accepting boot configuration, but does not gate the LNVPS path.
**Delivering a machine to an operator on the LNVPS path** gates on `CHN-R7`'s integrated conformance, on the generic lockdown checklist of `OPN-14`,
on integrated resume
(`OPN-18`), on integrated placed-secret scanning (`OPN-28`, closed by design), and on the
LNVPS-path acceptance rows in `07-conformance.md`, including local unlock, derivation and
maintained-cloud recovery, on T44's coordinated identity format and recovery change, and on the
publisher's recorded Arch artifact choice (`ARC-24`). `OPN-3`'s evidence is split by path below. `OPN-5`
gates `STG-22`'s capabilities, as it gated stage 2. `OPN-26` is decided in ADR-0042, but T44's coordinated format change is still
required before the derived identity is usable. The jump-host route can use the separate
credential in `SEC-5` row 21 while the format remains unavailable.
`OPN-27` gates the admission group (`STG-23`). `OPN-4` closed by restating `SEC-CLAIM`
around configured weights; the vault claim stays conditional on `TRU-E2`.

**OPN-3 — The recovery machinery is designed and unproven.** The design is recorded across
`03-state-and-recovery.md` and `CHN-R5`. What stays open is empirical: the attest hook has to
fire reliably on a real first boot and reach the relay set; the rescue ceremony has to be
rehearsed once end to end; and the sheet format needs a demonstrated import on the target device.
Until those run, the channel's loss story is a design, not a property.

*Narrowed 2026-09-06.* The attest pipeline itself has now run — gift-wrap from a no-TTY script,
publish to three public relays, unwrap on the other side — so what is unproven is no longer the
mechanism but its behaviour **on a real first boot**: cloud-init timing, the static binary on
Alpine, and the browser's window against a measured slowest boot (`CHN-6`). The seed also adds
one item: the derivation must be shown deterministic across a reinstall of the app, or
"re-derive from twelve words" is a claim rather than a property.

*Narrowed again 2026-09-08.* The **rescue ceremony has now been rehearsed end to end** on the
dedicated path — register the client key, activate rescue, pin from the API, install, re-read
the installed host keys, reconnect — so that item leaves this entry. What remains is the cloud
route's attest on a real first boot, and the sheet's re-import.

*Format fixed 2026-09-09:* `STA-22a`/`STA-22b` define derivation and recoverable allocation
metadata; the credential-format companion specifies the encrypted sheet. Missing/stale metadata
is handled explicitly, including restored seeds being unavailable for new allocations.

*Moved to the front 2026-10-05.* Attest is stage 1's first contact, so a real first boot is
stage-0 work and no longer second-stage work. The remedy for a post that never arrives
narrowed with it: `CHN-R5` says "If the introduction never arrives, the machine is recreated,
and nothing weaker is entered", so a window measured too short now costs a machine rather than
a displayed leap.

*Amended 2026-10-09:* the preceding stage-1 claim is superseded. LNVPS accepts no buyer boot
configuration (`docs/findings/2026-10-08-lnvps-research.md` §1), so the LNVPS path does not use
attest. The real-first-boot experiment
(`docs/findings/2026-10-09-attest-first-boot.md`) established boot-time evidence at a different
vendor within its stated limits. Attest remains a route for a vendor accepting boot
configuration; the LNVPS path's first-contact probe is `OPN-24`'s.

*Closure evidence by path (amended 2026-10-06; re-keyed 2026-11-04):*

- The real-first-boot attest experiment supplies route-specific evidence, with browser-side
  checks and the finding's remaining limits still open (`CNF-18`, T40); the LNVPS path does not consume it.
- The LNVPS path supplies its recovery row of `07-conformance.md`, including `CNF-10`'s export
  case, and local allocation/derivation evidence (`CNF-72`, `CNF-83`). Its relay replacement
  is the manual route in `STA-17`.
- The dedicated path supplies `CNF-20`'s relabel cases and `CNF-84`'s Robot rescue case on
  the integrated harness; the historical rehearsal is not that evidence.
- Paid/public relay enablement supplies signed revocation (`CNF-60`).

Each part closes on the app and hardware to which its applicability row applies. A format
alone closes none of these empirical gaps.

**OPN-5 — The cloud-account floor.** Cloud vendors want an account, a card, and a recurring
relationship, several times over, and invoice relay cannot fix it. This is what makes lnrent
structural rather than a second tenant, and what makes `OVR-5` hard.

*2026-10-05.* A vendor paid in Bitcoin with no account is one such vendor if `OPN-24`'s probe
passes; the second is `STG-22`'s work.

*Closes when:* an operator can obtain machines at two distinct vendors without opening two
billing relationships.

## One probe or one boot from closing

The entries below retain the remaining work and the decisions already taken from the probes.

**OPN-7 — Whether the second inference proxy is reachable from a browser at all.** An
OpenAI-compatible API does not imply an origin may call it. **The first proxy is now probed and
passes** (2026-09-05, recorded in ADR-0007), so this is exactly what remains: the *second* one,
which `ARC-14`'s proxy layer needs before it can move off one. *Closes when:* the same probe the
first proxy got is run against it.

**OPN-8 — Whether a second cloud vendor's API permits a browser origin.** Roughly eighty lines
of curl; the existing probe is a template, not a drop-in, since it hardcodes the first vendor's
base URLs, paths and assertions. The answer decides direct `fetch` versus the pinned tunnel
(`CHN-12a`), not whether the vendor is usable (ADR-0017). *Closes when:* the forked probe
passes or fails against a named second vendor.

**OPN-24 — Whether LNVPS can be `STG-21`'s machine, and separately the jump vendor.**
The research (`docs/findings/2026-10-08-lnvps-research.md`) found a catalogue Arch image,
published host keys, a listing, Lightning invoices, a month minimum, no buyer boot
configuration and no destroy route the operator can call. Its CORS evidence is headers and a preflight,
not a browser run. The NIP-90 phase-A probe
(`docs/findings/2026-10-09-lnvps-nip90-probe.md`) found a live listener but every job order
refused for zero address count; this was reported upstream as LNVPS/api#422. Nothing after
an order was observed there. The paid HTTP phase B below, under `STG-21` and ADR-0042's
2026-10-10 amendment, ran on 2026-10-11.

**The target fails** if any of these is observed: in phase B, the complete published
host-key set has not appeared three hours after the machine reaches `running` — a few of the
hourly re-scans the research finding reads from the vendor's code; any published key
differs from the key presented by the machine in that family; the vendor-catalogue Arch image
does not boot, take the operator's SSH key on its default user, or answer at its static
address, including after one reboot; a reinstalled system presents keys other than the newly
published ones; the operator-wallet Lightning payment does not settle into a booted machine; or
the vendor listing omits it. A delayed fill **within** that window, a month minimum, need for
`CHN-12a`'s pinned tunnel, and no destroy route the operator can call are recorded concessions, not target-vendor
failures. The wait later runs use is a named timing set from phase B's measured fill time;
neither a code-read retry interval nor attest timing supplies it. `ARC-22` owns the treatment of unavailable destroy. `STG-21` records that its
2026-10-09 criterion read "If LNVPS fails `OPN-24`'s target criteria, stage 1 waits"; a failure
reopens vendor selection.

**The jump-vendor question remains separate and open.** `CHN-R6` says "It is destroyed once
the target is pinned"; LNVPS has no destroy route the operator can call
(`docs/findings/2026-10-08-lnvps-research.md` §3). `CHN-R6` says "The jump vendor is paid in
Bitcoin and needs no account"; the HTTP order path requires a verified email
(same finding, §3). The NIP-90 path's account-free ordering condition is unmet today because
it refuses every order (`docs/findings/2026-10-09-lnvps-nip90-probe.md`); that finding does
not establish an email requirement for job orders or a permanent failure. `CHN-R6` owns all
route conditions, with none added or relaxed here; T45 carries the still-open qualification.
`ARC-15` puts any jump host "with what it costs" in the approval batch, without a new price
or minimum-period qualification test.

**Phase B, after the operator's email verification:** follow `STG-21`'s per-machine account
sequence, place an HTTP order for one month of the smallest machine, and observe and record
whether the recorded order or renew response supplies its invoice (`ARC-30`). Pay from the
operator's wallet, then record in order: (1) payment to running to a complete published host-key
set, including fill time; (2) equality of presented and published keys in every family; (3) the
vendor Arch image booting with the operator's key on its default user and answering at its
static address, with no buyer content in its cloud-init data; (4) one reboot, after which the
machine answers again at its static address with the same host keys; (5) listing; (6) one
reinstall, including whether old keys clear before new ones publish and whether the reinstalled
system presents the newly published keys; (7) destroy refusal, then
the stated deletion date after a stop; (8) CORS from an arbitrary origin in a real browser;
(9) a second account under another key accepting the same operator address and reading as
verified, with no order under it — if it does not, `STG-21`'s same-address sentence is
revisited before any second machine.
Apply the target criteria above to those results. Do not infer a route from documentation or
set the later runs' wait before the fill time is measured. *Ran 2026-10-11*
(`docs/findings/2026-10-11-lnvps-phase-b.md`): the renew response supplied the invoice and the
order response none, every observation is recorded, and every target criterion above holds, so
LNVPS passes as `STG-21`'s machine. The measured fill was about an hour, after `running` and again
after the reinstall; the named wait is set when T39 admits the route.

*Closes when:* phase B records whether the recorded order or renew response supplied the invoice
and the ordered observations, the target criteria have been applied, and the presented keys
equal the published keys in every family before a first-contact route is accepted. *The target half closed 2026-10-11* on that run. The jump half
closes separately only when `CHN-R6`'s conditions are met.

**OPN-9 — Whether the proof of concept's cloud-init boots an unreachable machine.** A code-read
finding, not an observed failure: its user list has no default entry and sets an empty
authorized-keys list, so the vendor's injected keys reach no account. The fix is one line and
nobody has booted the file. *Closes when:* the file is booted once.

## Design-level, still open

These do not block starting construction. `OPN-14` **does block delivery on the LNVPS path**;
the remaining entries gate the feature each names.

**OPN-10 — The brief format schema.** Frontmatter fields, the local/remote block marker,
versioning, signing. *"How a block returns structured data to the next one" is answered: it
does not* — every model-issued command is a stateless job and values have named sources
(`ARC-7`). Designing a second consumer
for an undefined format is premature until this exists. *First input 2026-09-08:*
`docs/briefs/01-install.md`, plain prose with example commands and deliberately no format.
A fourth brief, the relay-install brief that `CHN-14` and ADR-0019 rely on, is the harness's,
and is owed when self-host migration is offered, which nothing yet does; nothing has been
written for it.
*Closes when:* the three briefs named in `STG-2` are generalized into a schema.

**OPN-11 — What executes brief commands locally in the browser.** Either a WASI host with
uutils guests, as the archived specification assumes, or a small set of purpose-built commands.
Deliberately not decided in advance: the extent is to be derived from real briefs rather than
guessed. *First evidence 2026-09-08:* in brief 1 exactly two things are browser-side — the
artifact hash comparison against the bundle's value and the host-key fingerprint derivation
— and both are comparisons of values the harness reads from jobs it composed itself
(`ARC-43`), not commands the model runs and not values the model reports. *Closes when:*
`STG-2`'s briefs show which commands genuinely need the browser rather than the machine.

**OPN-14 — What "locked down" means, per vendor.** A pentest can only assert what it checks, so
the checklist is part of the signed brief set — the generic one ships as
`bundle/lockdown.toml`; no vendor's exists yet. The generic checks give `ARC-17`'s deliverable
its LNVPS-path measure; the vendor-specific checks remain open.

Two parts are no longer open. Who may run which check was settled by `ARC-26`. And the *shape* is
settled: a delivery declaration (`ARC-39`) — a tenant's, or with no tenant the one the operator
approved — and the check measures against it.
The declaration format was the missing piece and now exists (below; default credentials are a
field of it). What remains outside any declaration is the **vendor lockdown checklist** —
sshd posture and whatever a given vendor makes possible.

That also makes the question per-**tenant** as much as per-vendor, which the title understates.
*The declaration format exists as of 2026-09-15:*
[`docs/design/delivery-declaration-v1.md`](./docs/design/delivery-declaration-v1.md), with
every field present as a value, an explicit empty set, or `unspecified`, and the lnrent
template shipped with every unstated field `unspecified` so the harness invents nothing.
*Split 2026-10-05.* With no tenant the declaration is the one the operator approved
(`ARC-39`), so no tenant's input gates the LNVPS path. What the LNVPS path needs from this entry is a
**generic signed lockdown checklist**: the fixed checks `ARC-17` names — default credentials
and sshd posture — keyed on no vendor and no tenant, shipped in the bundle as
`bundle/lockdown.toml` (decided 2026-10-25), with `ARC-36a`'s question and `ARC-39`'s rendering.
lnrent's declaration, the Robot checklist and briefs 2–3 gate the admission group (`STG-23`).

*Owed 2026-10-06; decisions updated 2026-10-16 and 2026-10-18:* the harness-composed reads behind
`CNF-50`, `CNF-53` and `CNF-103` still need implementation. `ARC-43` now owns the service-name
grammar and restart demonstration for the LNVPS path's init-specific systemd case; OpenRC waits for
the dedicated path's row. Re-entry reads every declared service's unit and reads enablement
only for `enabled-survives-reboot` services (`ARC-43`, decided 2026-10-18, ADR-0049).
T42 carries the implementation; the LNVPS path still owes integrated evidence.

*Closes when:* the generic checklist ships and `CNF-49`–`CNF-53`, `CNF-99` and `CNF-103` have integrated
evidence against it — that much for the LNVPS path; and, for the admission group, the lnrent owner fills that
template ([douglaz/lnrent#87](https://github.com/douglaz/lnrent/issues/87)), the Robot lockdown
checklist exists, and briefs 2–3 are authored from them and exercised. The tenant half is a
required tenant input, not permission to invent its operational contract inside the harness.

**OPN-27 — What shape a multi-machine tenant takes.** A tenant is skill-shaped content —
briefs and presets (`ARC-44`). Whether btc-policy fits that shape is open: atomic creation
across vendors, sealing and the coordinator are profile slots and harness rules today
(`ARC-19`, `ARC-27`), and whether they stay a harness capability a tenant's presets switch on
is undecided. So is whether lnrent is a tenant at all, or a vendor the operator buys from. And
one known gap sits under any declared independence bound: `ARC-31b` gives every session the
highest-ranked candidate, so a different model per machine is not deliverable on the procured
path. This entry also owns the selector for a setup with no declared bound: until a selection
criterion for such a setup, and the capability to meet it, exist, the in-setup replacement
order at LNVPS stays unavailable (`tw-ae7` comments 58000001 and 60000001; `07-conformance.md`,
"Before enabling the in-setup replacement order at LNVPS"). *Closes when:* the shape of tenants
in the admission group is decided.

**OPN-28 — Placed-secret scanning after store loss.** *Closed by design; open as
implementation, 2026-10-06.* `SEC-5` row 23 and its scan semantics define the browser-keyed
reference; `ARC-43` owns placement, machine re-hashing and the local paste fallback. The key
may be held immediately under that design; evidence is a completion gate, not authority to
construct it. T48 carries the build; `SEC-5` now owns the settled minimum byte length.

*Closes when:* `CNF-95`'s cases pass on the integrated harness, paired with `CNF-84` for
Restore and `CNF-42` for the retained exposure display. Construction can proceed; the LNVPS path
requires that evidence for its cases, including fallback and output boundaries;
cases (e) and (f)'s A/B assertions wait for the untyped-scope, jump-host and sets-above-one row
of the applicability table.

**OPN-15 — Reproducible builds and the watchdogs that would make them mean something.**
The [release notes for `v1.0.0-rc.1`](https://github.com/douglaz/farseed/blob/v1.0.0-rc.1/docs/release-notes-1.0.md)
record two byte-identical builds on one machine. Until both conditions below hold, the
bundle's integrity rests on trusting the host outright, and `TRU-A1` is unmitigated.
*Closes when:* builds are reproducible **and** at least one independent party is checking.

**OPN-17 — Where a wallet could live, if it is ever built.** Paying for machines and services
from inside the harness is an intended capability, and `SEC-13` collides with it. The three live
options are a separate origin — which `ARC-32` rejected for user safety, an objection that would
have to be answered rather than ignored — the same bundle, with `SEC-13` rewritten and the
undefended-bundle risk repriced from misconfiguring machines to spending funds, or a tenant of
its own. None is chosen. Whoever builds it settles this first.

**OPN-19 — Transcript retention.** A maintained machine accumulates command records for its
whole life in an encrypted store on a phone, and nothing states when they compact or expire.
*Closes when:* a retention and compaction policy exists in `03-state-and-recovery.md`.

**OPN-20 — The cost of a WebAssembly TLS client's trust store.** *Narrowed: this is now only
about arbitrary destinations.*

`CHN-12a` settled the known-destination case — a vendor API is pinned to its issuing authority,
shipped in the bundle, adding no trusted party. What remains is `CHN-12b`: reaching a service
that refuses browser CORS and cannot be named in advance, which needs a general
certificate-authority set, currency as authorities are distrusted, and a revocation story. That
is the growth `SEC-10` guards.

*Closes when:* someone states what the set would contain, how it is updated, and what
revocation story it has — or the capability is abandoned and untyped calls to CORS-refusing
services are declared out of reach.

*Separately, and smaller:* `CHN-12a`'s pinning needs a stated rotation procedure, since a vendor
changing issuing authority makes its API unreachable until a release ships.

## Closed

Kept rather than deleted, because a reader who remembers one of these open needs to
know it was closed deliberately, and because the reasoning is worth more than the question was.

**OPN-25 — Omarchy or plain Arch for the owner's scenario (`STG-21`).** *Closed 2026-10-09: restated on plain Arch.*
The code research (`docs/findings/2026-10-08-omarchy-headless-research.md`) found no
supported server edition or SSH install route; route C ran in a headless VM, with limitations
recorded by its prototype finding
(`docs/findings/2026-10-08-omarchy-route-c-prototype.md`). `STG-21` says "The vendor's
own catalogue supplies plain Arch; Hermes is installed with its own installer". The
publisher's choice between the unpinned label and an Arch pin remains open under `ARC-24`
and `ARC-25`; record it when taken.

**OPN-26 — The derived vendor identity's design.** *Closed as decided 2026-10-09 in
[ADR-0042](./docs/adr/0042-the-vendor-identity-is-derived-per-machine.md).* The LNVPS path's typed
adapter uses a per-machine derived identity, at role 5 of that machine's family and
index. The Nostr key interpretation, Replace carry-forward and bounded Restore discovery are
recorded there. For the accepted HTTP order and invoice path, see `STG-21` and `ARC-30`
(ADR-0042's 2026-10-10 amendment). T44 owns the later coordinated format and recovery
amendment. Until that change lands, `SEC-5` row 22 still says "not derivable today"; the
closed design question gives no usable credential. `CHN-R6`'s separate-credential interim
route remains available only on its own conditions.

**OPN-2 — The relay's access system.** *Closed by design; open only as implementation.* There is
no identity model, because there is no identity: access is **bought** (`CHN-15`,
[ADR-0025](./docs/adr/0025-relay-access-is-bought-not-granted.md)). Issuance is a payment
bound to a key the browser derives from the seed, scoping and lifetime are the destination
record `CHN-16` describes. Existing access is recoverable when the seed and pass metadata
survive. A compromised seed or missing pass metadata requires a new key and purchase;
unknown old passes expire rather than being reported revoked (`STA-17`, `STA-22b`).

That satisfies the closure criterion this question was written with: a new operator obtains
access without the publisher hand-issuing anything, and the trusted-party list is unchanged,
since the publisher was already there as the relay's operator (`TRU-A2`) and being paid adds
nobody.

*Closes when:* an operator who has never contacted the publisher buys a pass and reaches a
machine with it.

**OPN-12 — Convergence in practice.** *Substantially closed.* The design is `ARC-10`
(re-running a brief from the top is safe; the AI reads machine state before acting) and
`STA-6` (box-plane work never retries automatically). A declarative distribution (`ARC-24`)
makes it close to free. What remains is empirical and is tested rather than reasoned:
`CNF-37`.

**OPN-13 — Whether injecting the SSH host key is permitted.** **Closed: the route is
abandoned.** No credential-inventory exception is needed, because there is nothing left to
except.

It was blocked on the objection that a private host key rides in user-data, which the vendor
stores. It is abandoned on a stronger one: **user-data is served back to the machine by the
vendor's metadata endpoint for the life of the instance**, so anything running there can
re-fetch the host private key and impersonate the machine, passing the fingerprint check
because it is genuinely the pinned key. Scrubbing deletes cloud-init's disk cache and the
endpoint keeps serving the original, so the proposed mitigation cannot reach it. `ARC-36`
sharpens it further: a guest on a machine renting slices can query that endpoint.

`CHN-R5` covers the same vendors, so nothing is lost. The distinction worth carrying forward:
**a short-lived credential in a permanently-readable place is bounded by its expiry; a permanent
one is not bounded at all.**

**OPN-16 — Content-Security-Policy admission.** *Substantially closed.* The posture is
`ARC-33`: `connect-src` permissive, `script-src`/`object-src`/`base-uri` strict. What stays open
is empirical. Worker runtime admission is now carried by `CNF-111` and closes for the
worker when that item passes on the integrated harness. No such evidence is claimed here;
page-context runtime admission remains unverified. ADR-0046's three-engine measurement is
evidence for rejecting the shim, not an integrated-harness pass.

**OPN-18 — A durable remote job record.** *Closed by design; open only as implementation.*
`STA-20` makes every box-plane command a job whose record holds the command as received, its
output, its exit code and its liveness, on installed-system persistent disk. Rescue uses
`STA-20b`'s same-boot records and browser-journal handoff; missing records never establish success. `STA-21` states the limit: the record
is machine-reported and advisory, and comparing it against the browser journal catches honest
mistakes rather than a hostile machine.
[ADR-0022](./docs/adr/0022-durable-state-is-an-append-only-journal.md)'s amendment carries the
reasoning and the three rejected alternatives. *Closes when:* `CNF-40`, `CNF-54`–`CNF-56` pass
on the integrated harness (T23) — the part the LNVPS path gates on — and `CNF-86` passes there too,
which the dedicated row of `07-conformance.md` asks for, not the LNVPS path.

**OPN-22 — What "still alive" means in `STA-20`.** **Closed: the narrow reading binds.** `STA-20`
tracks whether **the command** is alive, not everything the command spawned. Daemon and service
health is `ARC-39`'s delivery declaration, which already distinguishes a node that must survive
reboot from one that dies on it by design, so the wide reading would only duplicate `ARC-39` at
the cost of the corpus's one non-POSIX dependency.

The finding that forced the question stands as the reason the answer is cheap. A daemonising
process calls `setsid()`, which by POSIX creates a new session **and** a new process group, so
it leaves both of the only groupings POSIX can enumerate; `wait()` cannot see it either, since
daemonising orphans it deliberately. **POSIX has no descendant-tracking primitive at all.** The
one mechanism that does follow a detached child — cgroup v2, membership inherited across `fork()`
and unaffected by `setsid()` — is a kernel interface, not POSIX, and carries an unverified
prerequisite (cgroup2 mounted at boot on Alpine, which its own docs say must be enabled). An
`flock` on an inherited descriptor was also checked and rejected: it reports a well-behaved
daemon **dead while it runs**, because the canonical recipe closes inherited descriptors. The
narrow reading needs none of that — a command's own process stays in the wrapper's process group
and is observable on both distributions — which is why `STA-20` keeps its "POSIX" and does not
become "Linux, init-agnostic".

Two real defects surfaced on the way and were kept, because they were the useful part of the
finding: output must be captured by file redirection, not a held pipe (`STA-20a`), and no orphan
test may rest on a reparented process's new parent, which differs across the two distributions.

**OPN-23 — The observed provider layer had no source.** **Closed: the layer is requested, not
observed.** `ARC-14` used to count the inference provider as a third, *observed* layer built
from `X-Provider-Name` — **OpenRouter's** header, written down while OpenRouter was the live
candidate. The aggregator actually chosen exposes no equivalent (verified 2026-09-05), and page
script could not read one if it did, because the completions endpoint exposes only a request id
to a cross-origin caller. A count derived from the model name would have reported whoever
**made** the weights under a label reading *observed*, so `SEC-9` forbade it.

*The answer is to stop observing and start asking.* The aggregator accepts a routing object in
the request — the same conventions as the aggregator whose header this layer was built on — so
the harness **requests** a provider per machine exactly as it requests a model, and the display
shows what was asked, labelled *requested*. All three layers are then configured, which is the
shape `OPN-4` had already reached for weights. The aggregator's own documentation says supplied
provider fields "may be overridden" — for a few models with routing rules it enforces, per its
`api-docs` page read 2026-09-23; that is `TRU-E2`'s existing trust, and the label carries it.
`CNF-78` checks the request carries the pin, and whether an unsatisfiable pin fails the call or
silently reroutes — the one thing about the override that *is* observable.

*2026-09-22, measured.* An unsatisfiable pin fails the call: refused with `404` at a named
routing step, on two days (`docs/findings/2026-09-22-provider-routing.md`). And "exposes no
equivalent" is no longer unqualified: a response to a `provider.only` request carries a
`provider` field that follows the pin. It is the proxy's own report in a body, not a header a
browser was shown to read, and not evidence from the party that served; the label stays
*requested*. Whether that field is *the served provider* was T38's question; its use was
decided on 2026-09-24 without answering it, and the standing ask is rewritten below.

*Rejected:* switching to an aggregator that reports the served provider, which trades the
accountless Lightning funding and open CORS that won this one the slot for a number; and
retiring the layer, which throws away reasoning that is still right.

*A standing ask, rewritten 2026-09-24.* The first ask — expose the served provider where a
browser can read it — cannot be met by a response field: what appeared is a *reported provider*,
the proxy's word about itself, in a body whose CORS headers a browser could read. `SEC-9` says
"A response's own report of the provider is compared, never shown as a count", and the
*observed* column stays a *may*. What is asked now costs them as little and is still missing:
document the field's semantics — the party that served, or an echo of the request; publish the
mapping from the display names it prints (`Z.AI`) to the slugs it accepts (`z-ai`); and confirm
or deny the upstream that `TRU-E2` now names by inference. Nothing here waits on any of it.

**OPN-4 — Weights-level diversity may not be enforceable.** *Closed 2026-09-12 by restatement.*
The runtime signal named the *inference provider*, not the weights behind it — and the
provider is a layer nobody configures, so there was nothing there to enforce either. The
honest position was the one `ARC-14` recorded at the time: report what was observed, promise
nothing forward.

*The signal situation changed, and not only for the worse.* On the chosen aggregator there was
no provider signal at all when this closed, so the sentence above described a signal that was
gone; a `provider` field has since appeared on one request path, as the proxy's own report
(2026-09-22, `docs/findings/2026-09-22-provider-routing.md`). But
the **weights are configured, not observed**: the harness picks the model per machine, and the
catalogue names which vendor made it, so distinctness across machines is enforceable **by
construction** rather than by inspection. What remains unverifiable is whether the proxy served
the model it was asked for — which is a smaller and better-shaped gap than "no signal reaches
the weights", and it is the same gap `TRU-E2` already names when it says the proxy can alter
everything it carries. **The provider layer now takes the same shape** (`OPN-23`, closed): it is
requested per machine rather than observed, and the same override caveat applies to both.

*What closed it:* `SEC-CLAIM` now states the condition that way — configured weights, distinct
by construction, with service-as-requested left to `TRU-E2`. A signal confirming the served
model would add an *observed* column; none has a candidate, and nothing waits on it.

*Amended 2026-10-06.* The historical "distinct by construction" account above is not what
the procured path currently delivers: `ARC-31b` says it "takes the highest-ranked candidate
it finds there" at session start. The configured-diversity gap is `OPN-27`'s question.
This note does not reopen the served-weights observability question closed here.

**OPN-1 — The SSH client.** *Closed 2026-09-08: the mechanism ran, and it ran on a phone.* An SSH implementation compiled to `wasm32-unknown-unknown` with
its transport swapped for a WebSocket. It gates, because nothing works without one.

*Recalibrated twice, and the second time changed the answer.* This was called the item most
likely to sink the plan. It is not, and two earlier characterisations of it were wrong:

- **"The architecture is unproven" — false.** Browser-resident SSH over a WebSocket-to-TCP
  bridge ships in production in several independent implementations.
- **"Every implementation is Go, so Rust means pioneering" — also false.**
  [`Ar4l/sshmux`](https://github.com/Ar4l/sshmux) is a Rust one, on `wasm32-unknown-unknown`,
  with Leptos CSR and a Trunk build and no npm — the stack the archived specification
  recommends, arrived at independently. **An existence proof, not a production deployment**:
  one author, no stars, July 2026. It settles reachability, not maturity.
- **The blocker cited was the wrong blocker.** russh issue #224 concerns WASI under
  wasmtime/wasmer, a different target with different problems, and it was never about the
  browser.

The known-good configuration is published: `russh` with `default-features = false` and the
`ring` backend, `ring` with `wasm32_unknown_unknown_js`, `ws_stream_wasm` for the socket, and
`getrandom_backend="wasm_js"` in rustflags (that last item has since become unnecessary — see
below). The one genuine blocker is that russh's current
default crypto backend does not support this target, which a feature flag settles
([ADR-0024](./docs/adr/0024-the-ssh-client-is-rust-following-a-known-good-configuration.md)).

**Size is settled too, and it favours Rust.** The reference deployment's WebAssembly module is
~1.5 MB raw and **~574 KB gzipped**, the whole application ~584 KB gzipped — terminal and UI
included — against ~4.94 MB for the Go equivalent (ADR-0024).

*Run 2026-09-07, and the mechanism holds.* A spike (`prototypes/wasm-spikes/`, findings in
[`docs/findings/2026-09-07-wasm-spikes.md`](./docs/findings/2026-09-07-wasm-spikes.md))
carried the configuration to russh 0.63.2, reached a real `sshd` through a WebSocket bridge,
authenticated with an ed25519 key derived in the page from 32 bytes — the shape `STA-22` will
hand it — and **refused a mismatched host key from the SSH layer, before authentication**,
reporting the pinned and the presented fingerprints. That is the `Changed{old, new}` status
`SEC-11` and `CHN-R4` want, and it cost two lines; the references' omission was a choice, not a
difficulty. The getrandom rustflag in ADR-0024 is no longer needed and nothing else in the
configuration changed. The SSH client alone is 308 KB gzipped.

*What closed it:* the spike's cases passed on a physical Android Chrome, which `OVR-1` now
names as the only tested platform; `CNF-79` carries the same cases for the real build. The
channel itself is now days from the spike, not weeks; the terminal and UI layer is separate
work.

**OPN-21 — A pinned TLS client inside WebAssembly.** *Closed 2026-09-08, alongside `OPN-1`.* The first stage cannot reach its vendor
API without one (`CHN-R1`, `CHN-12a`, `STG-3a`), so this gates alongside the SSH client.

*Run 2026-09-07; the belief was right in substance and wrong in one detail.* The same spike
terminated TLS 1.3 inside the module against `robot-ws.your-server.de` — the host Hetzner's
own documentation names — read Robot's real JSON response through the bridge, and **refused a
valid Let's Encrypt certificate presented by `api.hetzner.cloud` before any application byte
was sent**, which is `CNF-62`'s test as written. `rustls`'s verifier interface is replaceable,
checked at source, but the pin needed no custom verifier: a trust store holding exactly the
pinned issuing authority and nothing else *is* the pin, and the stock verifier then checks
chain, name and validity against it (`CHN-12a`). `ring` serves both clients, as `ADR-0024`
assumed. The detail nobody had written down: `rustls` does not compile for this target without
`rustls-pki-types`'s `web` feature, which supplies the clock. TLS costs 187 KB gzipped over the
SSH client alone.

*What closed it:* the same two cases passed on a physical Android Chrome (`CNF-79` carries
them for the real build). One fact is already dated: the pinned authority expires **2027-11-02**, which is
the first rotation `CHN-12a`'s cost clause will be paid on.

**OPN-6 — What Robot's rescue `host_key` field actually returns.** *Closed 2026-09-08: the
first stage ran by hand and `CNF-48` is recorded.* *Partly answered 2026-08-31, read-only,
against a real account.* The field **exists and is an array**, empty
while rescue is inactive. What it holds once rescue is activated — full public keys,
fingerprints, which algorithms — still needs one `POST`, which reboots the machine, so it was
not run.

The same session settled two other things. **Robot is not browser-reachable** (`CHN-R1`): a
previously recorded probe said otherwise and was wrong. And the installer catalogue was read
directly — AlmaLinux, Arch, CentOS Stream, Debian, openSUSE, Rocky, Ubuntu, with **no Alpine and
no NixOS** — so `ARC-24` and `STG-3`'s claim that custom installation is mandatory is verified
rather than inferred.

*What closed it:* one `POST`, one reset, and a disposable auction server. The activation
`POST` publishes **nothing**; `GET /boot/{n}/rescue/last` publishes SHA-256 fingerprints per
algorithm, no public keys, about 80 s after the reset and some 10 s before sshd answers, fresh
on every rescue boot. Both hops of the identity chain then closed with no trust-on-first-use
(`CHN-R1` rewritten, `STG-4` amended; `docs/findings/2026-09-08-first-stage-rehearsal.md`).
The same run found that the first stage's real cost is a machine that does not come back —
see `STG-20`.
