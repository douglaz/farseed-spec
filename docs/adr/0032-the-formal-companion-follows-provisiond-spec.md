# The formal companion follows provisiond-spec's formal layer, by reference

Selected clauses of this specification are carried as Lean definitions and theorems under
`tools/formal/`, on the decision provisiond-spec recorded as its ADR-0025 (accepted 2026-09-13)
and btc-policy-spec is adopting. Decided 2026-09-16, from `lean-01.md`'s review of the corpus at
`9c58b44`; not yet built (TASKS T30). This record names what is adopted, the two places this
corpus must deviate, and nothing else — the reasoning is provisiond-spec's and is cited rather
than restated, because a second explanation of one decision is how a second normative copy gets
written.

## What is adopted

- **Placement.** `tools/formal/`, inside this repository, under a `tools/` carve-out this
  repository did not previously have: specification only, plus the gates that check it. This
  amends ADR-0031's "never the harness code" by one clause — an executable statement of the
  specification is specification. A separate repository was rejected there for a reason that
  holds here: a check that guards a set has to live with it.
- **Authority is per clause.** A formalized clause's home is its Lean declaration tagged
  `@[req "STA-22b"]`. The Markdown requirement keeps its identifier, its MUST, its rationale and
  its retained traps, and renders the clause; until a rendering gate covers a clause the Markdown
  stays authoritative and the Lean is a checking interpretation.
- **The tags are the record.** `lake exe gate` emits the index of tagged declarations; the
  citations gate resolves backticked `TauWeb.*` names against it. No hand-kept map, no
  identifier family for theorems: a third copy was rejected there and is not opened here.
- **A theorem is never conformance.** No `CNF` identifier appears under `tools/formal/`, and
  the coverage gate counts nothing from it. `07-conformance.md`'s applicability table is
  unchanged.
- **Trust policy, enforced by the gate.** A tagged declaration may depend on `propext`,
  `Classical.choice` and `Quot.sound` and nothing else; `sorryAx` is refused transitively; the
  project declares no `axiom`; `native_decide` is refused outside an `Explore` namespace that may
  hold nothing tagged. No Mathlib until a commit names the theorem that cannot close without it.
- **Every guard a dated amendment added is a parameter**, with two theorems: the bad trace
  refused with the guard, admitted without it. This corpus's "*what this requirement used to
  say*" paragraphs are the inventory.
- **What is not Lean's to carry enters as a hypothesis, never an axiom.** A vendor's behaviour,
  the browser's storage semantics, the aggregator honouring a request.
- **The gate runs with the others, on every push**, under one Nix shell, with a negative control
  per check in CI. The textual gates are ported with it — identifiers, fixtures, obligations,
  coverage, citations — because the formal gate's index has no reader without them, and because
  this corpus has already paid twice for the drift those gates refuse (`00-overview.md`, "two
  renumberings").

## The two deviations

- **No *model*.** Bare *model* is the weights in this corpus and the whole security argument
  rides on it, so the artifact is the **formal companion** and its lifecycle definitions carry
  no *model* in their names. provisiond-spec's *witness*, *assumption*, *property*, *theorem*,
  *decided* and *specification gate* are taken verbatim (`CONTEXT.md`).
- **No marked regions yet.** provisiond-spec's rendering gate keeps a table or worked example in
  a requirement equal to what its declaration emits. This corpus has no formalized table to
  render on the day of this decision; the gate is ported when the first one exists, and until
  then every formalized clause is under the transitional rule above. **The gate
  (`tools/check_regions.py`) landed 2026-09-20 with the tables that triggered it**:
  `ARC-39`'s field table in `delivery-declaration-v1.md` and `STA-22a`'s role table in
  `credential-format-v1.md`, each a `match` region, since both carry prose and the first carries
  conformance citations the companion may never emit. Inside a marked region the declaration is
  authoritative and the Markdown renders it; every other formalized clause stays under the
  transitional rule. **One adaptation**: provisiond refuses a region outside the requirement its
  declaration is tagged with, and here the normative companion carries the table while the
  requirement points at it, so a region may also sit in a document that requirement's body
  links. The test is directional and read from the Markdown, so it opens no second map.

## The inventory, in order

Decided 2026-09-16 with the rest. Built in the order that lets each module be true when it
lands, and the first modules carry the review's own findings as witnesses, as provisiond-spec's
first milestone did.

| # | Module | Clauses | The trap each retains as a negative witness |
|---|---|---|---|
| 1 | Allocation | `STA-22`, `STA-22a`, `STA-22b`, the index rules of `credential-format-v1.md` | One index on two machines (`STA-22`'s own trap); a seed restored from a stale sheet allocating anyway (the guard `STA-22b` gained 2026-09-09, as a parameter with the refused-and-admitted pair); a failed create freeing its index |
| 2 | Declaration presence and meaning | `ARC-39`, `delivery-declaration-v1.md` | An empty inbound list read as "nothing to check" (fixed 2026-09-16). The field table as a total function, totality decided; the first candidate for a marked region |
| 3 | Relay admission (the rules are [paid-tcp-relay][relay-source]'s since 2026-09-24; the module ports with T30) | `CHN-15`, `CHN-16`, `CHN-16a`, `relay-protocol-v1.md` | "No dial before OK" as one invariant instead of two (fixed 2026-09-16); a hostname re-entering the dialer after validation |
| 4 | Dispatch and the unresolved barrier | `STA-3`, `STA-4`, `STA-7`, `STA-8`, `STA-24`, `SEC-12`, `STA-20b`, `STG-4`'s confirmation predicates | A lost response to a destructive Robot call followed by the same action under a new call id (the resource key as the parameter: approved entry refuses, call id admits); a second allocation index for the same approved entry; a planned reset offered after a failed journal append; a `boot_id` change read as success; a resolution observed but its append failed, with dispatch resuming; a disposition read as unrestricted dispatch |
| 5 | Host-pin lifecycle | `SEC-11`, `CHN-R1`, `ARC-43` | A rescue pin reused across boots; an installed pin taken from model text; a connection before `/rescue/last` fills |
| later | Attest single-use across restart; exposure reach per domain; handoff reach | `CHN-5`, `STA-10`–`STA-13`, `ARC-19a` | Cloud-route and btc-policy work; nothing in the first stage exercises them |

Module 4 waited on the barrier's level, written as `STA-24` on 2026-09-16 after a two-reader
panel (`docs/review/2026-09-16-barrier-panel.md`); building the fence before that decision
would have proved a false requirement. Nothing in the inventory gates first-stage
construction or completion: the companion is a specification gate, and `07-conformance.md`'s
applicability table does not change.

## How the implementation is compared

Decided 2026-09-16 after a second two-reader panel
(`docs/review/2026-09-16-companion-comparison-panel.md`). The companion's lifecycle definitions
compute the outcomes the specification permits for a sequence of events and faults, so that
tau-web-rust can be compared against them in a test. The comparison is a test and nothing
stronger; the companion proves nothing about a running implementation.

- **The companion emits a witness file per module; the implementation compares against it.**
  `lake exe witnesses` writes each module's tagged witnesses and the bounded enumeration its
  decided properties close over, as JSON, committed under `docs/design/` beside
  `credential-vectors-v1.json` — the pattern this corpus already has. A specification gate
  refuses a committed file that differs from the emission, on provisiond's render-and-regions
  pattern. The implementation reads the files from its pinned `spec/` tree the way it runs
  `spec-checks/`; **no Lean enters its toolchain**, and the files are checks, never inputs the
  build compiles in (ADR-0031).
- **What a witness file carries.** A schema version; the module; the **bound**, rendered from
  the one declaration the decided theorem and the emitter share; and per trace: the `TauWeb.*`
  declarations it came from, resolvable against the `lake exe gate` index; the guard parameters
  as assumptions, name and value; events in, from a closed vocabulary with provenance — operator
  act, model request, adapter observation, storage outcome of an append, lost response, crash,
  replay, import or restore, session succession, disposition — where a lost response and a
  crash are driver instructions and the harness sees only absence; and the expected outcome
  **at each step**, not only at the end: dispatch accepted or refused, the `STA-7`
  classification after a replay, and a projection of harness knowledge in the requirements'
  own vocabulary, never the companion's state layout. Requests carry what a model would send;
  the file never supplies an already-correct resource key, so the request-to-entry mapping is
  what gets compared. Each refused-and-admitted pair appears whole, marked: the comparison
  expects the production core to match the refused trace and to **differ** from the admitted
  one, which is the negative control.
- **What it never carries.** A `CNF` identifier (the rule above, path-independent: the emitter
  lives under `tools/formal/` and its output is still the companion's); a claim about external
  state; a timer value; wire bytes or key material; a mapping to implementation modules.
- **Evidence.** A conformance item may cite a witness file as an input to its test, as `CNF-83`
  cites the credential vectors; a witness file never cites a conformance item. A pass is
  evidence about harness knowledge only — never about external state, never about whether an
  effect ran before its append returned, never about concurrency — and the test record names
  the file, its bound and the implementation revision. The files are an **additional** evidence
  source a conformance item may cite, never the only one it accepts: otherwise module 1 would
  gate the first live rehearsal through `07-conformance.md`'s fixture paragraph, which the
  inventory section above says it does not.
- **Independence** is two implementations of one Markdown that share no code: the companion
  in Lean, the core in Rust. It holds only while the core is written from the requirement text
  and never from the Lean source or the file; a core edited until the file passes has
  collapsed the comparison into self-agreement. The theorem is what makes agreement on the
  sample more than two programs agreeing on a misreading; it does not protect a wrong
  statement, which is what the panels are for.
- **Drift, stated.** A stale pin stays green and means "conformant to spec commit X", a release
  fact rather than a warning. A Markdown change with an unchanged companion stays green until
  the rendering gate covers that clause, under the transitional rule above.

**Considered and not taken.** The implementation's CI running Lean on generated sequences:
exact and live, but nothing above the ceiling that the comparison is a test, at the price of
Lean and Lake in every implementation build and a toolchain crossing a boundary no record asks
for. A scheduled live differential run beside the files: added when someone will read it, since
a green job nobody reads is the check `CNF-3` exists to catch. A random generator with a pinned
seed: a second generator beside the one the decided properties already use, which is the second
copy provisiond deleted. **Proving selected Rust against the companion** through Aeneas
(`lean-01.md` §5, level 3): not adopted and not tracked, a later option once pure Rust modules
exist and stabilise; an open question needs a closure criterion and "when it seems worth it" is
not one.

### Confinement — what these checks do not cover

The [confinement checks](../design/witness-file-v1.md#confinement-schema-2) start with
supplied bytes, authority and classified lines. They leave credential enumeration, field
selection, binding exclusivity and enforcement through per-machine credentials unchecked.
Preserving approvals does not establish that the interface distinguishes operation from
scope approval. A processed End fences ordinary release. Durable End, replay and cleanup
debt are outside that result. The spend bound assumes issuer enforcement and covers only
recorded charges. A successful classified edit establishes neither SSH login, nor what
survives a write or readback failure, nor what the operator is told.

Renewal admission uses supplied observations for the first seal, established expiry,
unchanged terms, and holds. Current clock validity for the new mint, pre-transmission
rechecks, and withholding ordinary work until the renewed key is usable require separate checks.

Product conformance needs separate evidence. L7b covers the Kani checks, shared redaction
vectors and comparison of recorded journal traces against the release and accounting oracle.

## Consequences

`CONTEXT.md` gains the vocabulary, and **witness file**, **bound** and **companion comparison**.
TASKS T30 ports `tools/`, `flake.nix`, `AGENTS.md` and `ci.yml` from provisiond-spec and writes
this repository's withdrawn-identifier table for what the identifier gate finds; T31 lands
module 1 with its witness file and the emission gate. ADR-0031's "How the boundary works" gains
the witness files and the two settlements above.

*Amended 2026-10-06:* the first stage is now first contacted by attest (`STG-21`), so it
exercises attest single-use (`CHN-5`, `CNF-18`). The "later" row's "nothing in the first stage
exercises them" is history for that clause; whether the companion carries it is unchanged.

*Amended 2026-10-09 (historical stage-1 status):* the preceding stage-1 applicability claim
was reversed. At that date the live published-key probe still gated a route; LNVPS accepts no buyer
boot configuration (`docs/findings/2026-10-08-lnvps-research.md` §1), so stage 1 cannot use
attest. The inventory's "later" row again describes stage-1 applicability for attest
single-use. Its formal work and the real-first-boot finding
(`docs/findings/2026-10-09-attest-first-boot.md`) stand for an applicable vendor; neither is
a stage-1 acceptance result. The 2026-10-06 text remains as decision history.

*Amended 2026-10-11:* The phase-B finding supports the installed-system retrieve route
`CHN-R7`; module 5 now carries its source, freshness, reinstall and key-membership cases.
The attest work above remains applicable to other vendors, and neither companion result is
integrated harness evidence.

*Amended 2026-10-13:* `STA-24` gained its disposition rule (ADR-0044), and module 4 carries it.
The inventory row's last trap, "a disposition read as unrestricted dispatch", is now one of
several: a disposition's reach taken from the resource, applied to every dispatch or read from
the calls still unresolved; its restriction ended at any later intent or at a reinstall's first
operation; a destructive continuation that leaves the model's commands running; any reset taken
for the reinstall; and a disposition matched to a call by call id alone. Each is a parameter
with its pair. The module's witness file is schema 2.

*Amended 2026-10-16:* Dispatch adds the session-destroy refusal pair and the per-installation
reset-offer pairs for predecessor prerequisites and changed keys; pins adds the post-reinstall
ready-to-reset freshness pairs for earlier pins and observations. Dispatch's shared trace
enumeration filters repeated request call ids, checked again by its bounded property; intent
projection is positional. The witness schemas become dispatch 3 and pins 5.

*Amended 2026-10-16:* The generated-seed ceremony gate is the parameter whose pair is
`TauWeb.Allocation.backup_missing_refused` and `TauWeb.Allocation.backup_missing_admitted`.

*Amended 2026-10-17:* Dispatch adds the approved-reinstall boundary and failed-prerequisite
withholding guards, then the approval-bound activation, earlier-installation offer comparison
and reinstall-withdrawal guards. Their refused-and-admitted pairs retain each trap. A withdrawal
record and event carry the approval's separate change of mind. The dispatch schema becomes 4
and then 5; the bounded alphabet and bound are unchanged.

*Amended 2026-10-18:* Module 4 gains `STA-20`'s command-hold guard and refused/admitted pair,
and `ARC-43`'s `deliveryReboot` kind and boot-change settlement arm with its own guard and pair.
Its alphabet gains a second fresh exec command; the restated bounded property checks at most
one unresolved box-plane command per resource over that exec alphabet. The named
`TauWeb.Dispatch.command_holds_delivery_reboot` / `TauWeb.Dispatch.delivery_reboot_without_hold`
pair covers reboot outside the enumeration. Dispatch schema 6 adds the operation, collection,
guards and reboot-result projection. ADR-0048 records the decision; the wait, collection
procedure, stopping, held result and pending-delivery-check hold remain prose.

*Amended 2026-10-19:* Module 4 widens `TauWeb.Dispatch.stops` to `deliveryReboot`, with
`TauWeb.Dispatch.destructive_choice_stops_delivery_reboot` /
`TauWeb.Dispatch.delivery_reboot_dispatched_without_destructive_stop` under `destructiveStops`.
`TauWeb.Dispatch.command_bars_activation_and_reset` pins an unresolved command barring activation
and reset (ADR-0050). Dispatch schema 6 is unchanged and regenerated.

[relay-source]: https://github.com/douglaz/paid-tcp-relay/tree/a32fe8de0a9a972d161221ea606fcee1ba0f3c97

The 2026-10-26 LNVPS amendment adds explicit exact-call receipt provenance and correlation
under `STA-24`, with the operation mapping rendered beside its rule. Dispatch schema 7 carries
approved receipt bindings, received results and retained receipt records. The former read-only
cloud theorem becomes the read-observation provenance theorem, alongside the receipt-correlation
theorem. Robot read confirmation, arbitrary-output refusal and durable-before-apply remain.

*Amended 2026-11-02:* the processed-authority checking interpretation composes ordinary
requests with module 4 without changing Dispatch schema 8. Its separate authority schema 2,
including its explicit provenance extension, is defined in
[witness-file-v1](../design/witness-file-v1.md#authority-schema-2). These are symbolic checking
inputs; no browser observation, implementation comparison or behavior amendment is recorded.

*Amended 2026-11-03:* Allocation schema 3 carries local unsent terminalization and its durable
append and sender fence; Dispatch schema 9 carries per-request deletion contact and pending
connection cleanup; Authority schema 3 embeds that Dispatch projection. The witness provenance
vocabulary is explicitly extended with **local writer decision**. Its event shapes and assumption
boundaries are in [Allocation schema 3](../design/witness-file-v1.md#allocation-schema-3) and
[Dispatch schema 9](../design/witness-file-v1.md#dispatch-schema-9). Rules remain in `STA-22b`,
`STA-20`, `STA-24` and `CHN-2`; this record adds no capability or implementation evidence.

*Amended 2026-11-04:* "on every push" now means every push to `main` and every push to a pull
request's branch. `.github/workflows/ci.yml` limits its `push` trigger to `main`, because a pull
request's branch already runs the gates through its `pull_request` trigger and the second run on
the same commit checked nothing new. A branch with no pull request runs them through
`workflow_dispatch`. GitHub starts no `pull_request` run while a pull request has merge
conflicts, so a push to a conflicted branch gets no automatic run. Such a pull request cannot
merge, and the push that resolves the conflict starts the run on the tip that will merge;
`workflow_dispatch` gates the branch before then. The gates, their order and their negative
controls are unchanged.

*Amended 2026-11-10 (owner-directed):* the processed-authority interpretation refuses to record
a sealed paid-key terminal while the store is locked. The owner picked "Refuse while locked"
after a two-round review panel left the guard at three of five readers. Before this, a locked
paused actor could take `sealTerminal` and keep its key at the next resume; every existing
trace sealed unlocked. The guard is the `sealUnlocked` parameter, mirroring `ceremonyUnlocked`,
with the refused/admitted pair `TauWeb.Authority.locked_seal_refused` and
`TauWeb.Authority.locked_seal_without_check`, the progress trace
`TauWeb.Authority.unlocked_seal_progress` (the same seal after unlock and before resume), a
predicate-deleting mutation control and authority schema 5 in a new witness file
([Authority schema 5](../design/witness-file-v1.md#authority-schema-5)). It is model only: no
normative rule changes, only pointers to the new witness file name. No existing theorem, result
or witness pair changes; every existing trace keeps its events and steps, with `sealUnlocked`
true.
The witness file states the input convention for a terminal append begun before Lock; it makes
no storage-ordering claim.
