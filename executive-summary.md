# Executive summary

A short read of the specification, which begins at [`00-overview.md`](./00-overview.md).
Everything here is stated there in more detail, and where the two differ, the specification
wins. **This document carries no counts and no normative rules** — those live in the numbered
topic files under their own identifiers, so that changing one changes it in one place.

## What it is

tau-web is a client-side AI harness: an application that runs entirely in a phone browser and
provisions real infrastructure on its operator's behalf. Nothing provisions a machine except
the operator's own device — no server-side agent, no hosted orchestrator. It exists so that a
non-technical person can stand up machines whose value depends on not handing any one party the
ability to act on all of them.

That is the goal, not an achieved property. Several parties remain trusted, and
[`05-trust.md`](./05-trust.md) names each of them by hand rather than claiming the list is
empty.

There is no harness code in this repository. What exists is the specification, a domain
language, a set of decision records with the alternatives they rejected, a conformance
checklist, tenant profiles, a design record carrying three rounds of adversarial review, two
review records, throwaway prototypes with their findings, and an archived specification of the
execution layer. A proof of concept in a separate repository established that a browser can
call a cloud vendor's API directly; the prototypes since established that a browser can reach
a machine over pinned SSH and a vendor over pinned TLS, on a phone.

## The problem

Agentic AI is desktop-gated. Technical users run real harnesses against the best models and get
an AI that *acts*; everyone else gets a chat box. The people who would gain most have only a
phone.

**And the gap is widening.** Most people are mobile-only and will stay that way, while both
mobile platforms keep tightening what may be installed outside their stores. The browser is not
a compromise accepted for convenience — it is the last route by which a non-technical person
reaches real compute without someone else configuring it for them.

The obvious fix is a hosted agent platform, and for one class of task it is unavailable in
principle. Anything whose value depends on *not* trusting a host cannot be delegated to one,
because the host becomes the party you were trying not to need. A vault whose members were all
provisioned by a single party has been defeated by that party, whatever its intentions.

So: a harness in the browser that provisions and operates machines the operator rents and
controls. **It works from the operator's goal alone**, with no tenant and no brief written for
the software in question. **Tenants build on it and are optional** — Bitcoin custody, server
rental over Bitcoin. The second turns out to be load-bearing for the first, because a federation
across several vendors means several billing relationships, and renting for sats with no account
is the only escape from that.

## How it works

**The harness's AI runs only in the browser, and it is a trusted party.** A machine is a target
of the harness, never an actor for it: it holds no credential belonging to the harness except
the single-use attest sender key on a route using attest. The harness never asks a machine to
act. Where enabled, an attest introduction acts on nothing on its behalf. Software the
operator has installed that acts on its own — an always-on
agent with a model of its own — is the **operator's application**: it is outside what the
harness claims, and its machine's delivery card says so.

But the model has a root shell on each machine it is bound to, and the design says so plainly
rather than pretending a rule could take that away. It is the operator's agent, which is the
whole point. What the harness does is **minimize** what the model can reach and **count** what
remains — and where a tenant genuinely needs the model kept away from secrets, that tenant
designs its procedure for it, as Bitcoin custody does by sealing its nodes after setup.

A hidden surviving page is distinct from a closed or lost one. `STA-23` says "An ordinary visibility-only hide MUST NOT end or pause an unlocked session, clear its runtime authority, or invalidate its approvals."
and "Phones may freeze or discard the page without a final callback; no background execution window, memory survival, socket continuity or timely cleanup is promised."
Durable progress survives interruption under `STA-23`: Lock pauses, and the same eligible
session resumes after reload or worker loss with its approvals and machines. End is the kill
switch. A dormant session retains its machines; the paid session key is encrypted at rest on
the phone. An approved destructive act can run after reload or kill without a new tap, while
uncertain commands require reconciliation and are never automatically repeated. Nothing runs
while the app is closed.

**Actions split into two planes, off-machine and on.** The **cloud plane** is anything done off
the operator's machines with a credential they supplied. Where an adapter types the action it is
approved on structured facts; where none does, the operator approves a *scope* naming the
credential and the origin, every call is recorded before it is sent, and the harness **claims
nothing about what that credential can do** — for most services it cannot know. A vendor with
no adapter is reached the same way, as a weaker mode the operator accepts by its label, on
conditions of its own. The **box plane**
is command-at-a-time shell on a machine the operator already owns: nothing is pre-approved,
because nothing is known in advance, and everything is recorded before transmission.

Each side carries its own bound. Box-plane work can be free-form because the worst case is
ruining the machines of one bound set, already paid for. Cloud-plane work has no such bound, so an untyped call means
approving a key's full authority at an origin, and the interface has to say that rather than
imply a limit.

**Briefs are instructions, not scripts.** The AI reads prose plus example commands and decides
what to run. A script stops dead at the first surprise, and the AI exists precisely for the
surprises. Briefs ship inside the signed bundle, because a brief steers every machine at once and
diversity buys nothing against it. An operator's goal is not a brief: it steers one session, is
journaled with it, and is never shipped, imported or shared.

**A session reaches only its bound set, and the lock is real.** Each session is bound, by an
operator act before anything connects, to a set of machines — one by default — and **each
machine has its own SSH keypair**, so only that machine's public key reaches it and a session is
given the keys of its own set and no other. A session cannot authenticate to a machine outside
its set, and the refusal comes from SSH rather than from the harness declining to call itself. A
machine has at most one bound session at a time; a later session re-enters a maintained machine
with the same key. Access composes, not intent: a set of more than one machine is one model
context, shown as one unit of harm, and accepted by the operator as a weaker mode by its label.
Where a tenant declares an independence bound, it is always one machine per session, with a
configured model's footprint held within the profile's bound. Sessions run concurrently on the one device the operator
owns, with the machine creations known at the start approved together before any work
begins, and each later one approved on its own card.

**The deliverable is a locked-down machine, demonstrated** by a lightweight self-directed pentest
— a **competence check, not an integrity check**. A model examining its own machine proves nothing
against a malicious model. What it catches is honest-but-sloppy, the likely failure on a
first-time setup. A machine is **delivered** only with no finding standing; one the operator
takes anyway is **handed over with findings**, is never called locked down, and receives no
placed secret while any finding but a declared service out of its declared lifecycle stands
(`ARC-17`). Delivered
covers the declared machine state and lockdown; it is not a claim that the application works (`ARC-1a`). Model-written
checks are reports with no verdict authority (`ARC-39`), labelled under `SEC-2`.

**Some rules no operator act sets aside, and a few weaker modes an operator may accept by
name.** An installation with no artifact pin, a first contact from a jump host, a run with no
brief, a set of more than one machine, an untyped scope at a vendor with no adapter. `SEC-14`
holds the list, and says when each is chosen and restated.

**Post-harness machinery a tenant's profile declares is AI-free, and holds no channel to any
machine at any point.** A tenant may declare post-harness machinery in its profile: deterministic code from
the signed bundle, holding at most the credential the profile declares. btc-policy's is the
coordinator, which forms the federation by calling member APIs once every machine is sealed —
at which point there is no SSH left to hold — carrying what one member may do to another,
which the vault protocol already assumes may be done by a hostile party.
Federation creation is all-or-nothing, so abandonment has to be a first-class action — and an
unfinished, still-billing setup owns the app's opening screen.

**Under btc-policy, members reach each other only on the vault protocol port**, mutually
authenticated, everything else denied at the vendor firewall (its profile's delivery
declaration, `ARC-23`) — because reachability is a foothold on the same terms as a
credential, and a model able to attack four other machines produces *correlated* faults, the one
assumption a threshold cannot survive losing.

**The browser reaches a machine over SSH**, verifying the host key against a fingerprint obtained
by other means, through a relay that carries ciphertext. On dedicated hardware the vendor API
hands over the key. Where a vendor accepts boot configuration, *attest* can introduce a
machine's key over Nostr; the real-first-boot experiment ran with the limits recorded in
`docs/findings/2026-10-09-attest-first-boot.md`. The LNVPS path cannot use it, because
that vendor takes no buyer boot configuration (`docs/findings/2026-10-08-lnvps-research.md`
§1); its published keys equalled the presented keys in `OPN-24`'s phase B, and
`CHN-R7` admits them as an installed-system pin retrieved from the vendor's hypervisor scan. A first
contact with no pin is refused through the relay; where a vendor offers no route of its own, the first contact
runs from a temporary jump host no model has touched, inside a pinned session — trust on first
use moved off the relay, and labelled as that. **Every per-machine key the
browser needs derives from a seed the operator holds**, so a lost phone re-derives them from
twelve words plus exported derivation indices. `STA-16` lists the recovery sheet's contents,
including placement metadata without secret matching material. `STA-17` distinguishes
non-revoking Restore from Replace, including the LNVPS path's manual relay retirement and the limits
of revocation. ADR-0042 decides the LNVPS recovery-root design, with the coordinated format
and recovery change still owed by T44. The browser-only
secret reference and its lost-store re-arm are defined in `SEC-5` and `ARC-43`; a machine
report is not proof of the original value.

**On the dedicated path the system is written from inside a rescue environment**, for two reasons: rescue is what
publishes the host key, and the chosen distributions are not on the vendor's installer menu. That
makes the **artifact source** — wherever the bits come from — a party that decides what every
machine runs. The browser supplies the bootstrap hash and accepted package/cache signing keys
from the signed bundle. Both Alpine and NixOS still trust those package signers; a bootstrap
hash does not cover the entire installed system.

**A machine is not finished when it is delivered.** Each is periodically re-checked — inside by
its own session where the tenant allows re-entry, outside by a **scanner**: a specialist model of
the operator's choosing that probes public surfaces through the relay with no credential and no
access, whose findings are reports rather than gates. The advisory watch deliberately opens a
foothold, so fetched content is untrusted, review reports rather than acts, and the feed list
ships signed.

## The security claim, stated exactly

The harness and its tenants claim **different** things, and blurring them is how a single machine
ends up shipping under a vault's guarantee.

**The harness claims** that no session reaches a machine outside its bound set *through anything
the harness controls*, and that a model's blast radius is the machines its weights have touched,
plus any approved untyped scope, plus any application secret placed on those machines — all three
stated
together, because no one of them alone is the boundary. What it *removes* is the party that would
otherwise pick the operator's vendor, model and configuration while holding their credentials.

**It does not claim the model is honest, and cannot.** With one machine there is no threshold, so
nothing absorbs a malicious model — a compromised one owns the machine it just configured. Ad hoc
use ships under that smaller claim rather than borrowing a larger one.

**Bitcoin custody stacks its own on top:** *no single model provisioned enough members to reach
the threshold.* That needs a vault, and it is conditional on the trust domains being genuinely
distinct — if several endpoints serve the same weights, the operator has one model rather than
five and it is vacuous.

There is no verification layer and nothing may imply one. Any scheme where a second model inspects
a finished machine from inside hands that model a second foothold. "Verified" and "no anomalies
found" are claims this design cannot make.

Independence is counted at **three configured layers — weights, proxy, and the provider the
harness requests per machine — never blended into one score**. Machines on several sets of weights
behind one proxy survive a backdoored model and do not survive a backdoored proxy. One number
would be a lie about whichever layer is thin, and the thin layer is the one that gets exploited.

The provider layer is labelled **requested**, and that word is doing real work: what the chosen
aggregator reports about the provider is its own word — a response field that follows the pin,
on one request path, measured 2026-09-22 — and it has said it may override the one asked for,
for some models.
What is shown is what was sent, not what happened, and the display says so rather than deriving
a number from the model name and calling it observed.

## What must still be trusted

There is no zero. Everything runs on silicon, an operating system, a browser, a model, a vendor.
So the list is not short, and the useful question is not how many parties but **who chose them**.

**Unavoidable**, true of any software at all: the operator's device, and the stack underneath the
machines.

**Elective** — real trust, chosen and changeable. The cloud vendor, which owns its machine's
memory and disk. The inference proxy, of which the default path has exactly one. The provider
behind it. A majority of the models, honest *and* competent. The scanner's model. Any service an
approved untyped call hands a credential to. Whoever signs the software the machines run. The
artifact source, which decides what every machine boots. Where a first contact uses one, the jump
vendor and the path from it. And the model provider of an application the operator installed. **This is precisely the set a hosted
service picks for you, silently and unlisted.**

**Added by this product** — the only tier the design controls, and the only one an invariant
guards. The app bundle and its publisher, which is not diversified and carries the briefs, making
it the largest concentrated risk. The relay, publisher-operated by default, which cannot read a
session pinned out of band but does learn the machine topology — a bootstrap seat, direct-first,
until a relay on a machine of the operator's own takes over ordinary traffic. An external
relay still manages and scans that relay-host machine. That is the whole tier — the
coordinator was once listed here and is not a party this product adds (`TRU-A3`).

What the product removes is the party that would otherwise choose every entry in the middle tier
and hold the credentials too: the service operator. That is the whole claim, and it is smaller
than "trustless" — but it survives the regress.

## What is not settled

The maintained list is [`08-open-questions.md`](./08-open-questions.md), and each entry says what
would close it. What gates delivery on the LNVPS path is listed in that file's "Gates by
path and capability" paragraph and `07-conformance.md`'s applicability table. `OPN-3` splits first-boot,
maintained-cloud recovery, dedicated rescue and signed relay-revocation evidence by path;
`OPN-28` is closed by design and open for integrated scan evidence. The cloud-account floor
that makes rental structural gates the phone-only acquisition experience.

## Status

The LNVPS path is **the owner's own scenario, with no tenant**: one LNVPS machine bought by
Lightning invoice from the operator's wallet, running catalogue plain Arch with Hermes
installed by its own installer (`STG-21`). Its paid HTTP probe (`OPN-24`'s phase B) ran on
2026-10-11 and LNVPS passed the target criteria; `CHN-R7` now admits its first-contact route. The path it
replaced as the owner's scenario — one machine on a dedicated server, over the full channel — was rehearsed
**by hand, once**, on a
disposable server on September 8, 2026: both pinned SSH hops closed, and the install brief was
written from the transcript. The specification uses the dedicated path as the construction
test bed. Separately, the browser SSH client and the pinned TLS client ran on a physical
Android phone.

Farseed published [`v1.0.0-rc.1`](https://github.com/douglaz/farseed/releases/tag/v1.0.0-rc.1)
as a pre-release for testing. The [release notes](https://github.com/douglaz/farseed/blob/v1.0.0-rc.1/docs/release-notes-1.0.md)
record lab installations and browser pairing, and list in-app rental as a preview.
`STG-21` and the LNVPS-path rows in [the conformance checklist](07-conformance.md)
define the evidence required for the specification's admission decision.

A vendor with no adapter — where the browser can reach its API — the jump host and larger sets
are each admitted by their own rows; tenants are in the admission group (`STG-23`) — the vault
among them, with its concurrent sessions, trust panel and federation — and all of it reuses the
channel the LNVPS path proves. The specification sets no implementation order; the one it once
kept is archived in `docs/archive/2026-11-04-implementation-order.md`.
