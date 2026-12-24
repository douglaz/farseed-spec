# 06 — The paths, and what each must demonstrate

## The paths and their gates
<a id="the-stages"></a>

This file describes the paths the system offers, around the general case: an operator with a
goal and no tenant
([ADR-0034](./docs/adr/0034-general-case-first-tenants-are-optional-skills.md)). It sets no
implementation order; that is decided elsewhere, and the stage list this file once kept is
archived, non-normative, in
[`docs/archive/2026-11-04-implementation-order.md`](./docs/archive/2026-11-04-implementation-order.md).
Each path and capability is admitted by its own rows in `07-conformance.md`.

**What each identifier below gates.** No identifier was renumbered when the stages were
re-drawn or removed; the ones written for the dedicated path say so here.

| Identifiers | Gate |
|---|---|
| `STG-21`; `STG-5`, `STG-6` where the installation is pinned, `STG-7`, `STG-9`, `STG-10`, `STG-12`, `STG-13`, `STG-14` | The LNVPS path. `STG-14` covers the LNVPS-path items in this row, not the dedicated path's |
| `STG-15`, `STG-16`, `STG-17` | The LNVPS path, as recorded measurements and provenance |
| `STG-1`, `STG-3`, `STG-3a`, `STG-4`, `STG-11`, `STG-20` | The dedicated path — the construction test bed now, and a path offered to an operator only with the admission group (`STG-23`) |
| `STG-2` | Nothing further: construction admission, closed 2026-09-08 |
| `STG-18`, `STG-19` | Nothing: they state what a passing path does not show |
| `STG-22`, `STG-23` | The capabilities each names, each under its own rows in `07-conformance.md`; `STG-23` also defines the admission group |

**STG-21 The LNVPS path is the owner's scenario: one machine on one invoice, no tenant.**
"Launch a VPS paid in Bitcoin on plain Arch and install Hermes with its own installer." An initial session works
from that goal alone (`ARC-11a`), under the ad-hoc profile (`ARC-44`), and the later session `STG-9` requires
re-enters the same machine with a goal of its own, whose provenance is governed by `ARC-11a`,
so the placement or rotation it performs has a goal to act on. The machine
is a VPS at LNVPS, created through a **typed adapter** using the per-machine identity decided
in ADR-0042 and paid for by a Lightning invoice from the operator's own wallet (`ARC-30`).
That identity is unavailable until T44's coordinated format and recovery amendment;
`SEC-5` row 22 still says "not derivable today".

**LNVPS root access.** The harness MUST enter as `arch` over pin-checked SSH,
authenticated by the existing per-machine client key, and acquire root through password-free,
non-interactive sudo for each job. This authorizes that route for jobs and for fresh privileged
collection of their root-only job records (`STA-20`), through the same login and elevation
route.
It introduces no elevation credential. The harness MUST NOT use an elevation password,
interactive prompt, direct-root login or alternate-login fallback, or depend on cached sudo
authentication to make a fresh connection work.

This route MUST remain usable with locked or disabled account password fields, after
lockdown, disconnect and reboot, on a fresh later-session authenticated connection with fresh
privilege acquisition (`STG-9`), and during model-free Replace (`STA-17`). In Replace it applies
to the `arch` account under that flow's existing old-key entry, key migration and held-machine
rules; it adds no dedicated-path relabel. After destructive reinstall, this route MUST be
usable on the new image once the existing reinstall confirmation, installation and
publication-history, new-pin admission and dispatch rules admit entry (`STG-20`, `STG-21a`,
`CHN-R7`). The retired pin grants no shortcut. Launch and collection both remain subject to
`SEC-11`'s host-key halt before root work. Neither reinstall success nor elevation diagnostics
supply successful job or check evidence; startup and collection outcomes belong to `STA-20`.

Before the first order under each machine's identity, the typed LNVPS adapter MUST submit the
operator's own email address to that account at the vendor. The harness MUST NOT submit that
address anywhere except to the vendor. The same operator address serves every machine's
separate account. LNVPS sends a single-use verification link valid for about a day; the
operator opens it. The harness MUST NOT create a mailbox or read the operator's mail. It MUST
wait as follows before submitting the machine's HTTP order through the vendor API:

Ordering waits for authenticated account status showing the expected email and email_verified=true under the expected machine identity. Read-only reconciliation remains permitted. For an unopened expired link, the operator may open the original link, then explicitly request same-address PATCH. Reissue depends on successful token clearing. If the original link is unavailable, clearing fails or replacement cannot be obtained, offer operator-led vendor recovery or abandonment; promise no automated resend.

For the resumable setup view, see `ARC-22`. The email handoff identifies the machine account
awaiting verification, even when the operator uses the same address for other machines. It
explains that opening the link and returning do not complete verification: the adapter checks
the matching authenticated account status above and retains the result durably before ordering.
The handoff exposes the expired-link route and its limits above, including the explicit
same-address PATCH request after successful token clearing and the external-recovery or
pre-order-abandonment fallback when reissue is unavailable. It offers no automatic PATCH.

Expected email means the recorded operator address byte for byte. False, absent/null field,
unreadable response, different address or different key does not verify; HTML success, PATCH
success and notification settings do not verify. The adapter obtains no mail/token, invents no
resend route and submits no alternate address to force reissue. Each reissue PATCH is explicitly
requested and obeys `STA-5` and `STA-24`. Operator-led vendor recovery is an unverified possible
external remedy, never a promised available API feature; supported harness fallback is
abandonment before any order. No harness recovery mechanism is added. That holds for the same
intended entry; a different approved entry replacing a never-sent one is `STA-22b`'s,
and its own submission to its own account is its own step there, not a repeat of the old one.
After a lost local store the
operator supplies the address again. A newly ordered machine reads automatic renewal on
(`docs/findings/2026-10-11-lnvps-phase-b.md`), and `ARC-30` says "nothing pays one for them":
after each order the adapter MUST turn the machine's automatic renewal off and read it back as
off before the machine is offered for delivery. For the predicate, see `STG-21a`, which says
"The same predicate is STG-21's delivery read-back."

First contact follows `CHN-R7`, admitted from `OPN-24`'s live published-key probe.
The phase-B finding records matching presented and published keys before and after reinstall
(`docs/findings/2026-10-11-lnvps-phase-b.md`); the integrated harness still owes the route's
conformance cases. LNVPS accepts no buyer boot configuration
(`docs/findings/2026-10-08-lnvps-research.md` §1), so attest cannot run there. The vendor's
own catalogue supplies plain Arch; Hermes is installed with its own installer as the
operator's application (`ARC-1a`). Another operator's goal may name Omarchy; the LNVPS
path's acceptance run uses the plain-Arch goal above (`OPN-25`). This machine uses no
notify channel (`CHN-17`) and needs no publisher Nostr relay for attest (`CHN-18`). Beyond
the channel and the journal, the path needs:

- **goal input, machine-class resolution and declaration approval** under `ARC-36a` and
  `ARC-39`;
- **`place_secret` and its scan/re-arm paths**, for the application's key (`ARC-43`, `SEC-5`):
  `CNF-95`'s LNVPS-path cases pass before the path delivers a machine to an operator (`OPN-28`);
- **the unpinned label, or a publisher pin for Arch** (`ARC-25`);
- **delivered against handed over with findings**, and a generic signed lockdown checklist
  (`ARC-17`, `OPN-14`), with the harness-composed listener and service-lifecycle evidence
  still owed there and model-written reports under `CNF-107`;
- **maintained-cloud recovery**, under the recovery row of `07-conformance.md`: export,
  Restore and Replace, including manual relay retirement (`STA-15`–`STA-17`);
- **invoice relay for a machine** (`ARC-29`, `ARC-30`);
- **interrupted resume** (`STG-12`); and
- **one re-entry** (`STG-9`).

LNVPS met `OPN-24`'s target criteria in the phase-B finding, and `CHN-R7` admits the
route. The LNVPS path still waits for the integrated conformance in `07-conformance.md`; a
failure there blocks its delivery to an operator. No replacement vendor or card account is selected.
At the 2026-10-09 amendment this criterion read "If LNVPS fails `OPN-24`'s target criteria,
stage 1 waits"; the phase-B result satisfied it.
The live Hetzner Cloud catalogue lacks Arch (`docs/findings/2026-10-08-lnvps-research.md`,
last section). The TCP relay and the LNVPS path's manual enrollment and retirement keep their existing
checks.

**STG-21a LNVPS operation confirmation MUST use the following operation-specific predicates.**
`STA-24` owns evidence admissibility and durability, `STA-5` the retry classes. These predicates
are based on the recorded source baseline, not live observations of deletion
([ADR-0042](./docs/adr/0042-the-vendor-identity-is-derived-per-machine.md)).

**Order and SSH-key registration.**

A validated recorded response correlated to the order confirms its retained returned VM id,
durably associated with the approved entry. Its recorded 2xx `VmStatus` must name that id.
Order confirmation establishes the returned or independently reconciled identity and approved-entry
association. It establishes no host creation, IP allocation, invoice production, payment,
boot or contact readiness. No automatic start route or history-based confirmation is added.

A returned VM id withheld under SEC-5 is recorded as received-present, confirms nothing and takes the lost-response reconciliation route. A qualifying listing establishes its own identity and approved-entry association; it does not reconstruct an erased returned id. A matching candidate with unavailable id or unproved cross-entry uniqueness cannot be adopted; withholding does not remove it from consideration. Preserve unresolved state until qualifying evidence or disposition.

Apply the complete, successfully decoded authenticated-listing predicate under the entry's recorded key. Match the recorded account key, image, client SSH key, every requested standard-template or custom-resource value, and ssh_key.id. Preserve the distinction between matching candidates and unrelated nonmatches, and the exclusion of candidates known to belong to another entry. A candidate equal to a retained literal recorded for another entry, mapped or quarantined, is not unassociated; equality to retained qualifying identity evidence attributed to another entry is an identity conflict under [Protected browser evidence v1 §3a](docs/design/protected-evidence-v1.md#3a-protected-operation-evidence). Perform the ownership filter on genuine evidence before display omission. Withholding a matching candidate's ID does not turn it into an unrelated nonmatch or remove it from the count. Unknown ownership cannot establish that a candidate is unassociated or be silently filtered away.

Automatic adoption requires exactly one qualifying matching candidate, a retained usable ID, no conflicting or unresolved ownership evidence and satisfaction of [Protected browser evidence v1 §3a](docs/design/protected-evidence-v1.md#3a-protected-operation-evidence)'s cross-entry exclusion. Zero matches leaves unresolved, including after unpaid purge; it never proves non-execution or authorizes another order. Multiple, conflicting or unprovable candidates require inspection and no automatic association, and the operator is shown that each may bill. Partial, truncated, malformed or failed listings confirm nothing. Durably append the selected identity, its approved-entry association and qualifying confirmation evidence before confirmation takes effect. This establishes its own identity, asserts no equality to an erased returned ID and never rewrites the old receipt. Disposition supplies no identity, uniqueness or success. Other operation-specific predicates are unchanged.

SSH-key registration is confirmed through the authenticated key-list read matching the recorded account and expected key material and any previously recorded key id; its mutation response is outside the narrow receipt exception. A lost insertion response does not authorise a duplicate insert.

**Stop.**

A recorded successful response correlated to this stop confirms the vendor-observed stopped state awaited by its handler. A subsequent cached stopped result adds no freshness. Without that response, confirmation requires a vendor observation causally established as post-dispatch; otherwise the stop remains unconfirmed.

At the recorded API baseline no cache timestamp rule establishes that causality. A lost/error/timed-out response therefore leaves stop unresolved until qualifying evidence or disposition; no currently identified status-read-only predicate qualifies. No hypothetical future refresh capability is silently implemented. Unknown/default/running/unproved-fresh stopped results and read errors confirm nothing. A subsequent running read is shown and does not retroactively rewrite or reopen a settled call. Stop establishes neither destruction nor the end of billing or placed-secret duties.

**Restart.**

Only a recorded successful response correlated to this exact restart request confirms the vendor’s report of successful hard-reset task completion. It does not establish a completed guest boot or service survival. Running is a separate readiness condition. Without that response, the available status predicate cannot confirm restart.

Clarification of readiness: a running status satisfies only any independently specified running-state check; it establishes no guest/service readiness and adds no new readiness gate. Lost/error/timed-out response leaves the restart unresolved until disposition or genuinely qualifying future operation evidence, not a status-field inference. Running, lower/same uptime, key equality or power transitions cannot identify this reset. No boot-id read/job output/keyscan confirms it; permitted changed-boot evidence can establish only that old jobs ended. `ARC-43` owns separate survival evidence and the dedicated-path `delivery_reboot` exception.

**Renewal-off.**

Renewal-off is confirmed by a successfully decoded authenticated machine read under the expected machine identity, naming its recorded id, with auto_renewal_enabled=false and a present subscription_id matching the subscription previously durably associated with that entry. Retain the evidence before clearing the barrier. The authoritative postcondition can confirm after a lost write response. True, missing/mismatched subscription, missing baseline association, unreadable/malformed response, or the documented false/None fallback leaves unresolved. The same predicate is STG-21's delivery read-back. Abandonment renewal-off still waits for confirmed stop. Neither assignment nor stop establishes billing has ended or the machine has been destroyed.

`STG-21` says "after each order the adapter MUST turn the machine's automatic renewal off and read it back as
off before the machine is offered for delivery."

**Reinstall.**

Publication-based reinstall confirmation requires a complete nonempty publication durably recorded for the immediately preceding installation before dispatch, followed by a post-dispatch running status carrying a complete publication satisfying every CHN-R7 earlier-group disjointness and current-group containment rule. Without that baseline or another expressly admitted discriminator, reinstall remains unconfirmed. Observing the intervening empty publication is unnecessary.

`CHN-R7` says "A complete candidate
for the current installation MUST share no fingerprint with any observation or installed-system
pin from any source in any earlier installation of that machine, including incomplete
observations, refused complete candidates, and groups older than the last one."
`CHN-R7` also says "Within the
current installation, a complete
candidate MUST contain every fingerprint previously observed there: a partial reading can
become complete, but no observation can be contradicted or forgotten."

No other discriminator is admitted. `STG-20` owns the installation's dispatch boundary;
`CHN-R7` owns publication-history retention, candidate admission and host-key pin admission.
Image id, power/uptime changes and a reinstall 2xx establish no completion. Timeout or lost
wait establishes neither failed nor ended. A clear can be intermediate and does not confirm
reinstall. An empty prior group can admit a pin under `CHN-R7` but cannot confirm this
reinstall; the cloud barrier and existing permitted-read rules still apply independently.
For pin admission, `CHN-R7` says "a complete
publication satisfying these comparisons can do so here."

An old-key observation retained after dispatch can prevent later confirmation in that
installation; the quoted publication-history rules are retained, with no recovery promised.
`CHN-R7` also owns the wait maximum and vendor/address-scan trust
residual; the cloud barrier permits no SSH to manufacture cloud evidence.

**Deletion.** Complete authenticated inventory absence alone establishes only absence from
that account. Ordinary transfer returning 403 does not establish deletion. No stopped state,
elapsed `deleting_on`, loss of SSH, wrong-account/partial/malformed listing, transport/auth error,
standalone 404/500 or operator assumption/disposition establishes completed deletion.

Vendor deletion is confirmed when, under the machine's recorded key, `GET /api/v1/account` reads the operator's verified address, the complete `GET /api/v1/vm` listing omits the machine's associated id, and `GET /api/v1/vm/{id}` answers 404. None of these confirms it: a 403 (another owner), a 5xx, a transport or decode failure, a passed `deleting_on`, `stopped`, or lost SSH. Without the key, no read confirms deletion, and the placed-secret duties continue.

The account body must read `email` equal to the recorded operator address byte for byte with
`email_verified=true`. The 404 must carry the vendor API's decoded JSON error body over
browser-terminated vendor TLS under the recorded key; a bare or undecodable 404 is insufficient.
Refuse 401 or 403, whether caused by another owner or authentication. `STA-24` owns the durable
constituent evidence record; `ARC-22` and `SEC-5` own the consequences.

The combined reads are admitted despite the verified administrative transfer/purge races
recorded in `TRU-E1` and ADR-0042, on the accepted assumption that a staff transfer is improbable.
This is accepted vendor risk, not proof of host destruction in every source-permitted execution.
No operator-carried vendor-evidence path, including attestation retention/display, is admitted.
A later settled subscription payment can un-delete the same id and queue a rebuild. No
post-confirmation reappearance handling is specified: the resulting billing-display gap remains,
and completion does not claim permanent id absence or coverage of that gap. This adds no pin,
placement, association or contact authority for a reappearing id.

**STG-22 The untyped capabilities: a vendor with no adapter, where the browser can reach its
API.** Such a vendor is reached through an untyped vendor scope on `SEC-4`'s conditions, and no further than
the channel goes: `CHN-12b` says "an arbitrary service refusing browser CORS is out of reach for
untyped calls". Beside it: the jump-host route (`CHN-R6`), with LNVPS as the jump vendor if
it meets that route's conditions (`CHN-R6`, `OPN-24`); bound sets of more than one machine (`SEC-1`); and a second vendor, which is what closes
`OPN-5`. An untyped vendor scope needs the jump host for its machines' first contact (`SEC-4`),
and the jump host needs a jump vendor whose creation the harness composes through a typed
adapter and whose host key it can pin by a route `CHN-R6` admits. None of these is enabled
before its row in `07-conformance.md` passes.

**STG-23 The admission group: tenants, as skills, the dedicated path offered to an operator, and a post-harness handoff.** lnrent's skill, on the dedicated path. And
btc-policy's vault, with everything it brings: a declared independence bound, sealing, the
coordinator, concurrent sessions and the trust panel. What shape those take is `OPN-27`.
Tenants (lnrent, btc-policy), offering the dedicated-server path to an operator, and a
post-harness handoff profile form one admission group. None is enabled until lnrent's
delivery declaration, briefs 2–3, the Robot lockdown checklist and `OPN-27`'s closure all
exist, the dedicated row passes on the integrated harness, and the conditions
`07-conformance.md` sets before the LNVPS path delivers a machine to an operator hold.
btc-policy's own rows (sets above one, its declared bound, sealing, the coordinator) also
apply to it.

## The construction test bed: one machine on a dedicated server

**STG-1** The construction test bed is **one machine on a dedicated server, over the full
channel**: rescue, a pinned host key at both hops, an install through the box plane, one
re-entry. It is where construction exercises the channel, the pinning chain, the box plane and
the transcript before any path's vendor is ready, and its rehearsal evidence and brief 1
stand. It gates no path by itself; it gates offering a dedicated-server path to an operator,
which is in the admission group (`STG-23`).

*What this requirement used to say* was that the first stage provisions one lnrent box on a
dedicated server — one session, one machine, one real tenant
([ADR-0018](./docs/adr/0018-first-stage-is-one-lnrent-box-on-dedicated.md), superseded by
[ADR-0034](./docs/adr/0034-general-case-first-tenants-are-optional-skills.md)). The
owner's scenario is now `STG-21`'s LNVPS path. Neither the tenant's daemon, nor brief 3, nor
lnrent's declaration gates it.

**Dedicated came first because it was the only place the identity chain closed.** On Cloud
there was no way to obtain a host key without trusting first contact — `CHN-R2` is dead,
`CHN-R3` is abandoned, `CHN-R5` is unproven. On dedicated it closes at both hops. The corollary
is that Robot offers no boot-time user-data at all, so nothing can be done to the machine
except through the channel: a cost the test bed accepts, not a benefit it seeks. What changed
is not that argument but what is refused: a first contact with no pin is no longer a route of
last resort (`CHN-R4`), so the cloud path's own route has to run before anything ships there;
at LNVPS that route is `CHN-R7`, admitted from `OPN-24`'s probe.

**STG-2 Construction gates on the installation and identity-chain rehearsal, once, first.** Activate rescue on a
disposable dedicated server; read what `host_key` actually returns; read what the automatic
Linux install operation returns in the same sitting; rehearse the ceremony end to end; then
write the briefs from the captured install transcript. "By hand" means no harness code:
`curl` against Robot and `ssh` from a workstation, scripted only so that every value is
captured once and no credential is typed twice (`prototypes/first-stage-rehearsal/`).

**Run 2026-09-08** (`docs/findings/2026-09-08-first-stage-rehearsal.md`). The three briefs
the dedicated path was planned around are: **(1) install** — from a pinned rescue session to an installed,
reachable system whose host keys the harness already holds; **(2) lock-down** — harden and
demonstrate against the tenant's delivery declaration (`ARC-39`, `ARC-17`); **(3) the
tenant's daemon** — installed and started to the tenant's declared lifecycle, authored from
the tenant's declaration rather than by this project (a brief keyed on the tenant's software
is the tenant's, ADR-0030; the publisher still signs it, `ARC-40`). Rescue activation and the
host-key pin are **not** brief content: they are the harness's typed ceremony (`CHN-R1`,
`STG-4`), deterministic by design, and no improvising model owns the identity chain. Only
brief 1 has evidence today and is written
([`docs/briefs/01-install.md`](./docs/briefs/01-install.md)); briefs 2 and 3 wait on a
lock-down checklist (`OPN-14`) and a delivery declaration that do not yet exist, and they gate
the admission group (`STG-23`), not the LNVPS path.

The reason is that the two risks are wildly mismatched, and research has widened the gap
rather than narrowed it. The SSH client is no longer a bet: a deployed Rust implementation
exists on the same target, with the same UI and build stack this design specifies, and its
configuration is published
([ADR-0024](./docs/adr/0024-the-ssh-client-is-rust-following-a-known-good-configuration.md)).
The September 8 rehearsal resolved the question about Robot's rescue response (`OPN-6`)
and cleared the way for harness construction. Delivering on the LNVPS path requires what
`STG-21` lists and the integrated acceptance checks in `07-conformance.md`. A successful
installation rehearsal admits no path and no capability.

## Why the install runs from inside rescue

**STG-3** Two reasons, both load-bearing, and neither was previously recorded:

1. **The rescue endpoint is what publishes the host key** — precisely, `/boot/{n}/rescue/last`
   publishes the booted rescue system's fingerprints about 80 s after the reset (`CHN-R1`,
   run 2026-09-08). On the dedicated path it pins out of band without
   putting a private key in user-data; LNVPS has its own installed-system route (`CHN-R7`).
2. **The chosen distributions are not on offer.** Robot's automatic Linux installation takes a
   fixed catalog, and neither Alpine nor NixOS is in it (`ARC-24`). Custom image installation
   is therefore mandatory on this path rather than the optimisation ADR-0011 calls it.

Either reason alone would justify rescue. Together they close the question of whether a
single typed install operation could replace the whole flow: it could not, because it cannot
install what this design runs.

## The sequence

```mermaid
sequenceDiagram
    participant OP as Operator
    participant B as Browser session
    participant RB as Robot API
    participant RL as Relay
    participant M as Machine

    OP->>B: bind this session to this machine
    Note over B: derives a keypair for<br/>THIS machine only — SEC-1, STA-22
    Note over B,RL: Robot serves no CORS headers, so these<br/>ride a browser-terminated TLS session<br/>pinned to Robot's issuer — CHN-12a, STG-3a
    Note over B,RL: Relay destination sources and admission — CHN-16
    B->>RL: open tunnel to Robot
    B->>RB: register client public key (typed op 1)
    B->>RB: activate rescue with that fingerprint (typed op 2)
    RB-->>B: generated root password, no host-key fingerprint
    Note over B: redacts root password before recording — SEC-5 row 9
    B->>RB: reset, to boot into rescue (typed op 3)
    B->>RB: poll /boot/{n}/rescue/last after boot
    RB-->>B: booted rescue host-key fingerprints
    Note over B,RL: Server destination source and admission — CHN-16
    Note over B: pin the rescue fingerprint before SSH
    B->>RL: open WebSocket
    RL->>M: TCP :22
    B->>M: SSH, verified against the pinned key — SEC-11
    Note over B,M: no trust-on-first-use at this hop
    B->>M: write the system, per command, recorded first — ARC-8
    M->>M: pull artifact, verify against the bundle's pin — ARC-25
    Note over M: installed system's host keys<br/>generated HERE, per machine
    B->>M: read the installed host keys, before reboot
    Note over B: pins them — no TOFU at this hop either
    B->>RB: reboot into the installed system
    B->>M: SSH, verified against the second pinned key
    B->>M: harden · demonstrate lockdown · start what the declaration calls for
    Note over OP,M: later: a second session re-enters<br/>over the same pinned channel
```

## Acceptance

The identifiers in this section were written for the dedicated path. The table under *The
paths and their gates* says which of them gate the LNVPS path.

**STG-3a Every Robot call rides the tunnel, not `fetch`.** Robot serves no CORS
headers at all, so no browser origin can read its responses (`CHN-R1`, verified 2026-08-31).
The typed adapter therefore opens a TLS session inside the browser, pinned to Robot's issuing
authority, and carries it over the relay as ciphertext (`CHN-12a`). The relay learns a
destination and nothing else, and no trusted party is added. The relay used here must cover the
vendor's HTTPS port. The publisher default does not (`CHN-11`), so the operator enters one that
does.

This is a prerequisite the dedicated path did not previously have; it gated as `OPN-21` until the spike
of 2026-09-07 closed it, and `CNF-62` carries it for the real build.

**STG-4** The session registers its SSH client public key with Robot as a **typed
operation** — Robot's `authorized_key` field takes fingerprints of keys already registered
there, not raw keys — then activates rescue the same way, passing that fingerprint, and
triggers the reboot the same way, since activation only configures the next boot and the
reset call is its own typed operation. It then polls `/boot/{n}/rescue/last` until the booted
rescue's host-key fingerprints appear — the activation response itself publishes none — and
connects with **no trust-on-first-use at either hop**: the rescue key is pinned from the
API, and the installed system's host keys are generated inside the rescue session, per
machine, and read before reboot. **Run 2026-09-08, both hops, on a disposable auction
server** (`docs/findings/2026-09-08-first-stage-rehearsal.md`). The activation response also
carries a generated **root password**; it is never used on this route, and it is **redacted
before the response is recorded or reaches a model**.

For the ordinary install ceremony's relay-destination source and signed-addition
admission, see `CHN-16`.

**Every Robot mutation journals intent before it is sent (`STA-4`) and is confirmed by
observable state, never by its own response and never by a clock.** `POST /reset` returns
`running` immediately and carries no request identity, and `/rescue/last`'s `boot_time` is
zone-less local time, so neither can be compared to the browser's intent. The predicates are:

- **Activation** is confirmed when `GET /boot/{n}/rescue` reports `active: true` **and** its
  `authorized_key` echoes exactly the fingerprint of the machine's registered client key and the requested OS.
  Active with another key is a stale activation, not this one.
- **The reset into rescue** is confirmed when `/rescue/last` shows a host-key set **sharing
  no fingerprint with the one journaled before the reset** — every rescue boot has fresh keys
  (`CHN-R1`).
- **The reset into the installed system** is confirmed when sshd answers with the installed
  pin. The rescue rekey's reset back after `STA-17`'s root-label stop is confirmed instead when
  sshd answers with a key `STA-17`'s scoped host-key read found, and that answer admits no
  connection.
- **Key registration** is confirmed when the account's key listing carries the machine's client
  key under the fingerprint the intent recorded. Its resource is the machine's approved entry
  (`STA-24`), and an unresolved registration blocks the activation that would name the
  fingerprint.

**None of these has a negative form.** A rescue sshd still answering after the reset call shows
the reset has not landed, not that it will not; `/rescue/last` unchanged means the same. "It
did not happen" is therefore always the operator's disposition (`STA-24`) and never evidence,
and whether a Robot reset can be delayed or dropped is not known: the rehearsal's three cycles
at about eighty seconds are the only data.

Immediately before **every** reset into rescue, including the ordinary install ceremony's
reset with no disposition, the harness MUST read the activation predicate again and durably
journal the read (`STA-3`). It MUST dispatch the reset only if that immediately preceding read
still confirms the activation; a non-confirming read or a failed append is shown as the refusal.
The residual window and its bounds are `STA-24`'s paragraph beginning "A reboot between that read
and the reset leaves a window". The companion carries only one reset kind. It carries this rule
only for the reset a reinstall approval binds, through the newest durable activation read since
the approval (`TauWeb.Dispatch.admit`): it cannot carry "immediately preceding"
or the failed-append refusal, since a failed read append leaves an older confirming read newest.
Every other reset retains its existing companion admission.

Anything not confirmed stays unresolved under `STA-8` and the operator decides; the adapter is
reconcile-before-retry (`STA-5`), and a second request for the same mutation under a new call
id is refused while the first is unresolved (`STA-24`). `STG-11` is the test, and `CNF-38` lists its cases. The host
keys are read and the pins journaled by the harness's own `ready_to_reset` job before the
reset is offered (`ARC-43`), except for that reset back, whose keys `rescue_host_key_read`
reads (`STA-17`). The order above — each mutation dispatched once its predecessor is
confirmed, and the box-plane work only after the reset is — is `TauWeb.Dispatch.ceremony_trace`
(ADR-0032), decided.

**STG-5** The system is installed and hardened entirely through box-plane work over the
pinned channel, **command by command**, each recorded before transmission (`ARC-8`), and the
transcript matches what was sent. On a vendor catalogue image, that covers what the session
installs and hardens after first boot.

**STG-6** The artifact the install pulls is **verified against a value supplied by the browser
from the signed bundle** (`ARC-25`), and a mismatch halts the install. The URL pinned is the
immutable versioned one, never a moving alias. The download and the comparison are the
harness's `fetch_artifact` job (`ARC-43`); the model requests it and never reports a hash.

**The harness MUST record the distribution and both layers of artifact admission** (`ARC-25a`):
the bootstrap URL/hash and the package/cache signing keys and repository policy. On Alpine,
record the repository branch, index digests and installed versions; on NixOS, record the
source revision and cache keys. Neither path may report the bootstrap hash as covering the
complete installed system. Reject untrusted package signatures before delivery (`CNF-67`). An
unpinned installation records that it is unpinned, and names neither layer (`ARC-25`).

**STG-7** The machine ends **delivered**: locked down and demonstrated, the deliverable of
`ARC-17`, with the software its declaration calls for running. On the LNVPS path that is
the operator's application; a tenant's daemon is in the admission group (`STG-23`).

*`STG-8` retired.* It required a real tenant outcome — a published listing and a delivered
order — or a written statement of why not. Both halves were wrong. The first tested **lnrent**
rather than tau-web, which is the boundary ADR-0016 exists to draw. The second was an opt-out,
making it the only criterion here an essay could satisfy. What the harness owes is covered by
`STG-7` against `ARC-17`, and that a declaration exists at all is `CNF-49`. Identifiers are not
positional, so nothing renumbers.

**STG-9** The machine is **maintained**, and the story is exercised: at least one later
session re-enters over the same pinned channel and re-runs the check.

**STG-10** No credential the harness holds — the vendor credential, a vendor-generated root
password in a typed adapter's response, the session inference key, the SSH client private
key, the relay key — appears in a request to the app origin, in any model request body, or in
any log; and none appears in origin-private storage, local storage, or service-worker caches
outside the encrypted-at-rest store `SEC-5` names. A placed application secret meets the same
on the way in (`CNF-16`); once on the machine it is within reach of every model with root
there, and only its exact copies are redacted from output, under `SEC-5` row 12's caveat and
its scan's stated limits. What a model reads under an untyped vendor scope is `SEC-4`'s to
state, and the LNVPS path has no such scope. `STA-23` says "An ordinary visibility-only hide MUST NOT end or pause an unlocked session, clear its runtime authority, or invalidate its approvals."
and "Explicit app Lock, pagehide including entry to the back-forward cache, reload, worker shutdown, freeze and discard MUST NOT end a session."
Killing the worker requires a new unlock and replay, never a plaintext fallback.

**STG-11** A rescue activation or its reset, interrupted between intent and confirmation,
then resumed, results in exactly one rescue session and one install.

**STG-12** An install interrupted mid-run by app Lock, page/worker loss, browser suspension
or a dropped session, then continued or recovered, MUST **converge** rather than duplicate.
`ARC-10` says "A brief MUST be safe to re-run from the top."
`STA-23` says "Phones may freeze or discard the page without a final callback; no background execution window, memory survival, socket continuity or timely cleanup is promised."
`STG-14` says "All of the above pass on a physical Android Chrome, through a normal HTTPS URL, with no install."
and "iOS Safari is not a test target (`OVR-1`)."
Exercise both a surviving worker after suspension and same-session reconstruction after genuine worker loss (`STA-23`); an ordinary hide
alone is not evidence of either interruption. Required target-device evidence remains physical
Android Chrome; investigation on iOS supplies no acceptance predicate here.

**STG-13** A channel access that does not present the bound machine's own keypair — however
well-formed the attempt — is **refused, by SSH**. With one machine, nothing exercises the
access rule by accident: this predicate shows the refusal is enforced by mechanism rather
than satisfied by scarcity, and it is distinguishable from `STG-9`'s re-entry precisely
because binding is the operator's act, not the connection's.

**STG-14** All of the above pass on a physical Android Chrome, through a normal HTTPS URL,
with no install. iOS Safari is not a test target (`OVR-1`).

## Measurements, required but not pass/fail

**STG-15** Peak memory of one session during a full install, on Android Chrome, with
the five-session projection stated against that platform's tab budget. The concurrency
decision (`ARC-13`) rests on five sessions sharing a phone, chosen against an acknowledged
high memory risk, and no number has ever been taken. One session is what the LNVPS path's
acceptance runs, which makes it the only cheap opportunity to learn whether five is possible.

**STG-16** Wall-clock duration of a full install over the channel, and the transcript size it
produces. *Measured by hand 2026-09-08, not yet over the channel:* rescue activation to a
pinned login on the installed Alpine in **4 min 34 s** when nothing goes wrong (reset →
rescue pin 82 s; install 60 s; reset → installed sshd 69 s), transcript 16.9 KB. The
rehearsal itself took 2 h 27 min, because a machine that does not boot is invisible over the
network and the recipe was wrong four times; see `STG-20`.

## Provenance on the LNVPS path

**STG-17** Provenance is still recorded — vendor, model, requested provider, surviving reload
and restart — and the per-layer counts are still shown per `SEC-9`. On the procured path the
model recorded is the candidate `ARC-31b`'s session-start selection took, never the first slug
of the order. All three read one: one set of weights, one proxy on the procured path, one
requested provider, and no proxy entry at all under local inference. The provider column
carries its *requested* label even at one machine, because a path that shows the label
correctly is worth more than one that shows a number nothing produced. The smaller claim,
stated as numbers.

What waits is comparison: with one machine there is no collision to display, so the collision
display and the operable panel arrive with the tenant that needs them. And
`bundle/inference.toml` carries a candidate order (`ARC-31b`) ordered for availability and not
for strength, so `ARC-16`'s middle rung has no stronger model to escalate to. `ARC-16` says
"then escalate to a stronger model behind the same proxy", and the harness **MUST NOT** use the
candidate order as that rung. At LNVPS, while the in-setup replacement order is not
enabled, the harness offers rung one only; abandonment and a separately approved new setup
stay outside the setup (`tw-ae7` C). Once that order is admitted (`07-conformance.md`,
"Before enabling the in-setup replacement order at LNVPS"), `ARC-16`'s third rung at LNVPS
takes `ARC-22`'s form. An
availability fallback on a successor session is new weights on that machine and stays inside
`SEC-1` like any other configured model — `SEC-1` says "A model that has touched a machine
counts as touching it until that machine is destroyed".

## What the LNVPS path does not test

**STG-18** Stated because a passing LNVPS path would otherwise read as a working product.

- **Acquisition beyond one invoice.** The LNVPS path buys one machine by one invoice through
  ADR-0042's per-machine identity. An in-setup replacement order and a second vendor
  (`OPN-5`) are not enabled until their `07-conformance.md` rows pass; on the dedicated test
  bed the server is already rented.
- **Relay enrolment.** The operator's relay **public** key, derived from the seed (`CHN-15`),
  is handed to the publisher out of band and recorded by hand. Nothing secret crosses and
  nothing is pasted into the app. The publisher configures the allowed public destinations
  and connection/probe limits ([paid-tcp-relay][relay-source] `PAS-6`, its `bundle/timing.toml`); fresh
  challenge authentication, destination restriction and private-address refusal still apply
  (`CNF-81`, `CNF-87`). There is no purchase flow or automated reacquisition story;
  that is `OPN-2`. Manual replacement follows `STA-17` and the LNVPS path's recovery row.
  For publisher-default relay location, see `CHN-19`.
- **That the application works.** Hermes's functional behavior, and whether its provider
  answers, are not gates of the LNVPS path; the delivery claim is bounded by `ARC-1a` and `ARC-17`.
  Listing that provider in the trust display (`TRU-E12`, `CNF-103`) still is.
- **Inference funding.** Assumed already funded.
- **A vendor with no adapter, and any set but one machine.** Untyped vendor scopes, the jump host and
  bound sets above one are `STG-22`'s, under their own row; tenants are the admission
  group's (`STG-23`).
- **The general tunnel.** Only the **pinned** kind is built (`CHN-12a`), for a vendor known at
  build time. Reaching an arbitrary CORS-refusing service needs `CHN-12b`'s certificate-authority
  store, which `OPN-20` still prices and the LNVPS path does not touch.
- **A phone-only non-technical operator getting started at all.** A developer can pass every
  predicate above while the target operator still cannot begin. That gap is the product
  thesis, and nothing on the LNVPS path measures it.

**STG-19 "If the maximal path works, the rest is subsetting" is too strong.** The dedicated
test bed demonstrates the channel, the pinning chain, the box plane, the transcript and one
re-entry. It demonstrates **none** of: attestation (`CHN-R5`), boot-time user-data,
recovery-sheet handling, second-vendor reachability, concurrent sessions, federation formation,
or threshold isolation. Those are orthogonal systems, not subsets of it: the LNVPS path
walks recovery-sheet handling on its own evidence, attest remains a separate route's
evidence, and the rest arrive with `STG-22`'s capabilities and the admission group
(`STG-23`). The honest claim is
that the test bed de-risks the channel, which is the item everything else waits on.

**STG-20 A machine that does not come back is reinstalled, not diagnosed.** A dedicated server
that fails to boot after the install is **invisible over the network**: the vendor API reports
`running`, nothing answers, and no log can be read. The rehearsal of 2026-09-08 hit this five
resets in a row, for four different reasons, and none was findable from the browser. So the
harness's response is `ARC-16`'s bottom rung applied to this path: if the installed system
does not answer on the channel within `installed.wait_max` (`bundle/timing.toml`) of the
reset that should have booted it, the session declares the install failed, tells
the operator, and **offers a return to rescue and reinstallation from the brief** — the same
ceremony, and cheap (about five minutes when it works). **Each readiness probe is the pinned
SSH attempt itself**, every `installed.probe_interval`: a TCP refusal or timeout means sshd is
not listening yet and the wait continues; anything sshd says — success, or a pin halt — ends
the wait one way or the other. A bare connect-and-close probe is never used, because it
accrues OpenSSH's per-source penalty (`ARC-41`) and the harness would read its own lockout
as an unbootable machine.
Unreachability is not proof of boot failure: a relay or network outage can look the same.
The timeout does not clear an unresolved action or authorize a wipe. The operator must choose
the destructive reinstall, with the selected disks shown; normal typed approvals and journal
ordering apply. Resume first follows `STA-20b`. That separately approved destructive reinstall
opens a new installation when it is **dispatched**: the reset into rescue on a dedicated server,
or the vendor's reinstall call at LNVPS. Choosing it or recording its disposition does not move
that boundary. At dispatch the old installed-system pin retires and the new `ready_to_reset` job
read can establish its pin before the reset into the installed system. Any other rescue reset,
reboot, restart, Restore or non-destructive key recovery does not open that boundary.

A reinstall approval is the separately journaled typed approval of a dedicated destructive
reinstall, bound to its reset call, entry, approved facts and the session it was rendered for,
never a generation. This approval exists only on the dedicated path; at LNVPS the reinstall call
is itself the dispatch, so no approval waits. `STG-4` says "It MUST dispatch the reset only if
that immediately preceding read still confirms the activation". For the reset the approval
binds, that activation MUST have been dispatched since the approval; otherwise the reset is
refused, not dispatched without opening an installation.

A disposition recorded since the approval does not withdraw it.
`TauWeb.Dispatch.approved_reinstall_after_done_disposition` and
`TauWeb.Dispatch.approved_reinstall_after_not_done_disposition` retain the approval through
continuing dispositions. Only the operator's journaled withdrawal, naming the entry, the reset
call and the approval, withdraws a reinstall approval.
An approval **stands** from its record until its reset is dispatched, a matching withdrawal
is recorded, or the session it was rendered for ends; several approvals for an entry stand
independently. Standing reads the journaled approval and `STA-23`'s End fence, including
after replay. `SEC-4` says "A typed operation that names an existing machine
MUST be authorized against the calling session's binding". `STA-23` says "No unload callback is relied on for journaling."
A surviving local interruption keeps the approval; an actual End makes it no longer usable,
needs no withdrawal and opens nothing. Fresh applicable no-pin acceptance for a newly approved
reinstall remains `SEC-14`'s. A withdrawal of an approval whose reset was already
dispatched is refused and records nothing. A re-approval is newer and
starts again: it stands and its reset needs an activation dispatched since the re-approval.
Never issuing the reset is not a withdrawal. Replay alone ends no session or standing approval. A withdrawal whose append fails is not recorded (`STA-3`),
so the approval still stands. Choosing to keep
the reinstall approval journals nothing further.

`STA-23` says "An ordinary visibility-only hide MUST NOT end or pause an unlocked session, clear its runtime authority, or invalidate its approvals."
A standing undispatched approval of the surviving rendering session therefore remains usable
while hidden and after eligible same-session resume following Lock, reload or worker loss,
including for a disk-wiping reinstall. No new approval is required merely for that interruption. Its reset still requires the original approved facts, binding, standing
approval, a rescue activation dispatched since that approval and the immediately preceding
durably journaled read confirming that activation. `STG-4` says "Immediately before **every** reset into rescue, including the ordinary install ceremony's reset with no disposition, the harness MUST read the activation predicate again and durably journal the read (`STA-3`)."
It also says "It MUST dispatch the reset only if that immediately preceding read still confirms the activation; a non-confirming read or a failed append is shown as the refusal."
Hiding, transport loss or return supplies
none of these facts and does not clear an unresolved call. The standing-approval/withdrawal
display remains accurate on return; there is no new acknowledgement or guaranteed withdrawal
interval before an otherwise eligible reset. A separately chosen destructive disposition
retains its own flow and dispatch checks. Actual session end still makes its approval no
longer usable, not withdrawn; no return revives it.

Wherever an undispatched reinstall approval stands, the harness MUST show it with a withdrawal
offer, for each such approval whose rendering session still runs. The harness MUST show an
undispatched approval of an ended session as no longer usable, with no withdrawal offer, and
say that approving again in this session is the way on. That makes a new approval for this
session's reset call, whose rescue activation must be dispatched since the new approval and
still confirmed. The withdrawal screen MUST say that a standing reinstall
disposition still opens the installation through its own reset. After a withdrawal, when no
unresolved call bars the reset (`STA-24`), the reset the approval named MUST be refused,
naming the withdrawal, including when a destructive reinstall disposition stands and its own
activation is confirmed. That disposition opens the installation only through a reset of its
own, another call.

Amended 2026-10-17: `TauWeb.Dispatch.installationOf` also carries the separately approved
dedicated reinstall, with or without a disposition. Its pair is
`TauWeb.Dispatch.approved_reinstall_boundary_refused` /
`TauWeb.Dispatch.approved_reinstall_boundary_admitted_without_guard`.
The reset's activation condition has the pair
`TauWeb.Dispatch.approval_reset_requires_rescue_refused` /
`TauWeb.Dispatch.approval_reset_requires_rescue_admitted_without_guard`.
`TauWeb.Dispatch.approved_reset_without_activation_opens_nothing` and
`TauWeb.Dispatch.approved_spent_activation_opens_nothing` now show that reset refused, with no
installation opened; `TauWeb.Dispatch.unrelated_rescue_reset_opens_nothing` and
`TauWeb.Dispatch.second_rescue_reset_opens_nothing_more` retain the other non-boundaries.
Withdrawal has the pair `TauWeb.Dispatch.withdrawn_approval_reset_refused` /
`TauWeb.Dispatch.withdrawn_approval_reset_admitted_without_guard`.
`TauWeb.Dispatch.replaced_reinstall_keeps_approval` and
`TauWeb.Dispatch.replaced_reinstall_withdraws_approval` carry the replacement's two routes;
`TauWeb.Dispatch.withdrawal_after_dispatch_refused` carries the refused withdrawal, and
`TauWeb.Dispatch.withdrawn_reset_under_reinstall_refused` the disposition's own reset.
`TauWeb.Dispatch.unresolved_activation_before_withdrawal_shown` carries the unresolved
activation shown before the withdrawal.
`TauWeb.Dispatch.ended_session_approval_refused` and
`TauWeb.Dispatch.successor_reapproval_opens_installation` carry session succession through
the approval's binding.

The harness MUST always show the model the current installation id `<machine>-<n>`.
`<machine>` is the lowercase hexadecimal, without leading zeros, of the machine-family index
the machine's entry holds under the journal's current seed or, until Replace migrates it
under `STA-17`'s condition (including its dedicated-machine relabel confirmation), under the
retired seed (`STA-22b`). Machine indices are distinct among machines allocated
under the current seed. A retired-seed index can coincide with a migrated machine's new index.
`n` is the journal's installation ordinal in decimal without leading zeros, starting at zero
per machine. It is derived from the journal, unchanged across restart and Restore, with no new
journal field except, on one path, the acceptance record `STA-17`'s rescue rekey journals. After
that rekey of a dedicated machine, `n` counts from the ordinal the operator accepted there as a
proposal, read from that acceptance's journal record or, after Restore, from the partial
history `STA-16` restores; the shown id is pending, marked unconfirmed, until a read shows it
on the disk or a destructive reinstall of the machine is dispatched. When that rekey stops after
a successful new-key login with no ordinal accepted (`STA-17`), `n` is the journal's own
ordinal, zero, so the shown id is `b-0` for the machine's index `b`: the harness shows it marked
unconfirmed and says that no ordinal was accepted. No read ends that mark, not even one showing
`b-0` on the disk; only a dispatched destructive reinstall of the machine does, and that
dispatch derives 1. The companion does not
carry the accepted ordinal: `TauWeb.Dispatch.installationOf`
says "The installation boundary is derived from dispatched intents, never from a choice", and
counts from zero. Index 0 and ordinal 0 each render as `0`, so the first installation of index
0 is `0-0`.
[docs/design/credential-format-v1.md](./docs/design/credential-format-v1.md) says
"Indices are integers from 0 through 2^31−1": the largest machine component is `7fffffff`,
eight bytes. With the one-byte `-` separator, seven bytes remain for `n`, so its uniform bound
is 9 999 999 regardless of the machine component's
length. The longest label, `7fffffff-9999999`, is exactly 16 bytes and fits ext4's label.
The harness MUST refuse a destructive reinstall that would make `n` at or above 10 000 000
before dispatch, saying that the installation id would exceed its limit: before the reset into
rescue on the dedicated path, or before the vendor's reinstall call at LNVPS.
`STA-17` says "Replace's machine-migration MUST move the machine component to the machine's
new index and carry its installation ordinal `n` with it". The uniform bound keeps that move
within the label's size even when the new index is longer.
The install brief uses that label to distinguish its own root from a predecessor (ADR-0045).
On a dedicated machine, `STA-17`'s relabel job moves the root's label to the new id; its
non-dedicated path, including LNVPS, writes no label. The companion does not model Replace's
migration steps or the relabel: `tools/formal/TauWeb/Allocation.lean` says "What the module
omits: Replace's re-entry to remove the old keys from every maintained machine (`STA-17`)";
`TauWeb.Pins.kept_root_keys_after_reinstall_refused` says "Labels and formatting are outside
this companion".
The label steers the model; nothing checks how the install brief uses it. That is the model's
use: the harness reads the label only where `STA-17` reads it, and `STA-17` says of its
root-label stop "A label that passes proves nothing".

As a backstop, a `ready_to_reset` pin after a dispatched reinstall MUST share no fingerprint
with any observation or installed-system pin of that machine in any earlier installation.
`TauWeb.Pins.fresh` supplies this comparison, including observations; its guard's pairs are
`TauWeb.Pins.kept_root_keys_after_reinstall_refused` /
`TauWeb.Pins.kept_root_keys_pinned_without_guard` and
`TauWeb.Pins.observed_keys_after_reinstall_refused` /
`TauWeb.Pins.observed_keys_pinned_without_guard`. `TauWeb.Pins.transitionSound` checks that
admission within the bound. This enforces "no pinned key survives a reinstall", never "erased
as approved", and is vacuous for a predecessor that never reached `ready_to_reset` and left no
matching observation. The harness does not reach for the vendor's console.

After `STA-17`'s rescue rekey of a dedicated Robot machine whose ordinal was accepted there as a
proposal, and on that path only, the earlier installations this backstop compares against are
those whose facts the harness retains,
retained facts below the accepted ordinal included
([ADR-0056](./docs/adr/0056-the-rescue-rekey-keeps-a-proposed-ordinal.md)). Any known overlap
refuses. The comparison over the unknown installations is never reported, displayed or exported
as passed, and the unavailability of their facts alone does not refuse. This narrows the check
for that case: a stale key from the unknown installations would go undetected. At LNVPS nothing
changes: `STG-21a` says reinstall confirmation "requires a complete nonempty publication durably
recorded for the immediately preceding installation before dispatch", and `CHN-R7`'s admission
is unchanged. `TauWeb.Pins.fresh` compares against the knowledge it is given; the companion
does not carry the accepted ordinal or the unknown installations.

That console exists — Hetzner's vKVM rescue boots the installed disk inside a virtual machine
with a screen — and it is **the operator's own tool, by hand, outside the harness**, for a
brief that is wrong in a way reinstalling will not fix. It is password-only (the rescue
activation's `password`, `SEC-5` row 9, which the harness therefore still never uses), it
sits behind a self-signed certificate that no pin can vouch for, and its virtual machine
boots UEFI regardless of what the board does. A brief for this path encodes what the
rehearsal learned instead: a bootloader on every selected installation disk, the distribution's own kernel
arguments for its initramfs, both BIOS and EFI loaders, the distribution's full boot-time
service set, and disk identifiers taken from the environment the command runs in. Each of
those was a silent failure once. And a brief distinguishes **resuming** an interrupted
install (`ARC-10`, `STG-12`: inspect what is there and continue) from this rung's
**reinstall**, which wipes: the rehearsal's recipe only knew how to wipe.

[relay-source]: https://github.com/douglaz/paid-tcp-relay/tree/a32fe8de0a9a972d161221ea606fcee1ba0f3c97
