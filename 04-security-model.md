# 04 — The security model

## The posture, stated before the rules

**The AI is a trusted party by default.** It is the operator's agent. It holds a root shell
on each machine of its bound set, it can read what is on those machines, and that is ordinary —
it is what any sysadmin has, and `OVR-2` exists because taking it away breaks the only
reason the AI is there.

Two rules used to be written as absolutes that a root shell already defeats: that the AI
never touches key material, and that a machine never holds a vendor API token. Neither was
enforceable, and stating them as invariants made the whole list weaker by putting
unenforceable entries beside enforceable ones.

The honest shape is a split:

- **A tenant may design its procedure so the AI never touches key material**, and btc-policy
  does: descriptors come from the operator, member keys are generated on the machine, and
  sealing removes the model before anything valuable exists. That is `SEC-T4`, and it is a
  tenant requirement, not a harness guarantee.
- **The harness minimizes and counts.** Deliver secrets redacted, keep them out of model
  context, prefer on-machine generation, prefer sealing — and count whatever remains
  reachable in the blast radius, exactly as an approved untyped scope is counted. That is
  `SEC-6`.

The security claim already said the honest version — "a compromised one owns the machine it
just configured" — so it was the absolutes that stood out of step, not the claim.

## The invariants

These may never be violated. They are product-level and distinct from the ten numbered
invariants in the archived execution-layer specification.

### SEC-1 — a session reaches only its bound set, enforced by a lock

**A session MUST be bound to a set of machines the operator fixed, and MUST NOT read, audit, or
touch any machine outside it. A machine MUST be in at most one live session's set at a time.**
The set is the session's **bound set**
([ADR-0037](./docs/adr/0037-bound-sets.md)).

**One machine is the default and the best practice.** A set of more than one is an acceptable
weaker mode (`SEC-14`), named machine by machine before contact. Two cases are never offered
it, and no operator act sets either aside:

- **Wherever a profile declares any independence bound, each session is bound to exactly one
  machine.** The rule is keyed on the profile's independence-bound slot holding a relation, not
  on a tenant asking for it. It is the harness's form of a rule the tenant states over
  configured models in its own profile, and the two are one rule at two strengths, as `SEC-T3`
  is for vendors.
- **A multi-tenant machine (`ARC-36`) is always bound alone.** Its guests are parties the
  operator has never met, and what another machine of a set returns must not steer root
  commands on their host.

A machine is bound to a session by provisioning it; by re-entry, on a maintained machine only;
or by the recovery ladder's escalation, which re-binds a half-provisioning machine to the
successor session under `ARC-16`'s condition. On escalation, the operator chooses which other
eligible machines of the predecessor set join the successor, as the subset rule below allows,
and the escalated stuck machine is always included.

For same-device continuation of unfinished setup after an actual session end (`ARC-22`),
the fresh session has fresh limits and admission and explicit operator binding before contact;
it revives no ended session and receives no other machine's key. This clarification does not
choose between reading that continuation within “by provisioning it” or as a separate route,
nor settle the fresh session's goal and acceptance question.

**Binding is an operator act in the browser, made before any channel access to that machine.**
The operator names the set, machine by machine, at session creation, and connecting is never
what creates a binding — otherwise a refused session and a re-entering one would be
indistinguishable.

**A set grows by one operator act per machine, and never shrinks while its session lives.** An
addition goes through the mid-flight queue (`ARC-15`) on a card the harness composes: the set as
it will be, what the added machine costs, its first-contact route, and every acceptable weaker
mode standing on the set (`SEC-14`); a mode the added machine needs is accepted on that card. The added machine's entry and its allocation index are
journaled before any create is sent (`STA-22b`). No machine leaves a set while the session is
alive — what the model has read from it stays in the context that commands the rest. A
proposed entry that never became a machine, its allocation never sent, never associated and
never contacted, is unrealized membership. `STA-22b` says “A different approved entry may
replace a never-sent machine entry in the same session”; in a one-machine setup that
replacement removes no actual machine and leaves the set at one. An entry with a possibly sent create, or
associated with or contacted as a machine, is not unrealized and keeps its existing recovery
and exposure obligations.

**A bound set is one unit of harm and one model context.** Whatever the model reads on one
machine of a set can steer what it runs on every other, which typing that output as untrusted
(`SEC-8`) does not prevent, and a mistake aimed at one machine can land on another. So the
blast radius, the weaker modes and the placed secrets of a set are stated for the set and never
machine by machine. Machine naming and its resolution against the set are `ARC-7`'s.

**Enforcement is cryptographic, not procedural.** Each **machine** has its own SSH client
keypair, derived at that machine's index (`STA-22`, `SEC-5` row 3), and only that machine's
public key reaches its `authorized_keys`. A session is given exactly the keys of the machines
in its bound set and no other, so a session cannot authenticate to a machine outside its set,
and the refusal comes from SSH rather than from the harness declining to call its own
transport. Only these harness flows hold a client key outside any session, and no model drives
any of them: the jump-host flow (`CHN-R6`); Replace's key migration (`STA-17`), which holds one
machine's old and new keys while it swaps them and runs on it only what `STA-17` names; and the
dedicated rescue rekey (`STA-17`), which holds only one dedicated machine's new key, installed
from a fresh seed through vendor-authenticated rescue, and runs on it only what `STA-17` names.
A single shared client key would leave this invariant enforced only by routing code,
which is bookkeeping rather than a boundary.

**The key is the machine's, not the session's, and a binding is exclusive.** Until 2026-09-16
this paragraph said each *session* held its own keypair. That was true of the case it was
written for — a sealed machine is configured by one session and then loses SSH, so one session
is the machine's whole life — and false for a maintained machine, which a later session
re-enters with the same re-derived key (`ARC-27`). SSH cannot tell two sessions apart when they
present one private key, so what SSH enforces is separation between **machines**. Succession on
one machine is the harness worker's: a machine has at most one bound session at a time, and a
new binding — by re-entry, or by the recovery ladder's re-binding to a successor — requires the
predecessor session to have ended, its workers stopped and its channels closed, under `STA-23`'s End fence. Local Lock or interruption does not free that binding. Two sessions on one machine at once is what this requirement
exists to prevent, and the ledger would only record it after the fact. Once a predecessor has
ended, a later session MAY re-enter any subset of its maintained machines; the machines it
leaves out stay unbound until some session is bound to them.

The symbolic binding and predecessor-retirement checks in `TauWeb.Authority.step` are part of
[STA-23's checking interpretation](./03-state-and-recovery.md#durable-state), with its stated
assumptions; they are not evidence of cryptographic separation or multi-instance exclusion.
`TauWeb.Authority.unbound_entry_refused` / `TauWeb.Authority.unbound_entry_without_check`
retain the machine-membership trap. `TauWeb.Authority.live_entry_growth_refused` /
`TauWeb.Authority.live_entry_growth_without_check` retain the growth trap after disjoint live
admissions; `TauWeb.Authority.free_entry_growth_progress` supplies a free-entry continuation.

**That the keypairs derive from one seed does not weaken this.** Derivation is how the browser
*obtains* machine 3's key; what reaches machine 3 is still machine 3's public key alone, and
a session whose set does not hold machine 3 is still refused by SSH. The seed is a root the *browser* holds — one thing to back
up instead of a sheet of keys — not a credential any session or machine ever sees (`STA-22`).

**Post-harness machinery holds no grant of this kind at all** (`ARC-19a`). It runs after every
machine of the setup is delivered, and where the profile seals, a sealed machine has no SSH to
authenticate to. It holds at most the credential the profile's handoff slot declares, which is
never a machine's own key. So no party other than a machine's bound session — or, for a jump
host, which has none, the harness flow that makes the contact (`CHN-R6`), or, while Replace
migrates it, the harness's model-free Replace flow (`STA-17`), or, while the harness's
model-free rescue rekey (`STA-17`) rekeys it, that flow — ever holds that machine's client key,
at any moment in the machine's life, and `CNF-8` tests that of
post-harness machinery absolutely rather than after a deadline. A session whose bound set is the
whole setup does hold every key of it — which is why such a set is a weaker mode the operator
chose and sees, and never something a session is handed.

*What this requirement used to say* was that the coordinator held a distinct grant covering
every machine's keypair for the setup window. That described a shape the ordering makes
impossible, and it quietly reintroduced the shared-key condition the paragraph above rejects —
enforcement by routing code rather than by SSH. It is recorded because a reader who assumes the
coordinator must reach inside every member will re-derive it.

Access is what composes, not intent, and it composes two ways. Across a threshold, a model with
a foothold on two machines halves the number of malicious domains needed to reach k-of-n
([ADR-0004](./docs/adr/0004-one-model-one-machine.md)) — the tenant's argument, and the reason
a declared independence bound means one machine per session. Inside one session, a set is one
context, as above. No exception for debugging, for auditing, or for any scheme in which one
model inspects **from inside** a machine outside its set — the scanner's access-free surface
probe is outside this subject, not an exception to it.

**Exposure is permanent for the life of the machine.** A model that has touched a machine
counts as touching it until that machine is destroyed, because ending a session does not
remove whatever the model may already have left behind. A model bound to a set is entered
against every machine of it at binding, together with the set. Tracking is `STA-10`. Where a
profile declares an independence bound, the recovery ladder's middle rung and re-entry stay
inside this rule only while the configured model's **footprint** — every machine it has
touched, and every machine co-bound with those — stays within that bound for the life of those
machines; past that rung the machine is destroyed rather than handed on. Where no bound is
declared, the footprint is counted and shown (`OVR-6`), and neither the rung nor a re-entry is
refused for it.

**What this invariant reaches, and what it does not.** It binds the harness's own channels —
the box-plane channel and typed operations. An approved untyped scope is outside its reach:
if the service behind the scope can itself administer machines, what bounds the session there
is the credential's authority, counted in the blast radius — and where that service is a
vendor, `SEC-4` attaches its own conditions. A **scanner** run is outside this
invariant's subject because it is bound to no machine — and for exactly that reason it MUST
NOT hold any machine credential or channel: addresses in, observations out, nothing else. A
**jump host** (`CHN-R6`) is outside every bound set for a different reason: the flow that
creates and uses it is the harness's own and not a session, and no session is given its key or
its vendor identity.

It does not decide whether two sessions configured with different models are served the
*same weights* — nothing observable tells it (`OPN-4`). Identical weights behind two machines
is therefore a **collision, displayed under `OVR-6`** — not a violation, and not something an
implementation can be required to prevent.

### SEC-2 — nothing is presented as verified

**The product MUST NOT present any claim as verified.** There is no verification layer.
"Verified" and "no anomalies found" are claims this design cannot make. A model-written check
report MUST be labelled **"Checks the AI wrote — not part of Delivered"**, with no tick mark
and no "passed" or "verified" treatment, whatever its output (`ARC-39`). The seed-backup
record and display MUST say which `STA-23` completion happened, full re-entry or skip;
neither is presented as a verified backup.

### SEC-3 — the box plane has no path to the harness's cloud plane

**The box plane MUST NOT have a path to the harness's cloud plane.** A machine never holds a
vendor API token *belonging to the harness* — nor the key of an untyped vendor scope — and work
needing a cloud-plane action returns to the browser, even mid-way through box-plane work.

**What this binds, stated because it was previously absolute and unenforceable:** the
harness's own placements and actions. An **application secret** — a tenant's or an operator's
application's own credential, on its own machine, for its own account — is a different thing:
it is permitted, placed under `SEC-5` row 12, and counted under `SEC-6`. What it is not is a
way for the harness's vendor authority to reach a machine.

### SEC-4 — how cloud-plane actions are approved

**A typed cloud-plane operation MUST be approved on structured facts, never on command text
— and an untyped call MUST NOT be presented as though its scope bounds what the credential
can do.**

**A vendor's control API may reach machines outside the calling session's bound set** —
machines bound to other sessions, delivered machines no session holds, sealed machines nothing
re-enters, and machines of the operator's that the harness has never heard of: the whole
account, unless the operator minted a narrower credential, and the harness cannot see which.
Rescue, console, rebuild and credential minting make that API a door SSH keys do not guard, so
how a session goes through it is ruled here, in two modes
([ADR-0038](./docs/adr/0038-untyped-vendor-scopes.md)).

**Typed, wherever an adapter covers the origin.** A scope MUST NOT name an origin a vendor
adapter covers: an untyped scope at the same API would walk around the check below. There each
operation names its resource and is authorized as the next paragraph says, which closes the
hazard per operation whatever the credential can reach — so one vendor credential MAY serve
several sessions, and none reaches a machine outside its own set. What an adapter can list of
the account is displayed and never relied on: a listing is the vendor's word at one moment, and
the authorization at each dispatch is the enforcement.

**A typed operation that names an existing machine MUST be authorized against the calling
session's binding**, enforced by the adapter rather than left to the approval screen: one
naming a machine outside the calling session's bound set is refused. A session's vendor
operations reach the machines of its own set and account-level creation, nothing else.

**The abandonment flow is authorized outside any session.** It MUST act only on machines of
the unfinished setup whose vendor machine id reached the approved entry through **this setup's
own** create response, or through evidence tied to the seed-derived key. This authorization is
checked at dispatch. A mapping imported from a recovery sheet is never enough by itself. A lost
create with no admissible evidence remains subject to `ARC-22`'s "cannot be destroyed from here
and may still exist and bill". The calling-session binding above governs session operations;
this paragraph governs only the deterministic abandonment flow (`ARC-21`), including its
continuation across openings after the named holders' durable Ends. It borrows no session
authority.

**The deletion check is authorized outside any session.**
It MUST act only on a machine stopped under `ARC-22`'s unavailable-destroy treatment whose
deletion is not yet confirmed, whichever flow stopped it — the in-setup replacement rung
(`ARC-22`), Replace's own flow (`STA-17`) or an abandonment (`ARC-21`) — and whatever state
that machine's setup is in, a finished or an abandoned setup included. It MUST make only
`STG-21a`'s deletion reads, under that machine's own recorded vendor key: `STG-21a` says
"Without the key, no read confirms deletion". It MUST NOT issue a stop, destroy, reinstall or
other mutating call, bind or borrow a session, hold an SSH client key, drive a model, or use
another machine's key. It supplies evidence only: `STA-24` owns the durable evidence record and
`STG-21a` the predicate, and the check ends no duty by itself (`SEC-5`). Read-only describes
this authority, not the vendor side: these are authenticated reads the vendor receives and may
record, and `STA-5` says such reads "can create its empty account row". The key is the
machine's derived vendor identity, for which `SEC-5` row 22 says "not derivable today" and
"none is derived or used" (T44); until it is derived, the check has no key and makes no read.
Deletion verification MUST remain unavailable until T44's vendor-key capability exists, and
the interface MUST show it as unavailable with the reason. This permission enables no
capability; the applicable deletion-check admission in `07-conformance.md` still applies.

**The credential flow of an account-free vendor is authorized outside any session.** It enrols,
opens a deposit (`ARC-30`) and mints a new balance credential (`SEC-5` rows 27 and 28), each only on
the operator's press and only through that vendor's typed adapter. It MUST NOT create, extend or
delete a machine, drive a model, or bind or borrow a session. After a lost answer to an
enrolment, or a recovery credential the operator did not confirm as saved, the way on is a new
enrolment; no deposit was offered for the earlier one (`ARC-30`). A mint whose
answer was lost, or whose credential was not durably sealed, is unresolved under `STA-24`, and the
harness shows the balance without access and the old credential's state as unknown. While it is, one
request is permitted for that balance: the operator's repeat of exactly the same one, with the same
origin, recovery credential and idempotency identity. The vendor answers it with the credential, or
that this mint already happened, or, by the refusal its contract defines for this, that it knows no
such recovery credential. That refusal does not say whether the earlier request arrived, but it
settles the mint, whose intent names the origin and a digest of the recovery credential before the
request is sent: a recovery credential the vendor does not know has no balance credential that opens
anything. It speaks only of the credential that was sent. It retires no balance that the harness has
not recorded under that same credential, and the screen says that the code opened nothing, not that
a balance is gone. Any other refusal or unrecognized answer settles nothing. Only when one of the
three is durably recorded may the operator press for a new mint under a new idempotency identity.
After the last one the settled mint bars neither another recovery credential nor a new enrolment.
Where a deposit was opened for the earlier enrolment, its record stays visible, and the screen says
that money paid there may be lost under the vendor's terms.
`STA-24`'s holds on that vendor's machines and calls stand across a mint.

**Extending and deleting a machine paid from a prepaid vendor balance (`ARC-30`) is authorized
outside any session.** Each runs as a deterministic flow on the operator's own press, through that
vendor's typed adapter, with the credential of the balance that paid for the machine (`SEC-5` row
27). One approval names one machine and is spent by the durable intent of its one request, sent or
not. The setup of that machine may be finished or not. The flow MUST act only on a machine whose
vendor id this store's own create intent brought to the approved entry: by the answer to that
request, or by a typed read from the same enrolment that carries that intent's idempotency identity
or the unique name that the request derived from it, durably recorded in both cases before it is
used. A machine without either, or a mapping imported from a recovery sheet, supplies no target,
with the one exception for extending stated below. The flow borrows no session authority, holds no
SSH client key, drives no model, and no request of a model starts it. `STA-24` holds for both.
Both approvals restate every mode standing on the machine and its set (`SEC-14`). The
deletion approval also names the vendor id and says that the machine and everything on it are lost.
The deletion MUST be refused at dispatch while a session of this store that has not ended holds the
machine; the operator ends that session first. A store restored from a backup cannot see a session
that another device still runs, so there the approval says that work on another device is lost too.
An extension may go while a session holds the machine: it changes nothing that the session does.
The vendor's answer to a deletion is not deletion evidence. The flow MAY read that one machine at the
vendor afterwards, and that vendor's exact read of the same machine under the same enrolment, saying
that it is deleted, is the deletion evidence once durably recorded (`SEC-5`); a missing row or a
failed read is none, and the machine's duties stay. The deletion evidence record of `STA-24` remains
LNVPS's, and abandonment of an unfinished setup remains `ARC-21`'s.

**After a Restore from a recovery sheet, an extension MAY act on a restored machine.** Otherwise the
machine is lost when its paid time ends, with money left in the balance. The balance MUST first
have been opened in this store with its vendor recovery credential (`SEC-5` row 28). The target is
the vendor machine id that the restored entry records for that vendor and origin (`STA-22b`), and
only when a typed read of that one id under this balance answers with the same id and does not say
deleted. The read is made for the approval and again right before the request; an answer that names
another id, or none, refuses. This holds only at a vendor whose contract answers such a read for
the machines of that balance alone and never gives a machine id twice; elsewhere, and for an entry
without that id, there is no target. The approval shows the
vendor id and the end of the paid time from its read, and says that another device may have
extended the machine already and that this extension is then paid in addition.
All else that this section and `STA-24` say of an extension holds, its approved maximum included. An
extension changes nothing on the machine and spends only the operator's own balance. The restored id
gives a deletion, a stop or a reinstall no target, and pins or adopts nothing.

**Asking for the price of an extension is no extension.** It MAY be asked outside any session and
without an approval, by the vendor's extension request with a maximum cost of zero. This holds only
at a vendor whose contract guarantees that a maximum of zero is always refused, and that this
refusal adds no time, starts no machine and charges and reserves nothing. Where the vendor can
price the request, the refusal gives the amount that an extension needs at that moment.
The operator's own opening or renewing of the screen for more time starts it, never a timer and
never a request of a model. At dispatch it goes only when an extension could be sent for that
machine under the rules above and `STA-24`, with the balance opened and, for a restored machine,
after its exact read. It always carries the maximum of zero and an idempotency identity that no
approved request uses. It spends no approval, and a lost answer leaves nothing unresolved. Without
a price from its answer no approval is offered. The price is approved like any other: only the
request of that approval can add time, at no more than its maximum. An answer that accepts the
question breaks the vendor's contract, and the screen says so.

**An Abandon approval MAY also authorize follow-up deletion reads** only for the abandoned
setup's machines that the abandonment flow itself stopped, as the approval's recorded resource
dispositions (`ARC-21`) identify them, when the single Abandon card's durably recorded facts
(`ARC-21`) include the disclosure that status will be checked while the app is available. On
relevant app availability or reopening, the harness MAY make bounded checks for those machines
without a separate operator start for each check. Availability is an opportunity to
use that recorded authority, never authority by itself. This is no always-on polling service,
promises no execution while the app is closed and promises no eventual deletion confirmation.
The permission supplies only the deletion reads above, not another abandonment mutation; it
MUST NOT replay stop, destroy, reinstall or renewal-off, or authorize a new target.

**A Replace old-machine card MAY also authorize follow-up deletion reads** only for the one
machine it names, the old machine of an LNVPS Replace rebuild that Replace's own flow stopped,
when the card's durably recorded facts (`STA-17`) include the disclosure that status will be
checked while the app is available. For that machine the harness MAY make the same bounded
checks, on relevant app availability or reopening and without a separate operator start for
each check, under the same limits as the Abandon permission above. The card supplies only
those deletion reads; it MUST NOT replay stop, destroy, reinstall or renewal-off, or authorize
a new target, and it gives Replace's own flow no further call.

Otherwise each deletion check, which makes `STG-21a`'s reads once, is started by the operator
from the screen that shows the machine (`ARC-22`); nothing starts it automatically, and another
check needs another operator start. This manual rule includes
approvals whose recorded facts lack the disclosure, Replace's old machine when no Replace
old-machine card for it is recorded, including after a Restore from the recovery sheet alone,
which brings back no such card, and every machine the in-setup replacement rung stopped,
including when its setup is later abandoned under a disclosed card. Later abandonment cannot
change which flow stopped a machine. There is no action to extend an approval lacking the
disclosure. Stop task, End session, cancelling inference and browser closure convey no
deletion-read authority.

At every dispatch, the harness MUST check the check's authority (the operator's start, the
disclosed Abandon approval's recorded facts or the disclosed Replace old-machine card's recorded
facts), target eligibility,
the machine's recorded identity, its own recorded vendor key and capability admission. Explicit
app Lock, unavailable credentials or an unavailable capability MUST prevent dispatch,
including after reopening. The check borrows no session authority.

**Replace's own flow MAY issue exactly three kinds of vendor call for the old machine of an
LNVPS Replace rebuild:** that machine's stop and its renewal-off, in the order `STA-17` fixes,
and, only after that renewal-off, an authenticated machine read of that one machine to confirm
it. `STG-21a` says "Renewal-off is confirmed by a successfully decoded authenticated machine read
under the expected machine identity", and it owns the predicate. The read gives the flow no
mutating authority and supplies evidence for that renewal-off only; it confirms no stop and no
deletion. Whether the read may be repeated after one that leaves the renewal-off unresolved is
not decided. All three use that machine's own recorded vendor key, never the replacement
machine's key and never an SSH client key. The grant covers no other vendor call and no other
machine, and it is checked at dispatch. The deletion check gives this flow no further call. T44
gates the key, as it gates the deletion check's.

**The dedicated rescue rekey's own flow (`STA-17`) MAY issue only `STG-4`'s rescue calls, on one
Robot server, and back into its installed system.** In `STG-4`'s order, each call that changes the
vendor's state dispatched only once the one before it is confirmed by its own reads: the
registration of the client public key at the machine's fresh-seed index `b`, and the read of the
account's key listing that confirms it; the rescue activation naming that key's fingerprint, and
the `GET /boot/{n}/rescue` reads that confirm it, including the read `STG-4` requires immediately
before every reset into rescue; the read of `/boot/{n}/rescue/last` journaled before the reset into
rescue, the reset itself, and the polls of `/boot/{n}/rescue/last` after it; and the reset into the
installed system. The flow, never a session, is the caller of these `STG-4` operations, and
`STG-4`'s predicates apply to it, the reset back after `STA-17`'s root-label stop confirmed by
the predicate `STG-4` gives that reset. The one server is the one the flow's own operator
approval card names, and the approved machine entry these calls act on is the one `STA-17` ties to
it; no listing of the account's servers is relied on. That card is apart from Replace's and from
every session's. Each call journals its intent before it is sent (`STA-4`), sits behind `STA-24`'s
barrier, and is the approved record (below). The flow is refused while a session binds the machine
(`STA-17`), and while a command hold (`STA-20`) or a standing destructive disposition (`STA-24`)
stands for it. The grant ends when the reset into the installed system is confirmed by `STG-4`'s
predicate, or on a failure other than `STA-17`'s root-label stop, an operator stop,
`STA-17`'s changed-label stop or `STA-17`'s wrong-server record, whichever comes first. When it
ends on such a failure or an operator stop once the intent of the rescue activation is journaled,
the screen MUST show where the server may be, that the flow is unfinished and every call of the
flow still unresolved (`STA-24`), and, while no reset into rescue is confirmed, the activation as
possibly armed: an armed server boots rescue at its next reset until the operator deactivates it
at Robot, and the flow sends no deactivation; the operator acts at Robot. The server is shown as
possibly in rescue or in its installed system when the intent of a reset back is journaled and
that reset is not confirmed, and otherwise as in rescue when the reset into rescue is confirmed,
possibly in rescue when its intent is journaled and it is not, and otherwise as not reset by
the flow, in a system the harness does not know. A new card of the flow naming that server is
refused (`STA-17`). However the grant ends, it leaves the flow those of the reads above that
resolve a call of the flow still unresolved, under the operator's Robot credential, which
`SEC-5` row 1 keeps in "Browser memory only", supplied again if it is gone; ended by the
wrong-server record, it leaves the flow only those. Once the intent of the client key's
registration is journaled, however the grant ends, the screen MUST name the client public key
the flow registered, or possibly registered, at Robot: it stays registered if it was, since the
flow sends no deregistration, and the operator removes it at Robot. After the root-label stop the
grant keeps only the reset into the
installed system, still under that reset's own prerequisites (`STA-20b`). A restart revives no
authority that has ended and no stopped flow, and it does not end that kept reset: after a
restart the reset is shown again and offered only once `STA-20b`'s offer check is made again.
Once the journal holds that kept reset's approval decision and intent, the reset may have been
sent (`STA-4`) and is never sent again, before or after a restart, and no disposition (`STA-24`)
reissues it. A restart after the card's approval and before `rescue_install_key`'s root-label
check does not end the grant either: the flow resumes from its journal, each of its calls still
unresolved is reconciled first (`STA-5`), and its next call is sent only once the operator
approves it again. The grant covers no reinstall, no erasure, no stop
and no destroy, no other key, no other server and no other vendor call. It uses the operator's
Robot credential as `SEC-5` row 1 describes it, it is checked at dispatch, and the check borrows no
session authority. Replace's grant above is unchanged.

**What is dispatched is the approved record.** The adapter executes the structured facts as
they were approved and journaled — the resource (`STA-24`), the arguments, the declared cost
bound, the bundle commit — never a request rebuilt at dispatch from session state or from
arguments the model supplies afterwards. `STA-24` says an approval is checked again at
dispatch; this says what is checked. "There was an approval" and "the approved thing is what
ran" are two different properties, and only the second is worth proving. A replacement entry
(`STA-22b`) dispatches its own approved and journaled facts; no approval of the entry it
retired is checked for it, and none is rebuilt into its record.

`TauWeb.Authority.ordinary_refinement` composes live symbolic authority with Dispatch's existing
approved-session and facts check. Every ordinary dispatch also reads `STA-23`'s durable
End fence and current execution incarnation; Lock is no End. Its assumptions and publication interface are described at
[STA-23](./03-state-and-recovery.md#durable-state); separately authorized non-session flows remain
outside that ordinary-request interface.
`TauWeb.Authority.borrowed_session_refused` / `TauWeb.Authority.borrowed_session_without_check`
retain a live actor with another session's mutually matching request and approval.
`TauWeb.Authority.matching_session_bound_entry_progress` supplies the matching live request
for this pair and SEC-1's membership pair.

**Untyped, at a vendor with no adapter — an acceptable weaker mode (`SEC-14`), under
conditions no operator act sets aside.** A typed adapter is the best practice: used where the
bundle has one, shown as missing where it does not. Without one the session reaches the vendor
through an **untyped vendor scope**, a scope (`ARC-5`) naming that vendor's origin, and each of
these holds:

- **Known-machine exclusivity, checked against the journal.** The scope MUST be refused if any
  undestroyed machine provisioned through that origin, or through that vendor identity, lies
  outside the calling session's bound set; and while the scope stands, no such machine is bound
  to another session.
- **Never under an independence bound.** A session whose profile declares one is given no
  untyped vendor scope.
- **Invoices are read by harness code.** An invoice is decoded by harness code from the
  recorded response, tied to an approved machine entry, and paid by the operator (`ARC-30`).
- **The box plane pauses while a vendor call is open or unresolved** — to the set's machines
  at that vendor (`STA-24`).
- **First contact is through a jump host** (`CHN-R6`).

**The scope's local permission ends with its session.** *Amended 2026-11-03* (ADR-0054): when
the session that approved an untyped vendor scope ends (`STA-23`), the scope's local permission
closes, and with it the exclusivity the first condition above keeps while the scope stands. A
successor that is to call the vendor approves a scope afresh, on the card where it accepts the
mode (`SEC-14`); one act on that card may both approve the scope and accept the mode.
Resupplying the credential, or accepting the mode alone, carries no permission over. A Lock, a
reload or an ordinary hide does not close it, since none of them ends a session: `STA-23` says
"Explicit app Lock, pagehide including entry to the back-forward cache, reload, worker shutdown,
freeze and discard MUST NOT end a session", and `STA-23` says "An ordinary visibility-only hide
MUST NOT end or pause an unlocked session, clear its runtime authority, or invalidate its
approvals." Closing the permission does not revoke the
credential at the service, erases no record and ends no display of a credential still exposed
(`SEC-5`). The scope's calls and dispositions keep their records and their effect under
`STA-24`, and a fresh approval evades neither of its inheritance rules. Closing the exclusivity
removes that one obstacle to a successor binding the machines; it grants no binding (`SEC-1`)
and waives none of the conditions above, which the successor's own scope meets afresh.

**What the mode cannot keep out of model context, it shows.** A token the vendor mints and a
root password the vendor generates arrive in a response no adapter reads, so the model reads
them. The scope's card and the trust display say so; `CNF-12` and `CNF-14` are restated for
this mode rather than quietly failed.

**The operator's statement, labelled as theirs.** When the key is supplied, the card the
harness writes asks two questions, once, with nothing preselected:

1. "Are there other servers in this account that you care about?"
2. "Can this account pay for things by itself? (a saved card, a prepaid balance, auto-renew)"

"Not sure" counts as yes. The answers never block. They set the warnings — "may reach every
server in this account", "can spend without asking" — and they are journaled and restated at
every later irreversible act on the set (`SEC-14`).

**The best practice** is a vendor identity derived per set, or a fresh project per set, so that
the credential reaches nothing else by construction. A derived vendor identity cannot be
derived today (`SEC-5` row 22).

Classification has an honest boundary: only an origin an adapter covers can be recognised by
hostname, and the conditions above attach where a session provisions machines through a scope.
A third-party deployment or networking service may well administer machines, the harness
cannot know, and that unknown authority is precisely what the blast-radius statement counts an
active scope as.

### SEC-5 — the credential inventory

**Every credential the harness holds or places MUST appear in the table below, with the
lifetime and disposal it states. Anything not in the table is forbidden.**

This is an enumeration rather than a prohibition with exceptions, and the change is not
cosmetic: the previous form was a ban with a growing exception list, and every entry was
added *after* a review found the rule already being broken. A table cannot be silently
outgrown, because adding a credential means adding a row.

| # | Credential | Origin | Where it lives | Lifetime | What it authorizes | How it dies |
|---|---|---|---|---|---|---|
| 1 | Vendor API credential, used through a typed adapter; an account-free vendor's balance credential is row 27 | Operator | Browser memory only | The sessions it is supplied to, or one deterministic harness flow (`STA-18`, `ARC-21`, Replace's own flow `STA-17`, the dedicated rescue rekey `STA-17`, or the deletion check `SEC-4`) | Whatever the vendor grants it, up to full account authority; the adapter authorizes session operations against the calling session's bound set, so one credential may serve several sessions; it authorizes the abandonment flow against this setup's own create response or evidence tied to the seed-derived key, Replace's flow only for an LNVPS rebuild's old machine's stop, its renewal-off and the read to confirm that renewal-off, the dedicated rescue rekey only for `STG-4`'s rescue calls on the one Robot server its own approval names and the reset back into that server's installed system (`SEC-4`), and the deletion check only for `STG-21a`'s deletion reads under the stopped machine's own key (`SEC-4`); Replace's calls and the deletion check use the stopped machine's own key (row 22, T44), so this row gives their flow authority, not their credential's origin or storage; the rescue rekey's calls use the operator's Robot credential itself | Session or flow ends |
| 2 | Inference **session** key | Minted from row 14 (procured); supplied by the operator (BYO) | Procured: encrypted local store under the data key and working memory (`ARC-31a`); BYO: browser memory only | One session; a procured key is usable until its own expiry, and a session with its one automatic renewal holds at most two keys, the second minted at the first's expiry (`ARC-31a`) | Inference spend, **up to its own cap**; a session with its renewal, up to twice that cap across its two keys (procured contract: `ARC-31a`) | Revoked at session end, every key the session minted (procured); session ends (BYO) |
| 3 | **SSH client private key, one per machine** | **Derived** from row 15 at that machine's index (`STA-22`) | Re-derived on demand; nothing to export. Given to the machine's bound session and no other; a jump host's, at the jump host's own index, is given to no session (`CHN-R6`); during Replace, the machine's old and new keys are held by the harness's model-free Replace flow and given to no session (`STA-17`); during the dedicated rescue rekey, the machine's new key is held by that model-free flow and given to no session (`STA-17`) | Machine lifetime | Login to **that one machine** | Removed from the machine by Replace's migration (Replace is a new seed), except where it stays under `STA-17`; a jump host's dies with the jump host |
| 4 | **Relay key**, one per pass | Derived from row 15 (`STA-22`); its public half is what the relay binds a bought pass to (`CHN-15`), and what the LNVPS path hands the publisher out of band | Re-derived on demand; nothing to store | Until the pass expires or is revoked | Reaching recorded destinations within the relay's coverage (`CHN-16`, `CHN-11`), recording destinations and revoking the pass | Pass expires or replacement is confirmed under `STA-17`, by signed revocation or the LNVPS path's manual retirement |
| 5 | Host-key pins | Harness `ready_to_reset` job read (`ARC-43`), vendor publication (`CHN-R7`), rescue (`CHN-R1`), attest (`CHN-R5`), attest by host certificate (`CHN-R5a`), or a first contact from a jump host (`CHN-R6`), recorded with which; `STA-17`'s scoped host-key read, which is no pin, held beside them | Encrypted at rest, each key as its `{family, fingerprint}` and no key bytes, the journal's copies of the job records of `ready_to_reset` and the scoped read included (`ARC-43`, `STA-17`); exported in the sheet, except `STA-17`'s scoped host-key read, which is not exported | Installed system: until that machine's reinstall or destruction. Rescue: one boot (`CHN-R1`). A jump host's: one first contact; the scoped read: trusted for that one reset back only | Nothing — integrity reference | Installed pin retired on that machine's reinstall and removed on destruction; rescue pin discarded at the reset; a jump host's pin discarded with the jump host, the route label (`CHN-R6`) being what the display keeps; the scoped read kept in the journal for its entry's lifetime and not exported, so a Restore loses it (`STA-17`) |
| 6 | Exposure ledger | Harness-derived | Encrypted at rest; exported in the sheet | Machine lifetime | Nothing — record | Machine destroyed |
| 7 | **Attest sender key**, one per machine — a jump host pinned by attest included, at its own index | Derived from row 15 (`STA-22`) | Boot user-data; **never stored in the browser**, re-derived to check the seal | Until the browser accepts one introduction, or its window closes | **One** host-key introduction (`CHN-7`) | **The browser stops listening (`CHN-5`)** — that is the bound; scrubbed from disk as defence in depth (`CHN-6`); the metadata copy is permanent and worthless |
| 8 | ~~Drop-box collection token~~ | — | — | — | — | **Row retired.** The drop-box is gone (`CHN-4`); the attest post is a gift-wrapped event to an inbox any Nostr relay provides. |
| 9 | Rescue root password, in a typed adapter's response | Vendor-generated, in an API response | Never stored | Never used | Root login the harness declines to use | **Redacted before the response is recorded or reaches a model.** Under an untyped vendor scope no adapter reads the response, so a vendor-generated password is outside this row and inside model context, and is shown as that (`SEC-4`) |
| 10 | Recovery sheet passphrase | Operator-chosen | Never stored anywhere | Operator's memory | Unwraps the sheet | Not applicable |
| 11 | Untyped-scope credential — a vendor's included, under `SEC-4`'s untyped vendor scope | Operator | Browser memory only | Until the operator revokes or rotates it | **Unbounded at that origin** | Operator revokes at the service |
| 12 | **Application secret placed on a machine** | Operator, on `place_secret`'s card (`ARC-43`); a key the harness mints for an application is row 24, whose placement this row's rules govern under `ARC-1b` | Browser memory until the placing session ends, then the machine alone; briefly in the local paste re-arm card (`ARC-43`), cleared after reference construction and never persisted or sent | Machine lifetime | Whatever the application it was placed for uses it for | Machine destroyed (at LNVPS, the vendor's confirmed deletion, not the stop that stands in for a destroy, `ARC-22`), that placement's recorded rotation (the rotation paragraph below), or the operator reports that placement revoked at its service (`ARC-43`), which ends its live listing, not its exposure; report correction follows `ARC-43` |
| 13 | ~~Injected SSH host private key~~ | — | — | — | — | **Row retired. `CHN-R3` is abandoned**: user-data stays readable from the vendor's metadata endpoint for the instance's life, so the key would be permanently re-fetchable by anything on the machine. No exception wording fixes that. |
| 14 | **Inference account credential** (procured only) | Operator, on funding an account-free balance | Encrypted at rest; **exported in the sheet** | Until the balance is spent | The remaining balance; minting and revoking rows 2 and 24; attaching a funding source (`ARC-31a`, `ARC-1b`) | Spent down or abandoned — **it is bearer and cannot be revoked** |
| 15 | **Operator seed** | Operator, at first use; backed up by the operator | Encrypted at rest; **in the operator's head or seed backup**, never in the sheet; words displayed only in `STA-23`'s ceremony | Until replaced | Deriving rows 3, 4, 7, 16, 17 and 25 — **every maintained machine, every relay pass, every future introduction, and every declared handoff** (`STA-22`) | Replaced by a new seed on Replace (`STA-17`); the old one is not revocable, only abandoned — and it is still needed *during* Replace, until the last step that needs it is done, and for each use of a row-17 handoff allocated under it while that handoff's declared lifetime runs (`STA-17`) |
| 16 | **Attest recipient key**, one per machine — a jump host pinned by attest included, at its own index | Derived from row 15 (`STA-22`) | Re-derived on demand; public half in boot user-data | Until the introduction is accepted or the window closes | Decrypting **one** machine's introduction, and authenticating the inbox subscription that receives it (NIP-42, `CHN-18`) | The browser stops listening; the key is never used again |
| 17 | **Post-harness credential** (profiles declaring a handoff credential) | Derived from row 15 (`STA-22`); public half installed only on the machines the profile's handoff slot declares, during setup, before the handoff point (`ARC-19a`) | Re-derived on demand; nothing stored | As declared by the profile's handoff slot | Exactly the reach the profile's handoff slot declares, and no more — btc-policy's instance is the coordinator peer credential | As declared by the profile's handoff slot |
| 18 | Local unlock passphrase | Operator-chosen, any length including none; 16 or more Unicode code points recommended (`STA-23`, [ADR-0089](./docs/adr/0089-the-local-unlock-passphrase-is-recommended-not-required.md)) | Input UI briefly, then harness-worker memory; never persisted or sent | Unlock, passphrase change or seed re-display (`STA-23`) | Derives row 19 to unwrap the local data key. With an empty passphrase, anyone holding a copy of the local store can derive row 19, unwrap row 20, read every credential this inventory keeps in the local store, and forge records that authenticate. A short passphrase allows offline guessing, and a successful guess gives the same access | Input and buffers cleared after use |
| 19 | Wrapping key (local store or sheet) | PBKDF2 from row 18 or row 10, with independent salts and purposes | Harness-worker memory only | Wrap/unwrap operation | Unwraps one row-20 key | Cleared after wrap/unwrap |
| 20 | Data-encryption key (local store or sheet) | Browser CSPRNG, independent per store/export | Harness-worker memory; only an authenticated wrapped copy persists | Local store unlocked; sheet import/export operation | Decrypts the named local store or sheet, never another purpose | Cleared on lock/end; replaced on re-encryption |
| 21 | **Jump-vendor credential**: a vendor credential supplied separately from the target's (`CHN-R6`) | Operator | Browser memory only, held by the jump-host flow; never given to a session | One jump-host flow, from the create to the confirmed destroy | Creating one jump host, reading its address and destroying it, through the jump vendor's adapter | Flow ends |
| 22 | **Derived vendor identity** — not derivable today | — | — | — | — | No role exists for it. `STA-22` says "an implementation must not choose paths independently", and credential format v1 (`STA-22a`) defines no role, index family or known-answer vector for a vendor identity; until it does, none is derived or used (`OPN-26`) |
| 23 | **Placed-secret scan key and reference**, per secret | Fresh independent browser-CSPRNG key `K` on placement or re-arm; reference `HMAC-SHA-256(K, SHA-256(value))` plus byte length `L` | Encrypted local store under `STA-23`; working copy only in browser memory. Neither key nor reference goes to the machine, sheet, model, transcript or app origin | Until that placement's recorded rotation (the rotation paragraph below), machine destruction (at LNVPS, the vendor's confirmed deletion, not the stop that stands in for a destroy, `ARC-22`), the operator's report of that placement (`ARC-43`) or local-store loss; re-arm replaces it with a fresh key/reference, including after report correction (`ARC-43`) | Local exact-value comparison only; no external authority | Cleared from working memory on explicit app Lock, worker shutdown or session end; an ordinary hide retains the working copy while its worker survives (`STA-23`: "An ordinary visibility-only hide MUST NOT end or pause an unlocked session, clear its runtime authority, or invalidate its approvals."); persistent copy removed on that placement's recorded rotation, destruction or the operator's report, lost with the store |
| 24 | **Application inference key**, one per placement (`ARC-1b`) | Minted by the harness from row 14 for one operator's application, at the model's request or the operator's own press, through `place_inference_key`, only after the operator presses "Create key" on its card; "Don't" mints nothing and spends nothing | Encrypted local store under the data key, beside row 14, sealed in its mint terminal, which stays in the append-only journal as row 2's seal does; working memory only while it is being placed; never in model context, the transcript or the sheet. On that application's machine, placed as row 12 is (`ARC-43`), outside model context. The issuer's identifier for it is journaled with the placement in its machine's state, with its cap and expiry, and exported in the sheet; the key itself is not (`ARC-1b`, `STA-16`) | Until the first of: the revocation its machine's destruction triggers, its expiry 30 days after its mint authorization, or the operator's revocation; never the session's end. Its placement on the machine lasts as row 12's does | Inference spend for that application, up to its own cap of 0.25 US dollars (`ARC-1b`); it cannot raise its cap, mint another or attach funding; like row 2, it can read the account's usage history (`ARC-31a`) | Revoked by harness code with row 14 once its machine's destroy is confirmed (at LNVPS, the stop that stands in for a destroy, `ARC-22`) or when the operator revokes it from the trust display; otherwise it expires at the issuer. A session's End revokes nothing of it; unknown revocation stays unknown (`ARC-1b`) |
| 25 | **Attest certificate authority**, one per machine (`CHN-R5a`) | Derived from row 15 (`STA-22`, role 6) | Boot user-data; **never stored in the browser**; its public half is journaled with the introduction and can be re-derived | Until the browser accepts one certificate, or the deadline passes | **One** host-key introduction (`CHN-7`) | The introduction is journaled consumed or its deadline passes, which is the bound; scrubbed from disk as defence in depth (`CHN-6`); the metadata and API copies are permanent and worthless |
| 26 | **T3 Code link code**, one per link | Minted by T3's service at the operator's press, on a machine that runs T3 Code | Memory of the unlocked page; the URL the operator's browser opens, and so possibly that browser's history; and, from the request until its copy there is removed, a folder on the machine that only root reads, so work with root access there can read it too. The harness puts it in no journal, log, sheet or model context | The page stops showing it when its own estimate of the time left runs out: at most ten minutes from the machine's answer, so a delayed answer shows it for longer. The link process on the machine can run longer, and only T3's service ends the code | Connecting this machine to the T3 account that approves it; that account's lasting access is `TRU-E14`'s, not the code's | Approved, denied or expired at T3's service. The machine's copy goes when the link process ends by itself. If that process is killed first, the copy stays until the page's next request there about the link, or a restart. Removing a copy does not prove that the service has dropped the code |
| 27 | **Vendor balance credential**, one current per enrolment at an account-free vendor's exact origin | Minted by the vendor when the harness enrols on the operator's press, or from row 28; it opens a prepaid balance with no account behind it | Encrypted local store under the data key, and working memory while the store is unlocked; used by that vendor's typed adapter only | Until replaced from row 28, until the vendor ends it, or until the balance ends; losing the store loses this copy, not the credential | Reading that balance, its deposits, machines and operations; opening deposits; and creating, extending where offered, and deleting the machines bought with it. What each call needs is unchanged (`SEC-4`, `STA-24`) | A new one minted from row 28, or the vendor's own invalidation; otherwise it is bearer ([ADR-0090](./docs/adr/0090-a-prepaid-vendor-balance-keeps-its-credential-in-the-encrypted-store.md)) |
| 28 | **Vendor recovery credential**, one per enrolment of row 27 | Minted by the vendor at that enrolment, and shown once | Memory of the credential flow (`SEC-4`) only, for its one display or its entry by the operator; afterwards the operator's own copy. Never stored, encrypted or not | As long as the vendor keeps the enrolment; minting a new row 27 does not change it | Minting a new row 27, which ends the old one | The end of the enrolment at the vendor |

**Rows 27 and 28 stay between the store, the adapter and the operator.** Neither credential may
enter a session, a model context, a machine, the transcript, a log, a diagnostic or a recovery
sheet, and both are removed from a vendor's answer before it is recorded or shown anywhere else.
Each is sent only to the exact HTTPS origin of its enrolment, with redirects refused. The harness
clears row 28 from memory when its display or entry ends, on Lock and on pagehide.
A row 27 is used only after it is durably sealed in the local store.

**The recovery credential is matched to its balance before anything is sent.** At enrolment the store
keeps the enrolment's origin and a SHA-256 digest of row 28, which is a random value the vendor made.
A mint for a recorded balance MUST first compare the digest of what the operator entered, and a
different one is refused with no request. A store with no such record, as after a lost phone, can only
say that it opened the balance this recovery credential belongs to (`STA-17`). No import of a sheet
or a local-store backup makes row 27 usable: the balance is opened again from row 28.

For rows 5, 6, 12 and 23, LNVPS destruction means the durably recorded deletion confirmation.
For its predicate, see `STG-21a`; for abandonment, see `ARC-22`.
`STG-21a` says "This is accepted vendor risk, not proof of host destruction in every source-permitted execution."
Its completion limit is "No post-confirmation reappearance handling is specified: the resulting billing-display gap remains,
and completion does not claim permanent id absence or coverage of that gap."
Until confirmation, retain outstanding-machine truth and placed-secret duties; stop, a deletion date and
operator disposition end none of them. This adds no reappearance handling.

**A machine's destruction retires its row 23 references; what was withheld stays withheld.**
When the existing deletion evidence for machine M has been admitted by its reconciliation
contract and durably recorded (`STA-20`; at LNVPS, the deletion confirmation above), with its
existing evidence limits, the row 23 scan key and reference of every placement on M end;
`ARC-43` owns what that does to its wait. A stop, renewal-off, a passed deletion date, a
reinstall or a disposition is not this boundary and retires no row 23 reference. `STA-20` says
"A stopped machine, installation failure, loss, disposition or allocation status is not deletion
evidence." The boundary claims neither physical erasure nor revocation of the credential at its
service. Destruction never counts as a scan: bytes withheld before it stay withheld, and no old
range becomes scanned, safe or releasable because a reference retired. That holds whichever
reference withheld the range: a range on a peer in M's bound set withheld before the destruction
only for another machine's unarmed reference stays withheld after that reference is re-armed and
checks it clean. The withholding decision follows the record or range, not the time it is read:
re-collecting, replaying, re-requesting or displaying a pre-destruction range after the
destruction, or giving it a later retrieval time, does not make it new output, and a range whose
production after the destruction is not established stays pre-destruction. A machine-reported
time or sequence establishes nothing: `STA-21` says "The job record is machine-reported and
advisory." That identity and classification are protected and non-secret: no raw application
value, bare digest or expired scan material is retained or exported for them. Output is produced
after the destruction only when the box-plane job that produced it was dispatched after M's
deletion evidence was durably recorded; a job dispatched before that record and still running
across it stays pre-destruction, and its bytes not scanned against M's references before that
record stay withheld. Re-collecting, replaying, re-requesting or displaying a range dispatches
no new job. Such a later job's output is new output even when its command reads a file written
before the destruction: it is scanned under the references still required and released under
every other prerequisite. That includes a later command that prints a withheld range back, from
a copy or from the withheld job's own record under `/var/lib/tau-web/jobs` (`STA-20`), while the
original range stays withheld. Withholding keeps a range out of model input and the transcript,
not off the machine, as row 12's caveat says of a placed secret: `place_secret` "does not keep
it from a model that later reads the machine's filesystem with the root shell `OVR-2` grants".
`SEC-6`'s trust display states it: "including a later command's output that prints back a range
withheld before it". Output produced after the destruction is no longer compared against M's
references.

**An operator report retires one placement's row 23 reference; what was withheld stays
withheld.** When the operator's report for placement P (`ARC-43`) is durably recorded (`STA-3`),
P's row 23 scan key and reference end. A correction under `ARC-43` restores a future required
reference with fresh material only; it never re-creates the ended key or reference. The report claims neither
erasure of the value nor that its copies or earlier disclosures are gone; the harness trusts it as
the operator's statement and does not verify it at the service. A report never counts as a scan:
bytes withheld before it stay withheld, and no old range becomes scanned, safe or releasable
because P's reference retired, whichever reference withheld it. The destruction paragraph's
boundary applies with P's report in place of M's deletion evidence: output is produced after the
report only when the box-plane job that produced it was dispatched after the report was durably
recorded; a job dispatched before that record and still running across it stays pre-report;
re-collecting, replaying, re-requesting or displaying a range dispatches no new job and makes it
no newer; and a range whose production after the report is not established stays pre-report. The
report's recorded time and a machine-reported time or sequence establish nothing about a range.
After local-store loss nothing restores P's ended reference: every job record from before the
loss on P's machine, and on every live machine the sheet's exposure ledger records in a bound
set with P's machine (`STA-10`), stays withheld for P, whether P's machine is live or destroyed
([ADR-0067](./docs/adr/0067-a-reported-placements-older-output-stays-withheld-on-its-bound-machines.md)),
and a sheet's `operator_reported_at` classifies no output. No pre-loss record on a machine that
ledger never records in a bound set with P's machine is withheld for P; such a record owes every
other required reference and release prerequisite. Which output is from before the loss is the
loss boundary the mark paragraph below states.
Output produced after the report is no longer compared against P's reference while the report
is uncorrected and owes every other required reference and release prerequisite. Once a
correction is durably appended, every affected unreleased range owes the restored required
reference, even if its output was ready or checked before correction; both model and transcript
publication consult the current state. No earlier check exempts it. Any output withheld before
correction stays withheld, even after a successful fresh re-arm; output already released is
never recalled, recovered or erased. The pre-report and pre-loss boundaries above remain in
force, including on recorded peers: correction and re-arm supply no retroactive scan and
repair no omitted placement or ledger edge. P's identity and the report are protected and
non-secret: no raw application value, bare digest or expired scan material is retained or
exported for them. The report ends P only; another placement holding the same bytes keeps its own
reference.

**A rotation retires the old placement's row 23 reference; what was withheld stays withheld.**
The disposed-placement exception below qualifies P's end as well as every additional end.
When the journal act that records the rotation of placement P through `place_secret` (`ARC-43`)
is durably recorded (`STA-3`), P's row 23 scan key and reference end, and nothing re-creates
them; the new placement's reference is its own
([ADR-0061](./docs/adr/0061-a-rotation-keeps-the-old-placements-older-output-withheld.md)). An
uncorrected reported placement loses no reference at its rotation; a corrected placement's
restored reference ends at that act under the same scan boundary. The
rotation claims neither revocation of the old value at its service nor erasure of its copies. A
rotation never counts as a scan: bytes withheld before it stay withheld, and no old range becomes
scanned, safe or releasable because P's reference retired, whichever reference withheld it, a
range withheld while P's reference was unarmed included. The destruction paragraph's boundary
applies with P's rotation in place of M's deletion evidence: output is produced after the
rotation only when the box-plane job that produced it was dispatched after that act was durably
recorded; a job dispatched before that record stays pre-rotation whether it finished before the
record or is still running across it, and its bytes not scanned against P's reference before
that record stay withheld; re-collecting, replaying, re-requesting or displaying a range
dispatches no new job and makes it no newer; and a range whose production after the rotation is
not established stays pre-rotation. A machine-reported time or sequence, and the new placement's
recorded time, establish nothing about a range. This holds from the act that records the rotation on while
the local store stays intact, in the rotating session and every later one, a rotation recorded
after a Restore included; after a local-store loss that follows the rotation, the next paragraph
governs. Output produced after the
rotation is no longer compared against P's reference, including a later command's output that
prints back a range withheld before it, while the original range stays withheld; it owes the new
placement's reference and every other required reference and release prerequisite. P's identity
and the rotation are protected and non-secret: no raw application value, bare digest or expired
scan material is retained or exported for them. The act that records the rotation is the one that
admits the rotation job's completed root-only job record with a zero exit; `STA-20` says such a
record "MUST instead supply its real output and exit under the existing settlement and admission
rules"
([ADR-0063](./docs/adr/0063-a-rotation-is-recorded-by-its-zero-exit-job-record.md)). The
record made before the bytes leave (`ARC-8`), a nonzero exit, a job that stays unresolved
(`STA-8`) and a disposition (`STA-24`) record no rotation: P's scan key and reference stay as they
were, armed or unarmed; a P without an uncorrected report stays live and required unless
independently ended, and an uncorrected reported P stays in operator-reported history; no
`reference_ended` mark is set. A job record of a rotation call
that a disposition disposed records no rotation, whenever collected; it is journaled and shown.
`ARC-43` owns the new placement's listing and its required reference from the record made before
its bytes leave.

The same journal act also records the rotation of every earlier still-live placement without a report
at exactly P's machine, application name, secret name and path whose own completed root-only
`place_secret` job record the journal admitted before this rotation's record made before its
bytes leave. The machine is identified by its seed and machine index together; earlier means
that placement's pre-send record precedes this rotation's pre-send record in journal order,
never a comparison of placement times, values, digests or machine claims. Each such placement
ends as P does under this paragraph's scan boundary, in the same durable act; its reference
ends and nothing re-creates it; an uncorrected reported placement loses no reference.
For this end-set rule, a corrected reported placement not independently ended is still-live,
as a placement without a report is; it owes the same completed-record and disposed-placement
checks. An uncorrected reported placement has no restored reference to lose. Every recorded
rotation also records an independent end for each reported placement it actually ends, so no
later correction or Restore revives it.
The no-revocation and no-erasure limit applies to every value whose reference the act ends.
The next paragraph's mark follows each unreported placement's recorded rotation, including
when P has a report and only an earlier unreported attempt's reference ends
([ADR-0069](./docs/adr/0069-first-placements-are-recorded-before-send-and-completed-attempts-rotate-together.md)).
The act does not record the rotation of a placement at that machine, application name,
secret name and path whose call the journal records as disposed and whose completed
root-only job record was not admitted before this rotation's pre-send record, whether
that placement is P or an earlier one, the first at its destination included. Its job
may still write after this rotation. That placement stays live and its reference stays
required, armed or unarmed as before. Output produced after this rotation still owes that
retained placement's reference and every other release prerequisite; the paragraph's
cessation of comparison applies only to placements whose rotation the act records.
A completed record admitted after pre-send, before
or after this rotation's zero-exit admission, does not enlarge this rotation's fixed end
set retroactively. A later eligible rotation whose pre-send record follows that completed
record's admission ends the placement when that later rotation's act is recorded under
the completed-attempt rule above; its
existing destruction and operator-report ends retain their terms. A disposed call's
completed record still records no rotation of its own. The later rotation's zero-exit
record is admitted and its rotation recorded even when it ends no predecessor; a
retained predecessor sets no `reference_ended` mark. Each other placement actually ended
keeps this paragraph's scan boundary and the next paragraph's mark
([ADR-0070](./docs/adr/0070-a-rotation-keeps-a-possibly-unfinished-predecessors-reference.md)).

**After store loss, a machine marked for an ended unreported placement keeps its older job
records withheld.** A placement Q without a report leaves later sheets when its secret is
rotated or its machine is destroyed, so after local-store loss no sheet names Q and nothing
restores its ended reference. The journal act that records Q's rotation, or the admitted
deletion evidence of Q's machine, marks the `machine_states` entry of Q's machine while that
machine stays live and of every live machine the exposure ledger records in a bound set with it
(`STA-10`), whether or not Q's reference is armed; the credential format's `reference_ended` member carries the mark, and nothing
clears it
([ADR-0060](./docs/adr/0060-a-machine-mark-keeps-an-ended-unreported-placements-older-output-withheld.md)). After a Restore, every job record from before the loss on a marked machine stays
withheld, as it does for a reported placement. Only output whose box-plane job the restored
journal records as dispatched after the loss is new, and it is scanned under the references
still required and released under every other prerequisite. Re-collecting, replaying,
re-requesting or displaying a pre-loss record, or giving it a later retrieval time, makes it no
newer, a job dispatched before the loss and still running across it stays pre-loss, and a
machine-reported time or sequence establishes nothing. Output produced after the loss is not
compared against the ended reference, including a later command's output that prints a withheld
record back, while the original record stays withheld. The mark names no placement,
value or reference, and a sheet holds it as of export (`STA-16`): it covers no end the journal
recorded after that sheet's export.

Rows 18–20 use the versioned envelope in `STA-23`. Row 15 derives row 17 as well as the
machine and relay credentials. Derivation indices, resource mappings and allocator counters
are encrypted recoverable metadata (`STA-22b`); a seed alone cannot discover them. A restored
seed is barred from new allocations until Replace. Losing an old seed or metadata prevents
direct Replace; Robot's vendor-authenticated rescue route (`STA-17`) is held for now (`STA-16`).

**Row 12 carries a caveat that MUST be stated wherever it is offered.** `place_secret`
(`ARC-43`) keeps the secret out of the transcript and out of model context *on the way in*. It
does not keep it from a model that later reads the machine's filesystem with the root shell
`OVR-2` grants, nor from one that touched the machine earlier and left something behind. An
application secret on a machine is therefore permanently inside the reach of every model that
has touched or will touch that machine, and is counted under `SEC-6`. Anything else would be
the overstatement this design refuses everywhere else.

**Exact copies of a placed secret whose reference the browser holds are redacted from box-plane
output before that output reaches the model or the transcript, and the claim is no wider than
that.** During placement
the scan may compare the entered value in browser memory. Later it MUST compare
`HMAC-SHA-256(K, SHA-256(window))` against row 23's reference, over raw-byte windows of length
`L`, including windows crossing output chunks, before decoding or release to either sink.
Unscanned bytes MUST be withheld; matches become visible redaction markers naming the secret,
never silent omissions. The browser retains only the scan key, keyed reference and byte length
after the value is cleared; neither a bare hash nor the value persists there. Every placed
secret MUST be at least **16 bytes**, checked at placement and at every re-arm from a machine
report or a paste. One bound applies to every value: the harness cannot classify a value and
`place_secret` takes no kind. A machine-reported length below the minimum falls back to the
local paste (`ARC-43`); a pasted value below it is refused and the reference stays unarmed,
with rotation through `place_secret` the way on once `ARC-17`'s placement gates admit it.
The refusal MUST say to mint or choose a longer value at the service and offer no override: a
refused value typed into a model `exec` would sit in context and transcript. The minimum and
visible named markers bound misleading output (ADR-0041); this is output legibility, never an
entropy claim. Placement and recovery arming are `ARC-43`'s procedures.

For application-secret custody in the journal and other origin-private storage, local
storage and service-worker caches, recovery-sheet payloads, job artifacts, logs,
diagnostics, requests, harness reports, final worker/page messages, rendered reporting
text and harness-composed model/transcript framing, a complete exact matching window is a
carried occurrence unless every byte has demonstrated permitted provenance below. This interprets custody at those
sinks; it changes neither authorized holders and lifetimes nor the later-output scan's
exact-value limitation.

Permitted provenance comprises:
- harness-owned serializer keys and punctuation, assets compiled into the signed bundle, fixed labels, truthful typed statuses,
  fixed refusal text and named redaction markers;
- public identities and counters generated without taking their bytes from the entered
  value or its secret-derived material, and independently generated random fields; and
- outputs of the cryptographic operations prescribed by this inventory and
  [credential format v1](./docs/design/credential-format-v1.md) and
  [Protected browser evidence v1](docs/design/protected-evidence-v1.md#5-scan-reservations-and-attempt-fences), only through their
  prescribed generation paths and at the fields and sinks those contracts authorize.

Selecting the truthful typed outcome or the specified named marker does not carry the
value's bytes. Selecting or assembling literals to spell or encode those bytes does.
Cryptographic output in the last class is an authorized protected representation, not a
claim of independence from its plaintext or of impossible coincidence. Covered logical
content and plaintext MUST satisfy custody before encoding or encryption, and the final
representation MUST be checked too. This permission introduces no value-derived field,
encryption of the raw application value into a journal event, bare-digest retention,
raw-digest release or export of scan material. A field called hash, nonce or ciphertext
qualifies only by its prescribed construction, never by its name.

One exception holds for an application inference key (`ARC-1b`, row 24): its own sealed mint
terminal, which carries the key encrypted under the data key as `ARC-31a`'s seal carries a
session key, is permitted custody of that key. It is not a carried occurrence for that key's
placement, re-arm or any other custody check. It is the only journal event that may carry the
key; every other sink keeps the rules above, and any other record carrying the key is a carried
occurrence.

Bytes supplied by an operator, model, machine, vendor or relay, reflected requests,
interpolated names or diagnostics, and any encoding of such content retain custody
protection. Unknown provenance receives no exception. Evaluate every complete matching
window, including windows across fields, delimiters, encodings, wrappers, markers and later
composition. Any byte without permitted provenance makes the whole window a carried
occurrence; safe leaves alone establish no safe composition.

Mutable carried content may take the visible marker naming the secret. A machine-reported
fact first known only after its act's effects is mutable carried content when custody
requires its marker: compute each required comparison on the genuine value first, record
its truthful outcome, and give the fact the named marker in each listed final representation
that would otherwise contain a carried occurrence. This forges no equality and omits no
required evidence. This includes vendor- or relay-reported facts first known only after the
request's effects.

Browser-held evidence may omit a post-effect received fact's raw display token only while
showing its visible named withholding and retaining every genuine relation and outcome
needed by admission, replay and reporting, computed on the validated facts before omission.
Received absence, withholding and retention remain distinct. No numeric placeholder or
masked equality stands for a received fact. The protected browser form is not accepted as
a machine or vendor wire record. Canonical facts copied from the intent remain pre-effect required facts. Their newly
composed post-effect display copies may be visibly withheld while preserving their genuine
comparison and association. A canonical placement name remains unchanged; an unsafe name
display in a final projection, including a refused entering callback, may be unavailable
with typed association and payload-local index lookup. No length-derived guard or scan
material enters that lookup. This representation grants no new operation or settlement
authority. The exact
payload, association, deterministic name-conflict fallback, scan-attempt reservation and
atomic page-transition rules have one home in
[Protected browser evidence v1](docs/design/protected-evidence-v1.md).

New substituted payloads retain authenticated intrinsic facts distinguishing inserted
marker literals from preserved external bytes through their actual encodings. Only
constructor-demonstrated literals receive marker provenance; interpolated names and
unlisted external content retain their origins. Legacy records are not rewritten, and
marker spelling or authentication alone does not recover erased payload provenance.
Ambiguous legacy payload remains carried and may refuse a new placement or re-arm before
effects. New demonstrated wholly permitted coincidences retain the progress rule.

Required facts
recorded unchanged, identity comparisons and truthful evidence MUST remain truthful. If
custody cannot be satisfied without changing such a required fact, refuse the affected act
before its effects; the same applies to later acts introducing such facts while a reference
is live. A match consisting wholly of permitted provenance MUST NOT by itself refuse
placement, re-arm or a required operation. Required appends, replay, evidence and useful
structured reports remain possible, subject to genuine operational failures and the
existing encryption bound. No collision-driven retry or reference retirement is introduced.

Every exact match in raw machine output MUST still be redacted before decoding or release
to model or transcript, including across chunks and regardless of any claim about its
origin. Subsequent harness framing and markers receive the complete-window evaluation
above; a match joining output payload and framing receives no structural exception.

This rule permits visible byte coincidences at the listed final representations; it is
not a literal-absence guarantee there. It introduces no serializer-language admission test,
credential classification, entropy assessment, secret kind or additional minimum. All other
placement and re-arm gates remain. It does not extend detection to encoded, partial or
transformed machine output or remove the machine-side-output limitation below.

The scan sees exact values only: an encoded, partial or transformed copy passes. It covers
only placements whose reference the browser holds — none known only as "unknown since export"
(`STA-16`) — and a reference re-armed from a machine report covers the bytes the machine
reported, which may not be the value placed (`ARC-43`). It runs in
the browser — `STA-20a`'s output file lands on the machine before any browser scan runs — so
it is a statement about the harness's records and the model's context, never about what the
machine holds. The root-shell caveat on row 12 remains, including plaintext machine output.
[ADR-0041](./docs/adr/0041-secret-scan-rearms-from-machine-reports.md) records the choice and
its residual trust in the machine's current report.

**Rows 3, 7 and 16 cover a jump host's keys, and row 21 its vendor credential.** A jump host
(`CHN-R6`) is allocated its own index in the machine family, an index that is never an entry
of any session's bound set, and its keys are the ones those rows name at that index — rows 7
and 16 only where it is pinned by attest. Row 21
is what keeps the jump vendor's identity separate from the target's until row 22 can be
derived: a separately supplied credential, held by a harness flow no session holds.

**Rows 1, 2, 11 and 21 never reach storage.** Rows 1, 2 and 11 are re-supplied by the operator
each session, deliberately, which is why they appear in `STA-14`'s "dies with the phone" column;
row 21 is given to no session, and is supplied for each jump-host flow. Row 2 is the
one that changed shape: on the procured path it is no longer something the operator retypes but
something the harness **mints, caps, and revokes**, which is why its lifetime is now enforced
rather than asserted.

**Row 14 is an unrevocable service credential, and it holds money.** It
is a bearer value: whoever has it can spend the balance and mint keys against it. That is why
row 2 exists at all — a session gets a capped, expiring derivative rather than the thing itself
— and why `STA-17`'s Replace flow cannot treat it like row 4. Relay replacement follows
`STA-17`, including its manual LNVPS-path case; a stolen account credential can only be raced to the
bottom of its balance.
The bound is what the operator chose to fund.

A secret a service returns inside an untyped response is outside the harness's sight and
outside this table's reach; the moment such a secret is supplied *to* the harness as a
credential, it is covered. **One redaction is enforceable and mandatory**: every untyped
response is scanned for the harness's own held credentials before it reaches the model or the
record, because a service can echo the key it was sent. The scan sees exact values only.

For row 23, retained or reloaded scan material is the same independent random key and
encrypted reference already recorded, never seed-derived, regenerated on hide or replaced by
machine-reported bytes. No output may reach the transcript or model through an unscanned path
because the page was hidden or resumed. The data-key, seed and other credential rows retain
their own lifetimes; no inference cap or expiry is a lifetime for those holdings.

Unavailable vendor identity follows STA-24's confirmation and targeting boundary; its protected representation is defined in Protected browser evidence v1 §3a, with custody and projections in §4. Preserve genuine unavailable relations and required post-effect appends. No new retention, lifetime or detection exception is introduced.

### SEC-6 — minimize what the model can reach, and count the rest

**The harness MUST minimize what a model can reach and MUST count what remains in the blast
radius.** Minimizing means: deliver secrets redacted, keep them out of model context, prefer
generating on the machine over delivering, and prefer sealing where the tenant allows it.
Counting means: an application secret on a machine (`SEC-5` row 12) and an approved untyped
scope (row 11) both widen a model's reach beyond its bound set, and both appear in the
blast-radius statement and the trust display for as long as they are live. Every acceptable
weaker mode standing on a set (`SEC-14`) is counted and shown the same way, for the set.
Where Delivered appears, the trust display carries `ARC-43`'s evidence labels where applicable.
Where a machine's destruction has retired its placed-secret references, the trust display states
that output produced after the destruction is not checked for that machine's values, including
a later command's output that prints back a range withheld before it: `SEC-5` says "Output
produced after the destruction is no longer compared against M's references."
An uncorrected operator report (`ARC-43`) ends one placement's count: the trust display lists
that placement as operator-reported history, never as a live secret, and says the report is the
operator's statement, unverified at the service. It states that output produced after the report
is not checked for that placement's value while the report is uncorrected, including a later
command's output that prints back a range withheld before it: `SEC-5` says "Output produced
after the report is no longer compared against P's reference while the report is uncorrected".
A correction restores the live count and listing unless the placement independently ended.
The display MUST retain the original report/time and each correction and later report, identify
each interval with **no active scan requirement** from report to correction (or still open),
and describe the restored live requirement and its armed or unarmed status. It MUST state that
correction restores future protection only, leaves released output and prior withholding as
they stand, and neither verifies the service nor reverses an external revocation. The history
and intervals remain visible after re-arm, rotation, destruction and Restore; independent ends
are shown as such, never as live corrected placements. Where older data establishes no
independent-end eligibility, the display states that this history is unavailable. Restored facts carry `STA-16`'s
as-of-export qualification. The machine's other placements without an uncorrected report, its
untyped scopes and the weaker modes standing on its set are counted as before.
Beside each live placement whose required reference is armed, the trust display MUST state
that revocation at the service alone ends neither its live listing nor its scan, that the
operator report is offered only while the reference is unarmed, and that ending the placement
while its reference stays armed requires a rotation that records that placement's end,
once its placement gates admit it, or
destruction: `ARC-43` says "A placement whose key was revoked at its service while its
reference is armed is ended by a rotation that records that placement's rotation under `SEC-5`,
once `ARC-17`'s placement gates admit it, or by destruction."
([ADR-0068](./docs/adr/0068-the-trust-display-explains-an-armed-placements-live-listing.md)).
While the journal records that a rotation (`ARC-43`) has ended a placement's reference, the trust display
states beside the new placement that output produced after the rotation is not checked for the
old value, including a later command's output that prints back a range withheld before it:
`SEC-5` says "Output produced after the rotation is no longer compared against P's reference".
It states too that the rotation is not a revocation, and that revoking the old value at its
service is the operator's act, which the harness does not verify: `SEC-5` says "The rotation
claims neither revocation of the old value at its service nor erasure of its copies"
([ADR-0064](./docs/adr/0064-a-rotation-is-not-a-revocation-and-the-display-says-so.md)).
For an application inference key the harness revokes on the operator's act, so in place of
"which the harness does not verify" the display says that the rotation revokes nothing and that
the old key stays live until its expiry, its machine's destruction or the operator's Revoke
(`ARC-1b`).
Both statements cover each earlier attempt whose reference that act ended as well as the
old placement's when that act ended it: `SEC-5` says "Each such placement ends as P does under this paragraph's scan boundary"
and "The no-revocation and no-erasure limit applies to every value whose reference the act ends."
Neither statement covers a placement the disposed-placement exception retains: `SEC-5`
says "the paragraph's cessation of comparison applies only to placements whose rotation the act records".
For a rotated placement without a report, the `reference_ended` statement below is what the
display shows after Restore from a later sheet. A reported record retains its independent end
and any correction history under the credential format's payload version 8.
Where a restored machine state carries the `reference_ended` mark (`SEC-5`), the trust display
says that a placement reference that scanned the machine ended before export, names no
placement, and states that output produced after the Restore is not checked for that ended
value, including a later command's output that prints back a record withheld before the loss:
`SEC-5` says "Output produced after the loss is not compared against the ended reference".

This replaces an absolute the root shell already defeated. A tenant that needs the absolute
supplies it by procedure — `SEC-T4`.

### SEC-7 — briefs and feeds ship signed

**Briefs and advisory feed lists MUST ship in the signed bundle** and MUST NOT be fetched,
configured, or substituted at runtime. What *signed bundle* means today is defined once, in the
glossary: until `OPN-15` closes, compiled into the build the origin serves, with no signature
checked at runtime. Every use of the phrase in this corpus inherits that definition; `ARC-40`'s
"signs" is the same statement.

### SEC-8 — external content is untrusted

**All tool output and fetched external content MUST be typed as untrusted** and MUST NOT
authorize an action on its own, declare capabilities, or override policy.

In a build that selects signed discovery, CHN-19's compiled publisher-key pin delegates one narrow
authority: choosing transport locators for that publisher's existing relay-pass identity. Only the
harness's verification and selection under CHN-19 may produce a typed verified locator from the
fetched bytes. That locator is route input to a separately authorized call. The event itself
authorizes no call. Discovery MUST NOT
change a destination authorization, holder key or pass index, SSH or TLS host pin, vendor
identity, capability declaration, policy, brief or feed. A valid signed list does not make other
fetched content trusted, and does not authorize first-contact trust through a relay.

### SEC-9 — counts are shown per layer

**Trust counts MUST be shown per layer and MUST NOT be blended into a single score** — and
the provider layer MUST be labelled **requested**, never *observed* or *verified*: it is what
the harness asked the aggregator for, and the aggregator documents that for some models it may
override.

**A count MUST NOT be derived from something it does not measure.** The provider layer used to
be *observed* and had no source on the chosen aggregator; deriving it from the model name would
have produced a figure labelled *observed* that was read off the request. It is now *requested*,
which is a count of what was sent — and that label is the whole of its honesty. Should a
response ever carry the served provider, an *observed* count may sit beside the requested one;
until then there is one column, and it says what it is.

**A response's own report of the provider is compared, never shown as a count.** The aggregator
answers a provider selection with a *reported provider*, its own word about itself
(`CONTEXT.md`). The harness MUST compare it with the requested provider and MUST record it in
the call's terminal record (`ARC-31a`). The two are spelled differently — the request carries a
slug, the report a display name, `z-ai` against `Z.AI` — so until the aggregator publishes the
mapping `OPN-23` asks for and the bundle carries it, equality is by both names folded to lower
case with punctuation removed. A match displays nothing and proves nothing. A mismatch MUST be
surfaced on that machine as *requested X; the proxy reported Y* — the report's provenance kept in
the words, because it is the proxy saying it did not honour the request, and nothing more. A
selection whose response carries no report, or a report that, folded the same way, matches
neither the requested provider nor any other provider the bundle names, MUST be surfaced as
*unrecognized*. No column is derived from any of it. If the report
merely echoes the request the detector never fires, which is why the *observed* column above
stays a *may* and `OPN-23`'s ask stands. A provider is requested per session (`ARC-14`), so
"that machine" in this requirement is each machine of the session's bound set.

**When the requested provider is the maker of the weights, the display MUST say so on that
machine.** The maker is a fact the bundle records beside the model, never parsed from the
model's name (`CNF-41`). The counts are unchanged — `ARC-14` lists the layers — but the
requested provider and the maker are then one party, and the operator is told rather than left
to recognise the name.

### SEC-10 — the trusted list does not grow silently

**The trusted-party list MUST NOT grow silently.** Any feature adding a party to it is a
change of the same weight as a schema migration. The certificate authorities a WASM TLS
client would bundle (`CHN-12`) are such a growth, which is one reason that capability is
unbuilt.

### SEC-11 — the host key is checked

**An SSH session MUST check the host key against the stored fingerprint, and a key that does
not match MUST halt the session.** Through the relay no moment is exempt: a first contact with
neither a stored fingerprint nor an unconsumed attest certificate authority inside its deadline
(`CHN-R5a`) is refused there (`CHN-R4`). Exactly one first contact is made with
nothing to check the presented key against — the one from a jump host, inside a pinned outer
session (`CHN-R6`) — and that contact is trusted, not checked against a pin, and MUST be
presented to the operator as such. No other path may accept a key that neither a stored pin nor an
unconsumed `CHN-R5a` authority, inside its deadline, vouches for.

On the dedicated path, attest (`CHN-R5`) and LNVPS retrieve (`CHN-R7`), where a fingerprint
is stored before contact, the presented fingerprint's membership in the stored set is
`TauWeb.Pins.check` (ADR-0032). Under `CHN-R5a` no fingerprint is stored before contact: the first contact
is admitted only by that route's certificate check, against an unconsumed authority inside its deadline,
and from acceptance on the pinned fingerprint is checked like any stored pin. The certificate admission and
the pin it journals are outside the companion: `TauWeb.Pins.Source` has no case for them.
The LNVPS first-contact, mismatch and reinstall traces are owned by `CHN-R7`; `CNF-23`
requires "no contact with the machine before an eligible pin is active", including after
reinstall and restart. That implementation demonstration is outside the companion.
`CHN-R5` says "accepts the fingerprints only if the seal's author is the sender key it planted";
`CHN-5` says "Single-use MUST be enforced by the browser, not by any relay" and "Attest is a
first contact only for the current installation." Its reinstall rule says "After a vendor-API
reinstall, an unused introduction may establish the new pin only while its original browser
window is still open." These are the companion's admission assumptions (`ARC-43`, `CHN-5`). The jump-host
contact above remains outside it (T45); `check` has
no branch that admits a handshake with no eligible pin. Its halts distinguish no eligible
pin, a key that does not match, and the halt `STA-20b`'s resume rule explains. A restored pin
can be stored but ineligible for contact while revalidation is unresolved; see `STA-16`.
`TauWeb.Pins.mismatch_not_the_reset` is that the last two are never the same answer.

### SEC-12 — every off-machine call is recorded before it is sent

**Every off-machine call made with an operator credential MUST be recorded before it is
sent.** For a typed operation this is bookkeeping. For an untyped call it is the *only*
safeguard standing behind it, since the harness cannot bound what the credential authorizes.
For an inference request — the adapter's own call under the row-2 key — the record is an
intent with a local call id, then a terminal record of metadata, never the prompt body
(`ARC-31a`).

A call interrupted between the record and a confirmed response has an **unknown outcome**,
and for an untyped call no adapter exists to find out. So the record MUST carry that
unresolved state, the harness MUST NOT retry the call on its own or report it as failed, and
reconciliation belongs to the operator, at the service. `STA-8` is the same rule at the state
layer, and `STA-24` says what the unresolved state blocks: for an untyped call, every further
call under that scope until the operator disposes, and under an untyped vendor scope, after a
destructive disposition, until the operator replaces it. Under an untyped vendor scope the
record is also what the money rule reads: `SEC-4` says "An invoice is decoded by harness code
from the recorded response".

The CORS sent-but-unreadable case is engineered away: an origin's route is chosen by a
dedicated harmless probe before any side-effecting call exists, every untyped call carries a
custom header so no simple request exists, and a real call's failure never selects a new
route. Should an unreadable response occur anyway, it is the same unknown outcome.

### SEC-13 — the app holds no funds

**The app MUST NOT hold, forward, or custody funds.** A Bitcoin wallet able to pay for
machines is an intended future capability and it collides with this, so the collision is
recorded rather than resolved (`OPN-17`). Handing a machine's invoice to the operator's own
wallet (`ARC-30`) is not that capability: the app relays and holds nothing.

### SEC-14 — a weaker mode is accepted by name, before contact, and never entered by failing

**A weaker mode MUST be one of the named ones, accepted by the operator by its label for one
bound set before the first contact it governs. It MUST NOT be entered because a
stronger check failed, and it MUST be restated at every later irreversible act on any machine
of the set**
([ADR-0035](./docs/adr/0035-non-waivable-rules-and-acceptable-weaker-modes.md)).

The **acceptable weaker modes** are these and no others, each beside the **best practice** it
stands in for — which is used when available and shown when missing:

| Acceptable weaker mode | Best practice it stands in for | Owner |
|---|---|---|
| An installation with no artifact pin | A pinned distribution | `ARC-25` |
| A first contact from a jump host | A host key pinned out of band by retrieve or attest | `CHN-R6` |
| Acting on a goal with no brief | A brief | `ARC-11a` |
| A bound set of more than one machine | A set of one | `SEC-1` |
| An untyped scope at a vendor with no adapter | A typed adapter | `SEC-4` |

Every mode but the untyped vendor scope is on the list because its harm stays inside that
bound set, shows when it
happens, and cannot be multiplied by a model retrying on its own. The untyped vendor scope
passes those tests only in part: it can reach whatever the vendor account reaches, and an
account that pays by itself can spend without asking. Its harm stays on the operator's own
account rather than inside the set. `SEC-4` says the untyped vendor scope stands "under conditions no operator act sets
aside", and the operator's two
answers, journaled and restated as warnings, disclose that reach rather than bound it
(ADR-0038).
Every item `07-conformance.md`'s tiering rule makes BLOCKING is a **non-waivable rule**, which
no label, no answer and no operator act sets aside.

- **By its label, for one bound set.** The set is named machine by machine before contact. A
  mode accepted for one set says nothing about another — a machine's own history aside, below —
  and a machine added to a set later is added on a card that restates the set's modes (`SEC-1`).
- **Across sessions, restatement follows the machine and acceptance follows the act.** A mode
  is accepted by the session that does what it governs, before doing it. An installation with no
  artifact pin and a first contact from a jump host are the machine's history: every later set
  that includes the machine is shown them at binding and restates them, and accepts them again
  only for a reinstall, which is a new installation and a new first contact (`CHN-R6`). Each
  session that acts on a goal with no brief, approves an untyped vendor scope or binds more than
  one machine accepts that mode itself, on a card it already shows: a larger set at binding,
  before any channel access, naming the history modes its machines bring into it (`SEC-1`); no
  brief with its goal, before the model acts on it (`ARC-11a`); an untyped vendor scope on its
  card, before the first call through it (`ARC-15`). When that scope's local permission closes is
  `SEC-4`'s. A session that does none of these accepts none, and the same eligible session
  resumed after any surviving local interruption (`STA-23`, `STG-12`) accepts nothing again
  merely for that interruption. What an
  earlier session's mode left live — a vendor credential or minted token not yet revoked, a
  co-bound footprint — is restated with the history modes and never accepted again (`SEC-6`,
  `STA-10`).
- **Chosen before contact.** The operator chooses a mode from what the bundle or the vendor
  lacks — no pin for this distribution, no adapter for this vendor, no out-of-band route at
  this vendor, no brief for this software — or from what the set needs, more than one
  machine — before the first contact it governs: with any machine of the set for a mode
  accepted as the set is bound, with the added machine for one accepted as the set grows
  (`SEC-1`).
- **New reinstall acts.** Each newly approved unpinned reinstall MUST have its new card's
  explicit labelled accepting act for its named no-pin mode and bound set, durably before its
  reset/reinstall dispatch. One affirmative action MAY both approve
  the operation and accept; merely restating unused earlier acceptance is insufficient.
  Withdrawal alone does not establish expiry of a separate acceptance. An unused acceptance is
  not dispatched installation history. Applicable artifact pins remain `ARC-25`'s; actual
  history is retained under `STA-16`.
- **Never entered by failing.** A failed check halts. An artifact that does not match its pin,
  an introduction that never arrives, a host key that does not match: none of them continues
  in the weaker mode (`ARC-25`, `CHN-R5`, `SEC-11`).
- **Restated at every later irreversible act** on any machine of the set — placing an
  application secret (`ARC-43`), paying an invoice, a destroy or a reinstall, adding a machine
  among them — together with every other mode standing on the set, because acceptances do not
  compose silently.
  `SEC-14` says "it MUST be restated at every later irreversible act on any machine of the set".
  This restatement MAY be concise: a short label for each standing mode with its readable
  consequence visible on the card and its full explanation in expandable detail. All standing
  modes are shown together on the card.
- **Recorded and shown.** Each mode is journaled with the set and appears in the trust display
  for as long as it stands (`SEC-6`).

## Supplied by btc-policy, not by the harness

These bind wherever a tenant requires them and mean nothing otherwise, so under
[ADR-0016](./docs/adr/0016-the-harness-isolates-and-counts-tenants-set-thresholds.md) they
belong to that tenant and live with it.

**SEC-T1**, **SEC-T2**, **SEC-T3** and **SEC-T4** Moved to the btc-policy tenant profile,
[`docs/tenants/btc-policy/profile.md`](./docs/tenants/btc-policy/profile.md), slots
"Delivery declaration", "Machine set", "Independence bound" and "Secrets and parties"
(ADR-0030). The identifiers are kept so existing references resolve.

## SEC-CLAIM — the security claim, stated exactly

The harness and its tenants make **different** claims, and blurring them is how a single
machine ends up shipping under a vault's guarantee.

**What the harness claims.** No session reaches a machine outside its bound set **through
anything the harness controls** — each machine bound by provisioning it, by re-entry on a
maintained machine, or by the recovery ladder's escalation. A model's blast radius is:

- the machines its weights have touched — every machine of every set it was bound to — **plus**
- any credential authority standing approved for its session as an untyped scope, at that
  origin, which may itself reach machines the harness cannot see — a vendor's account under an
  untyped vendor scope included — **plus**
- any application secret placed on a machine it is bound to, which its root shell can read.

Those three are stated together because no one of them alone is the boundary. Every approved
scope appears in the trust display until revoked or rotated — closing an approval does not
un-trust a service that still holds the key. For a placed application secret's live listing and
its ends, see `ARC-43`. A placed
secret the operator reports revoked at its service (`ARC-43`) leaves the live listing for
history labelled operator-reported, on the operator's word rather than the service's. Every
acceptable weaker mode standing on a set is stated with them (`SEC-14`); for a machine first
contacted from a jump host that statement is that its identity is as good as two paths
agreeing once (`CHN-R6`).

**The claim covers the harness's own AI and nothing else that thinks.** An operator's
application that acts on its own (`ARC-1a`) is outside it, and its machine's delivery card says
so.

The trusted set is named rather than small, and the tier this product adds is fixed. What the
harness *removes* is the party that would otherwise choose the operator's vendor, model and
configuration while holding their credentials.

**What the harness does not claim, and cannot: that the model is honest.** With one machine
there is no threshold, so nothing absorbs a malicious model — a compromised one owns the
machine it just configured, and no mechanism here notices. The pentest is a competence check
by its own definition and a deterministic verifier reads what the machine chooses to tell it,
so neither closes this. Ad hoc use ships under the smaller claim rather than borrowing a
larger one.

**What btc-policy stacks on top:**

> **No single model provisioned enough members to reach the threshold.**

That claim needs a vault. It is conditional on the trust domains being genuinely distinct: if
several endpoints serve the same weights the operator has one model rather than five and it is
vacuous. What is enforced is that a configured model's footprint stays within the profile's
independence bound (`SEC-1`, `SEC-T5`), and it is the **configured** weights that are counted;
whether the proxy served the weights it was asked for is not observable, and that
residue is `TRU-E2`'s trust rather than a property this claim can check (`OPN-4`). Until a
served-model signal exists, this is a design goal rather than a demonstrated property.

**There is no verification layer and nothing in the product may imply one.** Every scheme
where a second model inspects a finished machine **from inside** hands that model a second
foothold — the scanner never does; it reads only the public surface. A deterministic verifier
reads whatever the machine chooses to tell it and cannot beat a hostile AI; it survives only
for drift detection and honest mistakes inside a single machine, run by that machine's own
session — or by the harness's own AI-free code over that same session's channel during setup,
which is a different runner rather than a different reach (`ARC-26`: anything needing the
channel belongs to the machine's own session; it is not post-harness machinery, which holds no
channel at all under `ARC-19a`).

**Honest mistakes ship silently.** On a first-time setup a misconfiguration is the likely
failure, not a hostile model, and no mechanism here catches one made the same way by
everybody. The threshold protects funds; it does not protect against uniform sloppiness.

An **action transcript** is a browser-side record of what one session actually did, captured
before transmission. It is **not** evidence about a machine, because no second model may
inspect it against that machine. A **provenance record** — the claim that a machine was
provisioned by a specific vendor, configured model and **requested** provider — it once claimed
the *set* of providers *observed* serving it, which has no source on the chosen aggregator — is durable, and in the first version a local claim rather than evidence.
