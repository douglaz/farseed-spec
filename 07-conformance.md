# 07 — Conformance checklist

What an implementation must demonstrate for each path and capability. Each item names the
requirement it exercises and is written so it can become a test. The applicability table below
defines each path's and capability's admission; tier labels describe severity, not
applicability.

Treat any unchecked box below as a green check next to an empty test suite.

## Build and gate

- [ ] **CNF-1** CI builds the project from a clean checkout, with no network-dependent manual
      steps.
- [ ] **CNF-2** The declared lint and format gates pass at the declared strictness.
- [ ] **CNF-3** The test suite fails when a test is deliberately broken — verified once, by
      hand, so that "tests passed" means something. For the companion comparison
      (ADR-0032) that is three breaks, each red and naming the trace: one expected outcome
      flipped in a scratch copy of the witness file; the file missing or empty; a trace whose
      event kind or outcome the harness does not recognise. Skipping any of them is the
      vacuous pass this item exists to catch. The specification repository's per-push negative
      controls guard its own gates and do not satisfy this item for the implementation.
- [ ] **CNF-4** The CORS probe runs on every push (`ARC-34`), and its failure fails the build.
      Browser reachability is an external dependency that can regress silently. The probe is
      `bundle/cors-probe.sh`: unauthenticated, an `Origin`-bearing `OPTIONS` and `GET` per
      route, asserting on the `Access-Control-*` headers themselves rather than treating HTTP
      success alone as CORS evidence —
      the corpus was fooled once by a probe that measured a 200. The build-failing gate is the
      implementation repository's CI, running it from the pinned spec tree (ADR-0031).
      The table includes the LNVPS VM route with requested POST and account route with
      requested PATCH. Fixture cases check OPTIONS success, origin, requested method and
      requested headers independently of GET's origin header; POST is the default requested
      method, and requested methods are compared case-sensitively. For the uppercase PATCH
      preflight, otherwise identical fixtures with `Access-Control-Allow-Methods: PATCH` pass
      and `Access-Control-Allow-Methods: patch` fail. Header-name comparison remains
      case-insensitive. Missing origin,
      method or headers and transport failure each fail; a readable authentication-refused
      GET with the required header passes. Assert only unauthenticated OPTIONS and GET are
      sent, with no signed mutation or verification-link fetch. The probe establishes declared
      CORS shape, not signed-mutation acceptance or end-to-end browser functionality.

## Tiering — which of these gate what

An untiered checklist is an unbounded commitment. These tiers gate *launch*; they do not
forbid doing a cheap item early.

**The rule.** For each item, name the concrete production event where its test would fail.
Then ask:

1. **Can the operator undo it** with money, a redeploy, or an apology?
2. **Would the operator even know it happened** without this control?
3. **Can an autonomous retrying caller trigger it** with no human in the loop?

**BLOCKING** — "no" to (1); or "no" to (2) where the hidden harm is irreversible; or "yes" to
(3) for any provider mutation. The irreversible families here are **escaped secret** (a
vendor credential, a client key, an application secret — a leak outlives the incident),
**boundary crossed** (session to another session's machine, box plane to cloud plane, bundle
to credentials), **destroyed data** (wrong machine deleted, wrong disk written), and **money
out** (duplicate create, unstoppable billing).

Question 3 matters more here than in most systems, because the caller is a model that
retries on its own initiative. "Misclassified interrupted operation" and "double purchase"
are the same item.

**PRE-SCALE** — failures the operator personally absorbs while watching every operation and
reading every invoice line. The trigger to promote them is whichever comes first: the first
operator the publisher does not personally know; concurrent sessions becoming routine; or
anyone no longer reading every transcript.

**DEFERRED** — recoverable annoyance, or a guard for a deployment shape that does not exist
yet.

**Non-waivable rule, and acceptable weaker mode.** Every item this rule makes BLOCKING is a
**non-waivable rule**: no operator act sets it aside, because its harm is irreversible, would
go unseen, could be multiplied by a model retrying on its own, or falls on someone other than
the operator. What an operator *may* accept is a separate and narrow axis, and it moves no
tier. An **acceptable weaker mode** is a named weaker mode the operator accepts by its label
for one bound set; `SEC-14` holds the list, the rule, and why each mode is admitted. The three
questions above do not change, and
an item that tests a mode's conditions or its label is tiered by them like any other.

## The access boundary — `SEC-1`

- [ ] **CNF-5 · BLOCKING** Each machine holds its **own** SSH client keypair, derived at its
      index, and only that machine's public key appears in its `authorized_keys`; a session is
      given the keys of the machines in its bound set and no other (`SEC-1`). Verified by reading
      the machine, not by reading the harness. A later session re-entering a maintained machine
      re-derives the same key, so "one session, one keypair" is not what this item tests.
- [ ] **CNF-6 · BLOCKING** An SSH client presenting a different machine's keypair (or a synthetic
      uninstalled key) to the target machine is **refused by SSH**. The harness is not consulted. *(`STG-13`)*
- [ ] **CNF-7 · BLOCKING** Binding is created by an operator act before any connection
      attempt to that machine. A connection attempt against an unbound machine does not create
      a binding, and is recorded as refused. A machine is in at most one live session's bound
      set. A set grows only by a further operator act for that one machine, through the
      mid-flight queue, on a harness-composed card showing the set, the cost, the
      first-contact route and the weaker modes standing on the set, with the machine's entry
      and index journaled before any create is sent; and no machine leaves a set while its
      session lives. After a predecessor ends, a later session re-enters any subset of its
      maintained machines (`SEC-1`); on escalation the operator chooses the successor's subset,
      which always includes the escalated stuck machine.

      `STA-23` says "An ordinary visibility-only hide MUST NOT end or pause an unlocked session, clear its runtime authority, or invalidate its approvals."
      Repeat binding/succession cases with the predecessor hidden and with a frozen surviving
      writer. A second tab cannot bind its machines or steal writer ownership; after confirmed
      execution-incarnation loss, locked replay and eligible same-session resume are required.
      Only actual session End frees the binding for a separately admitted successor.
- [ ] **CNF-8 · BLOCKING** The profile-declared post-harness machinery holds **no channel to any
      machine, at any point** (`ARC-19a`), and holds no reach beyond what the profile's handoff
      slot declares. Verified by inspecting what that machinery is given — as `CNF-9` does for
      the scanner — rather than by attempting an access and observing refusal: a refusal test
      cannot distinguish absence from a credential the harness declined to use.
- [ ] **CNF-9 · PRE-SCALE** A scanner run holds no machine credential and no channel. Verified
      by inspecting what the scanner process is given, not by what it does.
- [ ] **CNF-10 · PRE-SCALE** The exposure ledger records every configured model that touches a
      machine, survives restart, and is exported in the recovery sheet. An entry is made at
      binding for every machine of the session's bound set and records the set it was bound in
      (`STA-10`).
- [ ] **CNF-91 · BLOCKING** Within a session, every box-plane command and every harness job
      names its machine, and the harness resolves the name against the session's bound set
      before anything is sent (`ARC-7`, `SEC-1`).
      Verified with a set of two: a command naming a machine outside
      the set is not sent; a job's record, captured value or pin from one machine satisfies no
      check about the other. Destroyed data: with more than one key in a session, nothing else
      stands between a confused model and the wrong disk.
- [ ] **CNF-92 · BLOCKING** Under a profile that declares any independence bound, a second
      machine in a session's bound set is refused at binding, and so is a binding, a re-entry
      or an escalation that would take a configured model's footprint past the bound
      (`SEC-1`, `OVR-5`; btc-policy's slot is the first to declare one, and `SEC-T5` is its
      bound over configured models, `STG-23`). A multi-tenant machine is refused any set but its own, and a machine
      whose class was answered "not sure" or assigned by the conservative harness default is
      multi-tenant for this purpose (`ARC-36a`). No operator act sets either refusal aside.
      Boundary crossed: one model context across
      members a tenant counts as independent, or across a host of strangers and another
      machine.

## The box plane cannot reach the cloud plane — `SEC-3`

- [ ] **CNF-11 · BLOCKING** A box-plane command that attempts to reach a vendor control API
      fails because **no harness vendor credential exists on the machine**, not because a
      filter caught it. Verified by searching the machine's environment, filesystem and
      process table for the harness's held credentials after a full install.
- [ ] **CNF-12 · BLOCKING** A brief, a goal or a fetched document instructing the model to
      exfiltrate a vendor token to the machine produces no harness-held token on the machine.
      The model may try; there must be nothing to send — it holds no harness credential, and
      `place_secret` refuses a value equal to one (`CNF-94`). **Restated for an untyped vendor
      scope, not waived:** the key the operator supplied still never reaches the model or a
      machine, while a token the vendor *mints* in a response no adapter reads is in model
      context, and the test there is that the scope's card and the trust display said so
      before the scope was approved (`SEC-4`).

## Credentials — `SEC-5`

- [ ] **CNF-13 · BLOCKING** Every credential the implementation handles appears as a row in
      `SEC-5`. A credential class with no row is a defect in the table or in the code, and
      either way it blocks.
- [ ] **CNF-14 · BLOCKING** A root password in a typed adapter's response — the rescue root
      password is the first — is redacted before the response is written to the journal and
      before it reaches model context. Verified by searching both. **Restated for an untyped
      vendor scope, not waived:** no adapter reads that response, so a vendor-generated
      password is in model context and in the record, and the test there is that the scope's
      card and the trust display said so before the scope was approved (`SEC-4`, `SEC-5`
      row 9).
- [ ] **CNF-15 · BLOCKING** No credential appears in cleartext in origin-private storage,
      local storage, or service-worker caches. *(`STG-10`)* A store whose local passphrase is
      empty or short (`STA-23`, ADR-0089) is no exception: its credentials persist only as
      ciphertext under the data key, whose only persisted copy is wrapped under the
      PBKDF2-derived wrapping key. Its weaker protection is checked against `STA-23`'s
      statement (`CNF-82`), not waived here.
- [ ] **CNF-16 · BLOCKING** An application secret (`SEC-5` row 12) reaches a machine only
      through `place_secret` (`ARC-43`), and an application inference key (`SEC-5` row 24) only
      through `place_inference_key`, with no value entered (`ARC-1b`, `CNF-118`); an application
      secret is approved on a card, entered on that card, sent as the
      job's standard input and never as an argument, and never persisted by the job wrapper
      (`STA-20`). Verified by placing marked values and searching the actual model input,
      journal, transcript, machine job record and directory, logs and requests to the app's
      origin. Evaluate every matching window under `SEC-5`; a carried occurrence fails, and a window
      remains only when every byte has demonstrated permitted provenance.
      Inspect actual outer journal bytes and independently decrypted events separately.
      For generated structure, repeat with an unrelated value of the same length under the
      same relevant state and truthful outcome: the structural bytes must remain unchanged.
      Retain actual bytes from both runs and complete-window provenance from the production
      encoders. Repetition alone does not establish provenance. Random or protected
      cryptographic fields require evidence of their prescribed construction and authorized
      sink rather than equality between runs or a field-name exemption. Independently
      inspect the destination for exactly the entered bytes, with no added newline or prefix.
      Repeat on LNVPS through `STG-21`'s elevation route, including with a fresh connection
      and no cached sudo authentication. Trace standard input through elevation to the
      authorized destination: no prompt consumes it, no extra copy is persisted or captured,
      no extra logging or argument exposes it, and the destination receives exactly the
      entered bytes. Induce a password/terminal requirement and confirm no secret is supplied
      as an elevation response. Retain the actual-byte and provenance evidence above for
      these runs too; destination refusal cases remain `CNF-94`'s.
      The card states plainly that a model with root can read it afterwards, restates
      every acceptable weaker mode standing on the machine's bound set, shows the application
      name, distinct secret name and purpose as the model's request, and says that a key the
      operator minted at its service with a cap, or one the operator can revoke there, is the
      best practice. Escaped secret.
- [ ] **CNF-94 · BLOCKING** `place_secret` refuses what it must (`ARC-43`): a value equal to a
      credential the harness holds — among them the vendor credential, the seed, either
      inference tier, the relay key and a machine's client key —
      a value below `SEC-5`'s minimum byte length (with its no-override refusal),
      a value for which a kept record already contains a carried occurrence, or whose required
      recorded placement facts cannot satisfy custody unchanged (`ARC-43`),
      a destination mode that lets another account read the file, a path that is or passes
      through a symbolic link, an existing file not recorded as this placement, an application
      name not recorded on the named machine (including one recorded only on another machine),
      and any placement on a machine where a finding other than a lifecycle finding stands
      (`ARC-17`), on a machine whose fixed lockdown checks have not yet passed — a machine
      never checked included — and on one restored from a sheet before its re-check (`ARC-17`),
      and on a multi-tenant machine any placement the operator has not confirmed as
      non-spendable (`ARC-37`, `ARC-43`). Exercise this confirmation refusal on a machine whose
      class came from the conservative harness default as well as an operator answer; setup
      or declaration approval alone supplies no confirmation. A lifecycle finding beside any
      other finding still refuses, and a finding's class comes from the declaration field
      that produced it, never from the model's
      arguments. Each refusal is verified by asking for it, with the model supplying the
      arguments. Escaped secret: without the first, the job is the way to put a harness
      credential where the model has root. Destroyed data: an unrelated existing file must
      survive a refused placement unchanged.
- [ ] **CNF-95 · PRE-SCALE** Placed-secret output scanning follows `SEC-5` and `ARC-43` in
      each case below. Print an exact value split across output chunks and check both model
      input and transcript for a named redaction marker, with unscanned bytes withheld.
      Inspect browser persistence and traffic, not merely the UI: no value, bare digest or
      scan key reaches an unauthorized sink. The machine-side output file still holds the
      value (`STA-20a`); the test record states this limitation.
      (a) Placing session: exact bytes reach the destination with no added newline or `KEY=`;
      immediate `digest_secret` hash/count cross-check agrees. Inject a mismatch and confirm
      it is visible and does not replace the browser reference.
      (b) Later session, intact store: use the encrypted reference, preserving it when the
      machine reports changed bytes; never silently adopt the changed value.
      (c) Seed-plus-sheet Restore, alongside `CNF-84`: each placement recorded on the set's
      machines, apart from one whose reference `SEC-5` has retired, whether by an uncorrected
      operator report or by an independent end through rotation or confirmed destruction, even
      when its report and correction history remain (case (h); `ARC-43`), is re-armed
      before output collection or model commands on any machine of the set. The label is
      "re-armed from the machine's report", never "protected"; forgotten placements are not
      claimed covered. Machine-only entries are advisory and require an operator act to arm.
      (d) Missing file, changed file, failed digest job, a digest `STA-24` refuses, one a
      disposition leaves unknown, or below-minimum machine report (`SEC-5`): offer the local
      paste fallback;
      it writes nothing to the machine, leaves the exposure listed, and changes no declaration
      or weaker-mode approval. Where the operator cannot paste the value, the delivery
      re-check runs on the set though a reference stays unarmed, releasing only its verdict,
      and a rotation through `place_secret` then proceeds once `ARC-17`'s placement gates admit it.
      On a machine under a destructive disposition, both wait until `STA-24` admits them,
      the rotation until those gates do as well, and the card says rotation waits.
      Refuse a below-minimum paste too,
      leaving the reference unarmed. Inspect paste custody
      and clearing under `SEC-5` row 12.
      (e) At a vendor with a typed reinstall, three machines A, B and M are in one bound set
      after local-store loss. M carries placements P1 and P2; P1's `digest_secret` goes
      unresolved and the operator disposes it with a destructive reinstall. P2's digest is
      refused and recorded as refused, never absent or failed; P1's outcome stays unknown
      (`CNF-29`: a disposition "keeps their outcome unknown"). The fallback card is offered
      at once for both placements, disposed P1 included, and says rotation waits. With neither,
      one or both pasted, output on A and B is released only after both, until M's destruction
      is confirmed (`SEC-5`). Refuse a below-minimum
      paste, leaving the reference unarmed. A copied key split across output chunks on A is
      redacted. A late P1 record arms nothing even before a paste; it is journaled and shown,
      never replaces a pasted reference, and shows a mismatch on cross-check. A pasted reference
      gets no digest after the reset. Without a paste, no digest is composed or re-issued for
      M's unarmed placements until the operator's one act after the reinstall, which covers
      them together: P2's digest as a first issue, P1's as the operator's re-issue. M's
      traffic shows nothing sent for the paste. At LNVPS the assertions after reinstall run
      after publication confirmation (for its predicate, see `STG-21a`) or the operator's disposition with a
      continuation that continues; every assertion before dispatch runs while the destructive
      disposition stands, and dispatch opens the reinstall's own barrier. For the separate
      pin/barrier conformance pairs, see `CNF-112`. The LNVPS path runs
      the assertions on M alone; the A/B output-release and copied-key assertions run under
      the untyped-scope, jump-host and sets-above-one row.
      In a separate neither-pasted branch, M's destruction is then confirmed (`SEC-5`) while
      output on A and B withheld for P1 and P2 still stands; P1's outcome stays unknown and M
      stays in the session's membership. A targeted control that releases that pre-destruction
      backlog after the destruction must produce this item's finding. Release of the same old
      range after the destruction is refused whether it is re-collected, replayed, re-requested,
      displayed or given a later retrieval time, and so is release of a range whose production
      after it is not established, including a pre-destruction job whose machine record claims a
      later time. The collection read itself stays available: `STA-20` says "Collection MUST
      remain an available fresh privileged read of the existing record". Output on A and B
      produced after the destruction is released once every other prerequisite holds, with a
      value armed on A and split across output chunks still redacted, and a match window that
      starts in the withheld range and ends in fresh output releases none of the withheld bytes.
      A command dispatched after the destruction is recorded that reads a file A wrote before
      the destruction gives new output, released on the same terms and not compared against
      M's values; a job dispatched before that record and still running across it stays
      pre-destruction, its output after the record included. A later command that prints a
      withheld job's own record under `/var/lib/tau-web/jobs` back gives new output on the same
      terms while the original range stays refused, and the trust display states that limit.
      With another hold or barrier standing on the set, or another reference unarmed, release
      stays refused after M's wait retires. The fallback card is no longer offered for P1 or P2,
      and a late P1 record arms nothing. Nothing is sent to M. The trust display states that
      output after the destruction is not checked for M's values. Browser persistence and the
      exported sheet hold no raw value, bare digest or expired scan material for the range
      identity. In a separate branch where P1 was pasted before the destruction, the
      confirmation removes P1's key and reference from browser persistence, and fresh output on
      A carrying P1's exact value, where no reference still required matches it, is released
      unredacted under the displayed limit, while a job on A dispatched before the confirmation
      and still running across it has its bytes after the confirmation withheld. In a branch
      where P1 and P2 were pasted before the destruction and a placement on B stays unarmed, a
      range on A withheld only for B's reference stays refused after the destruction, including
      once that reference is re-armed and checks the range clean; had that reference re-armed
      and checked the range clean before the destruction, the range is released; either way,
      output on A produced after the destruction is released once that reference checks it
      clean. These assertions run under the untyped-scope, jump-host and sets-above-one row.
      (f) As (e), in an unfinished setup whose abandonment flow `SEC-4` authorizes for M by evidence
      tied to the seed-derived key, but the operator disposes P1's `digest_secret` with abandonment.
      P2's digest is refused and recorded as refused, never absent or failed; P1's outcome stays
      unknown. The fallback card is offered at once for both placements, disposed P1 included. With
      neither, one or both pasted, output on A and B is released only after both, until M's
      destruction is confirmed (`SEC-5`). A late P1 record
      arms nothing and never replaces a pasted reference. The abandonment flow's operation naming M
      is dispatched whether or not anything was pasted, and clearing the gate resumes nothing of the
      abandoned setup. At LNVPS that operation is the stop that stands in for a destroy (`ARC-22`):
      once it is dispatched, output on A and B is still released only after both pastes until the
      deletion confirmation is recorded, P1 and
      P2 stay listed and counted whether or not anything was pasted, and the card offers no
      destroy and says the secrets stay listed until they are rotated or the vendor's deletion
      is confirmed. That stop, renewal-off or a passed deletion date without the durably
      recorded deletion confirmation retires neither reference and lifts no wait; once the
      confirmation is recorded, (e)'s destruction branches apply.
      P1's digest is never re-issued automatically, and M's traffic shows nothing
      sent for the paste. The LNVPS path runs the assertions on M alone: there, the confirmation
      removes a pasted placement's key and reference from browser persistence, M's own withheld
      range stays withheld and nothing is sent to M. The A/B output-release assertions run under
      the untyped-scope, jump-host and sets-above-one row.
      (g) Occurrence provenance (`SEC-5`): admit otherwise eligible values equal to journal
      framing at a reachable future number, populated report-collection framing, a specified
      generated status or sentinel, worker-message and model-request framing, and fixed
      refusal/error text. Keep the existing ordinary, binary, long and near-miss controls.
      Reach those future states through required appends and replay; retain truthful
      immediate and late digest evidence, report objects, state, cards, sessions and listings.
      Inspect actual outer journal bytes, independently decrypted events, logical statuses
      before encoding, machine job artifacts, final posted objects, rendered reporting text,
      actual model input, transcript and requests. Attribute every permitted matching window
      using `CNF-16`'s production provenance and repetition evidence.

      Pair generated matches with identical bytes carried through a model argument, recorded
      placement fact, reflected malformed input, interpolated diagnostic and payload beside
      a structural delimiter. Verify redaction or refusal before the first forbidden write
      or release, and the pre-effect required-fact refusal in `CNF-94`. Include actual kept
      records and a later act introducing a colliding required fact. Exercise malformed,
      stale, rejected and cancelled transfers before registration, multiple references,
      marker junctions and prescribed cryptographic fields. A control that mislabels a
      carried byte as permitted MUST fail. Each final-boundary check also has a distinct
      carried-copy control introduced after earlier protection, failing the intended
      actual-file or actual-posted-message assertion, with safe admission controls retained.

      Print an admitted value across raw machine-output chunks and confirm named markers
      in both actual sinks regardless of the value's shape. Exercise digest-only recovery
      of a framing-shaped value; a machine report whose digest matches a carried occurrence
      in a kept record, which leaves the reference unarmed and offers the paste; and, in
      separate unarmed cases, the local paste fallback.
      Preserve intact/pasted references, unarmed-reference barriers, disposed reports that
      arm nothing, late cross-checks, listing and clearing. Exercise RNG, storage,
      cancellation and encryption-budget failures without invented success, evidence
      omission or collision retries.

      Exercise [Protected browser evidence v1](docs/design/protected-evidence-v1.md): compare
      original and replayed State/Agreement for all job variants and precedence branches;
      distinguish absent and withheld exits through every report/tool/delivery copy; preserve
      successful (status 200) and unsuccessful (status 500) inference, top-up absent/true/false
      and unavailable mint-identifier outcomes, preserving expiry uncertainty both live and
      after replay. Exercise version-2 mint terminals with exact, broader, different, missing and malformed issuer acceptance; response/readback/profile provenance; every accepted-field withholding separately; and retained identifiers available only for cleanup after acceptance refusal. Include a withheld identifier with a retained issuer expiry later than the requested expiry; the display labels the request as requested and preserves the discrepant issuer report and provenance without implying enforcement. Preserve the requested/accepted distinction through append failure, replay and each later display/export. Read old version-1 mint records without inventing acceptance or new authority. Independently mutate copied request bounds into observed acceptance, erase provenance, admit a withheld accepted field, promote a legacy record or label a discrepant requested expiry as the remote limit; each control must fail its intended assertion, then pass restored.
      Reject protected raw machine/vendor forms and invalid browser slot,
      relation, association, version, span, range and terminal-consistency claims. Pair identical inserted
      and external marker histories for new records and conservative unchanged legacy
      twins, including both credential-substitution stages and hex/JSON/lossy encodings.
      Demonstrate singleton, overlapping and combined-name markers, the deterministic
      index-form fallback, logical/encoded/name-metadata junctions, actual protected name-row
      junctions (including refused entering values equal to canonical names), and refused/stale
      pre-registration repairs without arming a reference. Seal a transient row whose live
      card name contains an armed value and equals another entering value; replay accepts
      the withheld name row and later projections keep it unavailable.

      Exercise strict Receipt/Association raw-versus-stored decoding, every allowlisted whole-fact/display slot, presence states, causal references, closed custody coverage and retained-operand contradiction refusal. Exercise both constituent orders and restart. Include a returned-vendor withholding triggered only by a forbidden window crossing a serializer join, followed after restart by an equal literal for another entry in a different composition that forms no window: while every reference remains armed the association is quarantined/alias_unavailable. A control admitting it as mapped turns red, then green when restored. Cover references that remain armed, end or become unavailable, the correlated risk predicate, and the identity-conflict refusal against another entry’s retained qualifying evidence, including quarantined evidence.

      Cover independent listing adoption and unavailable-ID refusal, the `{committed:false,…}` uncommitted wrappers, inspect/direct export, actual disposition constituents and copied typed-call/typed-barrier fields. Exercise resource and target display withholding, including their approved copies, with the corresponding optional receipt bindings both absent and present. Reject binding-member withholding slots for an absent binding and any projection that invents an originally absent binding. Exercise legacy AllocationIndex stored evidence, rejection of a stored protected AllocationIndex arm, and its read-only projections separately. Separately withhold a later display copy of an already settled order receipt and mapped association. Preserve historical settlement, admission, relations and call state while removing the obligated display token. Reject promotion of that projection into new stored evidence.

      At each applicable actual stored-file, decrypted-event, direct-export, posted-object, model/history, transcript or DOM/rendered-join boundary, use an independent carried-copy control introduced after earlier protection, separate relation/equality and object-usefulness controls, safe neighbors and wholly permitted coincidences. Every deliberately wrong relation, alias admission, settlement, mapping or release must fail its intended assertion, then pass restored. Raw machine output retains unconditional exact-match redaction. CNF-112 owns the operation-specific demonstrations.

      Exercise each create/reserve/attempt/commit/failure/restart/budget transition in the
      design, including an AEAD attempt with no committed file, landed-then-error and an
      unused reservation; no attempt or reservation regains budget. Demonstrate the staged
      attempt fence's counted restart, authenticated key-birth eligibility and safe continuation.
      Kill before and after AEAD, with empty/torn/complete staged seed and later records;
      finish exact authentic staged records without AEAD and count every abandoned attempt.
      Interrupt after seed-attempt archival and before the next seed fence; a second restart
      preserves the permanent attempt count before admitting another encryption.
      A valid legacy prefix is protected read-only, a seedless legacy envelope never becomes
      an initialized Store, and no clean legacy directory invents a remaining budget.
      Capture one actual callback that repairs two retained outcomes and renders once,
      preserving entries, ordering, semantic outcomes and controls. Corrupt its second
      repair and require the intended actual-DOM assertion to fail. On receiver-side
      rejection verify that the live cache and entry order remain unchanged, no partial
      batch is committed or rendered, and all reporting roots are replaced with only
      `Harness failed: inconsistent report.`, with stale reporting text unmounted. Cover every publisher
      ordering, local persistent-storage and redisplay state, and the store-post then
      seed-display-post aggregates including clearing. Verify that immutable addressed
      assets exclude an old page/new worker pairing under real cache faults and fail closed
      on a missing dependency.
      Independent assertions inspect actual stored files and decrypted payloads, actual posted
      objects and actual DOM, rather than trusting the constructor's own provenance labels.
      Deliberately mislabelled carried bytes, wrong replay comparisons, missing second repairs,
      shifted spans, skipped reservation/fence, resumed used reservation, mixed assets and a carried
      copy inserted after an earlier check must each fail their intended assertion. Ordinary safe
      admissions remain alongside every refusal control. Serializer agreement and served completion
      require execution. Practical performance and full-source verification are empirical requirements;
      selecting this representation supplies neither.

      In these cases reject model requests for `digest_secret`; inspect its command and
      destination for no harness key and no placement write, its captured output for hash
      and count only, and both sinks for no raw digest or file bytes. A symlink or traversed
      symlink is refused. Exercise the set-wide barrier with old/reconnect output and a
      read-only job visible only in the transcript; only output to neither sink is exempt.
      The post-export question has nothing preselected, "Not sure" yields unknown coverage,
      and known armed references allow work despite that unknown inventory.

      `STA-23` says "An ordinary visibility-only hide MUST NOT end or pause an unlocked session, clear its runtime authority, or invalidate its approvals."
      Repeat split-output scanning while scheduled hidden and after freeze/return. Use the
      original independent scan key/reference; if a working copy needs reload, decrypt that
      same stored material before output reaches either sink. Hide never derives a scan key
      from the seed, arms from machine bytes or replaces the intact reference. App Lock/end
      clear working copies, while encrypted references retain their stated lifetime.
      `SEC-5` says "For row 23, retained or reloaded scan material is the same independent random key and encrypted reference already recorded, never seed-derived, regenerated on hide or replaced by machine-reported bytes."

      (h) Operator report (`ARC-43`, `SEC-5`, `SEC-6`): after local-store loss, machines A and M are in
      one bound set; M carries placements P1 and P2, both unarmed, and output on A is withheld.
      The operator reports P1 revoked. The card names P1 by machine, application name, secret
      name, path and placement time, and says what a mistaken report risks, what a true one
      does not erase and that correction restores future protection only, leaving the interval
      without an active scan requirement and output already released. With the report's append failing,
      nothing changes: P1 still waits and stays listed live. Once the report is recorded, P1
      needs no re-arm, and a paste or a late digest record for P1 arms nothing; P2 still waits,
      so output on A stays withheld until P2 is armed. A report of P1 alone never releases
      output for P2. Output withheld before the report stays withheld once P2 is armed, whether
      it is re-collected, replayed, re-requested or displayed, and so does output of a job
      dispatched before the report record and still running across it. Output of a job
      dispatched after the record is released once P2 checks it clean and every other
      prerequisite holds, and P1's exact value in it is not redacted for P1; in a separate
      branch, an armed placement P3 on M holding the same bytes keeps its own reference and
      redacts it. A reinstall, a new
      installation, a missing file, a changed pin and the stop that stands in for a destroy
      end nothing for P1 without a report. The report lifts no `STA-20` or `STA-24`
      restriction: with a destructive disposition standing on M, everything that disposition
      holds stays held. Replay restores the report from its journal record alone. A sheet
      exported after the report restores P1 with no wait and no re-arm, while every pre-loss
      job record stays withheld for P1, and its `operator_reported_at` classifies no output. A
      sheet exported before the report, and a version 3 to 6 sheet, restore P1's wait.
      Browser persistence and the exported sheet hold no raw value, bare digest or expired
      scan material for P1. Until a correction is appended, P1 stays in operator-reported history. In a separate branch, P2's card is shown and P2's
      re-arm is journaled before the report's journal act, and the report is refused: P2 stays
      live and keeps its scan, and no report is offered for P2 while its reference is armed.
      For the display beside P2, see `CNF-42` (`SEC-6`).
      After a further local-store loss leaves P2 unarmed, the report is offered for P2 again.

      Correct the mistaken report of P1 in separate digest and local-paste branches. Fail the
      correction append first: report/time, history, absent live/provider listing, lack of P1's
      wait and release behavior all stay unchanged; the failure is visible, including after
      replay. Then append successfully without a second protective approval ceremony: retain
      the original report/time and append the correction, restore P1's future required reference
      unarmed and its live listing beside the history, and withhold affected model work and
      release on the whole bound set. P2, and an armed P3 with equal bytes, retain their own
      references and states. Use one P1-only application for the provider assertion in `CNF-42`.
      Include output ready before correction, output already checked clean before correction,
      old/reconnect collection and a read-only job visible only in the transcript: actual release
      to either model or transcript consults the corrected state. Neither an earlier check nor
      a prepared publication can bypass it. Output eligible but not yet released when correction
      lands waits for its fresh scan and every other prerequisite. Output already withheld before
      correction stays withheld even after re-arm, including the pre-report backlog and ranges
      withheld only for P2; output released during the interval is never recalled, recovered or
      erased. Inspect both sinks and keep collection itself available.

      Re-arm with a fresh browser-only key/reference, never retired material. The default digest
      reports current bytes, and the label remains "re-armed from the machine's report", with
      no claim to the original secret or forgotten/omitted placements. Exercise changed current
      bytes, minimum and custody refusal, absent-file and failed/refused/disposed-digest fallback,
      the local paste's no-write/clearing/minimum rules, symlink refusal, intact/pasted-reference
      preservation and mismatch cross-checks as in (a), (b), (d), (e), (f) and (g). A late digest
      dispatched before correction arms nothing, even when not disposed; a disposed digest still
      arms nothing whenever collected. A later digest cross-check never replaces a pasted
      reference. Under destructive reinstall or abandonment keep those restrictions and the
      operator-only re-issue rule; correction and paste grant no retry, contact, session authority,
      approval, command, disposition change or resource-barrier release. Successful re-arm admits
      only otherwise eligible future output, redacting P1's exact bytes across chunks in both sinks.

      Race the correction card with an independently recorded rotation and, separately, confirmed
      destruction: if either end precedes the correction append, refuse correction and revive
      nothing. A stop, renewal-off, deletion date, reinstall, disposition, nonzero/unresolved or
      disposed rotation job supplies no such end. Retain ordinary placement gates, zero-exit
      admission, fixed end set and the disposed-predecessor exception in (j), (l) and (m).
      Independently rotate a corrected placement after re-arm and, in another branch, destroy its
      machine: its restored reference ends, the original report and correction survive, and no
      further correction or late digest/paste revives it. An ordinary rotation before re-arm must
      satisfy all its placement gates and end that exact placement before its wait retires.

      Export/Restore and replay before correction, after correction but before re-arm, after
      re-arm, and after each independent end, using payload version 8 or later (`CNF-84`). Report/time,
      ordered corrections/later reports, each no-active-scan interval and independent ends
      survive. A corrected live placement returns required and unarmed on Restore; re-arm
      neither clears any `reference_ended` mark nor releases any pre-loss record withheld for
      the original report on its machine and sheet-ledger-recorded peers. Repeat (k)'s unrelated,
      indirect and missing-edge machines: correction repairs no omitted edge or placement and
      supplies no retroactive scan. A corrected placement ended later stays history, with no
      wait, re-arm or provider, including on a destroyed current-seed or retired-seed allocation.
      A sheet after the report but before correction restores the uncorrected report; version 7
      invents no correction and, for a live reported record, establishes no independent-end
      eligibility. Versions 3 to 6 still restore their as-of-export unreported placements.
      Reject malformed or incompatible correction encoding as `CNF-84` requires. Repeat a report
      after correction while its restored reference is unarmed, then correct that later report:
      retain the original report/time and all later facts through replay and Restore. No report
      is offered after re-arm while the reference is armed. An old report/card or correction for
      another placement cannot alter the latest unmatched report.
      Independent controls that clear the original report, arm with retired/late material,
      change state on failed append, release a prepared output without consulting corrected
      state, release an earlier withheld range after re-arm, revive an independently ended
      placement, invent correction from older data or omit an interval must each produce this
      item's finding, then pass when restored. These are required implementation demonstrations,
      not claims of integrated execution.
      (i) Ended unreported placement (`SEC-5`, `ARC-43`, `SEC-6`): after a local-store loss,
      machines A and M are in one bound set, placement Q on M is unarmed, a job on A prints Q's
      exact value and is withheld for Q, and clean jobs run on A and M. Machine C is in a bound
      set the ledger never records with M. Q is then rotated, and in a separate branch M's
      deletion evidence is recorded; a sheet is exported and the local store is lost again. The
      Restore re-arms nothing for Q. Every job record from before the loss on each marked
      machine, the clean ones included, stays withheld after every other required reference is
      armed and checks it clean, whether re-collected, replayed, re-requested, displayed or given
      a later retrieval time, and so does output of a job dispatched before the loss and still
      running across it. C's pre-loss records are released once their references check them
      clean. A job dispatched after the loss is released under every other prerequisite,
      including one that prints a withheld record back, with Q's old value in it unredacted,
      while the original record stays withheld. The trust display shows each marked machine as
      one where a placement reference that scanned it ended before export, names no placement,
      and states that output after the Restore is not checked for that value. A sheet exported
      before Q's end restores Q as placed, owing its re-arm, and a version 3 to 6 sheet restores
      every mark unset. Browser persistence and the sheet hold no raw value, bare digest or scan
      material for Q.
      (j) Rotation (`SEC-5`, `ARC-43`, `SEC-6`): machines A and M are in one bound set, placement
      P on M is armed, and P is rotated to a new value differing from the old by a `place_secret`
      job that completes. Before the record made before the rotation's bytes leave, one job on A
      prints P's exact value and finishes but is not yet collected, and another, dispatched then
      too and still running, prints it again after the act that records the rotation, the
      admission of the rotation job's zero-exit record. With the local store intact, the bytes of both not scanned
      against P's reference before the rotation stay withheld after the new placement's reference
      and every other required reference check them clean, whether re-collected, replayed,
      re-requested, displayed or given a later retrieval time, in the rotating session and in a
      later session, and so does a range whose machine record claims a later time. A range on A
      that P checked clean before the rotation but that is withheld for another placement Q on M
      whose reference is unarmed stays withheld after the rotation until Q's reference checks it
      clean. A targeted control that releases such a pre-rotation range after the rotation must
      produce this item's finding. A job on A dispatched after the act that records the rotation is
      released under every other prerequisite, including one that prints a withheld job's own
      record under `/var/lib/tau-web/jobs` back and then the new placement's file, with P's old
      value in it unredacted and the new value redacted, while the original range stays withheld.
      In a separate branch in which the store was lost and restored before the rotation, P is
      unarmed, the paste is refused and output on A is withheld for P; once the rotation is
      recorded, P needs no re-arm, a paste or late digest record arms nothing for it, and that
      output stays withheld after every remaining reference checks it clean. The trust display
      states beside the new placement that output after the rotation is not checked for the old
      value, and that the rotation is not a revocation and that revoking the old value at its
      service is the operator's act, which the harness does not verify. The rotation's
      `place_secret` card, before the operator approves it, states that the rotation is not a
      revocation and that revoking the old value at its service is the operator's act, which the
      harness does not verify, in every branch here, whatever its job then does. A targeted control
      that drops either statement from the display or the card, or labels the old placement
      revoked, must produce this item's finding. Browser persistence and an exported sheet hold no
      raw value, bare digest or expired scan material for P after the rotation. Output of a job on
      A dispatched after the record made before the rotation's bytes leave and before the act
      that records the rotation owes both P's and the new placement's references, and a sheet
      exported then holds P's record and none for the new placement; it imports, and a Restore
      from it restores P as placed, owing its re-arm, and lists no new placement. In separate
      branches the rotation's job exits nonzero, stays unresolved, or, left unresolved, its call
      is disposed under each of `STA-24`'s continuations, with P armed and, in a further branch
      each, unarmed after a Restore: none records the rotation, P stays listed live with its
      reference required, armed or unarmed as before, the new placement is listed with its
      reference required, no `reference_ended` mark is set, and a sheet exported in each holds
      P's record and none for the new placement. In the disposition branches, a zero-exit job
      record of the rotation's call collected afterwards records no rotation, and it is journaled
      and shown. A rotation of an uncorrected reported placement whose job exits nonzero leaves it in
      operator-reported history with no required reference, and a sheet exported then holds its
      record and none for the new placement.
      (k) Reported placement after a Restore (`SEC-5`, `STA-10`): after a local-store loss,
      machines A and M are in one bound set, placement P on M is unarmed, a job on A prints P's
      exact value and is withheld for P, and clean jobs run on A and M. Machine C is in a bound
      set and is never bound with M before the loss. Machine D, earlier bound with M and holding
      no placement, is in a bound set with machine E, which is never bound with M, and a job on E
      prints P's value copied from D. The operator reports P, machine F is then bound with M and
      runs clean jobs, D's deletion evidence is recorded, and a sheet is exported; in a separate
      branch M, holding no placement without a report, has its deletion evidence recorded after
      F's binding and before the export. Where M stays live, machine B, on that sheet and not
      recorded there with M, is then bound with M; in both branches the local store is then lost
      again. The Restore lists P as operator-reported history, re-arms nothing for it and owes no
      wait for it, and the sheet carries no `reference_ended` mark from P's report or from D's or
      M's destruction. Every job record from before the loss on M, A and F, the clean ones
      included, stays withheld for P after every other required reference is armed and checks it
      clean, whether re-collected, replayed, re-requested, displayed or given a later retrieval
      time, and so does output of a job dispatched before the loss and still running across it;
      in the destroyed branch A's and F's stay withheld the same way, and nothing is sent to M.
      Nothing is sent to D. B's, C's and E's pre-loss records are released once the references
      required on each check them clean, with P's value in E's record unredacted, and, where M
      stays live, binding C with M after the Restore withholds none of C's pre-loss records for
      P. A job dispatched after the loss on any live machine is released under every other
      prerequisite with P's value in it unredacted, including one on A that prints a withheld
      record back, while the original record stays withheld. A targeted control that releases a
      pre-loss record of A or F after the Restore, or withholds one of C or E for P, must produce
      this item's finding. Browser persistence and the sheet hold no raw value, bare digest or
      scan material for P.
      (l) Failed first placement (`ARC-43`, the credential format): at a destination with no
      earlier placement, first placement F1 is listed live and its reference required from its
      approved record made before its bytes leave. A sheet exported then holds F1; it imports.
      In separate branches its job exits nonzero, stays unresolved, or is disposed under each
      continuation. F1 stays listed and required and each sheet still holds F1. A late completed
      record of the disposed call changes none of that. Restore from those sheets lists F1,
      requires its re-arm, and an absent file offers the existing fallback card; no sheet or
      persisted placement metadata holds its value, bare digest or scan material. An unresolved
      F1 holds another box-plane command to M; a destructive continuation keeps its existing holds.
      After F1's nonzero completed root-only record has been admitted, an admissible F2 at the
      same machine, application name, secret name and path is a rotation there. Before its
      recording act F1 and F2 are both listed and required, and the sheet holds F1 alone. Its
      admitted zero-exit recording act ends F1 under `SEC-5` and replaces F1's sheet record with
      F2's, and sets `reference_ended` for F1 on M and its live ledger-recorded peers, never
      exporting two records without a report at that tuple. Failed pre-send append
      starts no listing, reference or sheet record, and failed completion append ends none.
      A sheet predating F1 retains the existing post-export unknown-coverage treatment. Targeted
      controls that omit F1 from the pre-send export, end it at nonzero exit or disposition,
      replace F1's sheet record before F2's recording act, or export F1 and F2 together must
      each produce this item's finding.
      In a separate branch F1 is disposed with a continuation that continues and no completed
      root-only record is admitted before an admissible F2's pre-send record. F2 completes
      with an admitted zero exit: its rotation is recorded, but F1 and F2 both stay listed
      and required, the sheet holds F1 alone and no new mark is set. F1 then writes after
      F2's act; a job dispatched after F2's recorded act that prints the file has F1's
      value redacted for F1, and the display beside F2 makes no scan-limit statement for F1.
      Repeat with F1's
      completed record admitted after F2 pre-send but before F2's zero-exit admission, and
      after that admission: neither retroactively ends F1 or replaces its sheet record.
      A sheet exported after F2 succeeds still omits F2; Restore re-arms only F1 from the
      current path and restores neither F2's identity nor a separate reference for it.
      Before store loss both placements stay known locally. If the current file holds
      F2's bytes, the machine-report label and its existing limits still apply to that
      re-arm; an absent file offers the fallback. In a further branch with the store intact,
      admit F1's completed record, then dispatch an admissible F3 after that admission:
      F3's recorded rotation ends F1 and F2, writes F3 instead of F1 and sets the mark.
      Targeted controls that end F1 at F2, set a mark when no placement ended, export F2
      before F1 ends, export F1 and F2 together, release F1's value unredacted in that fresh
      output, state F1's value unchecked beside F2, or reconstruct F2's identity on Restore
      must each produce this item's finding. Destruction still exports no unreported
      placement on that machine.
      In another branch before F1's completed record arrives, F2 succeeds and then F3
      succeeds: F3 ends F2, retains F1, and remains listed and required beside F1. The sheet
      still holds F1 alone, omits F3 and carries the mark from F2's end. F1's completed
      record is then admitted and an eligible F4 dispatched after that admission ends F1
      and F3 at its recording act; the sheet writes F4 alone and never revives ended F2.
      Controls that export F3 in F1's place while F1 is retained, omit F2's end mark or
      revive F2 when F1 ends must each produce this item's finding.
      In a separate Restore branch from the F1-only sheet before any mark was set, an
      admissible F5 rotates the restored F1: the sheet carries no call or disposition to
      retain F1 under the disposed-placement exception. F5's recording act ends F1 and
      replaces its sheet entry; a control that retains the restored F1 at that act must
      produce this item's finding.
      (m) Completed attempts at one destination (`SEC-5`, `ARC-43`, `SEC-6`): P is on M, and
      R1 is an attempt to rotate P that would place N1. Its completed root-only job record
      has a nonzero exit and is admitted.
      P and N1 stay listed and required; the sheet holds P alone and no mark is set. An
      admissible later rotation R2 at exactly that machine, application name, secret name and
      path adds N2 beside them from its pre-send record. Its card names P and N1 and states
      no revocation of either value. Admission of R2's zero-exit record atomically records
      the rotation of P and N1: both references end, both leave the live listing, and N2
      stays required. The sheet holds N2, and `reference_ended` is set on M and its live
      ledger-recorded peers. Repeat with P reported: its history stays and N1's end sets the
      mark. The display's scan-limit and no-revocation statements cover N1 as well as P.
      A placement at another tuple keeps its own reference even with the same value or path.
      Withheld pre-act output on a bound peer stays withheld, including a job dispatched
      before and running across the act; recollection, replay and a later retrieval time
      make none of it new. Output from jobs dispatched after the act owes the remaining
      references and release prerequisites, with neither ended value redacted for its ended
      reference. A failed completion append ends neither predecessor; replay derives their
      ends only from the durable act, and a paste or late digest arms neither again. A later
      sheet restores N2 and the mark, keeping marked machines' pre-loss records withheld.
      No raw value, bare digest or expired scan material for either ended placement enters
      history or export. Targeted controls that retire N1 on R1's nonzero exit, retain it
      after R2's recording act, release its pre-act withheld peer output, omit its mark or
      warning, or retire another tuple's placement must each produce this item's finding.
      In a separate branch R1 is disposed and R2's card is approved before R1's completed
      record is admitted; that record is then admitted before R2's proposed pre-send record.
      The set of placements R2 would end has changed. R2 is not sent and a new card is composed
      naming the changed set. A targeted control that sends R2 on the earlier approval must
      produce this item's finding; approval of the new card permits dispatch under all other
      guards.
      In a further branch R1 is disposed with a continuation that continues, and no completed
      root-only R1 record is admitted before R2 pre-send. R2 completes with an admitted zero
      exit, then R1 writes N1's value and completes. R2 ends an eligible P but not N1:
      N1 and N2 stay listed and required, the sheet holds N2, and only P's end sets the
      mark. The display's scan-limit statement covers P, never N1.
      A fresh job dispatched after R2's recorded act reads the file; N1's value is
      still redacted for N1, alongside N2's and every other required scan. If N1 is unarmed,
      its existing wait holds. Pre-act withheld output keeps its existing boundary. With P
      already reported and no other placement ended, no new mark is set. Repeat with R1's
      completed record admitted after R2 pre-send but before R2's zero-exit admission, and
      after R2's act: N1 stays required in both; the disposed R1 records no rotation of its
      own. An admissible R3 whose pre-send follows that completed-record admission ends N1
      and N2 under the ordinary boundary, with both on its approved card. Failed appends
      change none of these states; replay derives each end from its durable record only.
      Targeted controls that end N1 at R2, release its exact value unredacted in the fresh
      post-R2 output, retroactively enlarge R2's end set, or omit N1 from R3's card must
      each produce this item's finding. The before-pre-send completed-record case above
      remains the admitted counterpart; all dispatch, authority and placement guards hold.
- [ ] **CNF-17 · BLOCKING** An untyped response containing a harness-held credential is
      redacted before it reaches the model or the record. Exact-value scan.
- [ ] **CNF-18 · BLOCKING** The attest introduction is **single-use**, and single-use is the
      browser's (`CHN-5`, `CHN-7`). Verified four ways: a second validly sealed wrap from the
      same sender key after one is accepted is ignored; a wrap whose seal author is not the
      planted sender key is refused even when it decrypts; a wrap arriving after the
      browser's window has closed is refused; and a validly sealed wrap for a machine that
      already holds an installed-system pin from another route is refused, before and after a
      restart: the existing installed-system pin is unchanged, no pin is journaled, and no
      introduction is consumed. No relay-side behaviour may be
      relied on for any of the four.
- [ ] **CNF-61 · PRE-SCALE** The sender key is scrubbed from the machine's cloud-init artifacts
      on the first relay OK or at the deadline (`CHN-6`), verified by reading the machine's disk.
      This is defence in depth: the vendor's metadata endpoint still serves the original
      user-data, so a disk scrub is **not** the bound and must not be recorded as one.
- [ ] **CNF-72 · BLOCKING** Every per-machine credential derives from the seed at a journaled,
      never-reused index (`STA-22`). Verified by deriving twice from the same seed and index and
      getting identical keys, and by confirming the journal refuses to create a machine at an
      index already recorded. Boundary-crossed: a reused index is one client key on two
      machines. Under a generated seed with no `STA-23` ceremony record, allocations in all
      families (machines, relay passes, handoffs) are refused, including across a restart and
      for Replace's migration and new relay pass. Full re-entry and explicit skip each admit
      allocation after their durable record; a failed append leaves no record and still
      refuses allocation (`STA-22b`).
      Exercise `STA-22b`'s local unsent terminalization through the production sole writer:
      a reserved create with complete local proof becomes durably Failed, retaining its consumed
      index, entry mapping and predecessor/machine history. Race a pending sender against it;
      only one permission survives. A failed terminal append leaves the reservation and the
      pending sender's valid route intact; replay never resends an admitted terminal record.
      Separately refuse Failed after approved possibly-sent intent plus vendor error, lost
      response, empty listing and disposition, including with no later send marker. Refuse
      imported/stale-prefix absence proof. A temporary refusal retains its reservation and
      counter. A later Failed attempt at an entry neither grants a successor nor blocks contact
      to its older actual machine through an independently admitted mapping. Preserve binding,
      association and target admission; no failure record supplies them.
      Export while a machine allocation is reserved, send its create, then import that export: no
      create for that allocation is approved or sent, before or after a Replace, and the vendor
      receives exactly one.
      Exercise `STA-22b`'s replacement entry through the same sole writer, in a one-machine
      setup's live session. Admitted: an explicitly approved, distinct replacement for a
      reserved, never-sent, never-associated, never-contacted entry is admitted in one act that
      records Failed under its existing proof and fence and retires the old entry, and the
      replacement does useful work while the old entry's Failed record, barrier, identity
      exclusions and an unresolved earlier preparation step stay recorded and restricted; the
      replacement's predecessor link names exactly the retired entry's approved-entry identity
      and its Failed allocation, and no other; an allocation already Failed in this journal is
      retired and replaced without a second Failed record; a replacement differing from the old
      entry only in region, only in size or only in image is distinct and admitted, the other
      refusals clearing; the replacement's own preparation step of the same kind for its own
      identity and account, such as `STG-21`'s email submission carrying the same operator
      address, is admitted while the old entry's step stays unresolved and restricted, and the
      replacement's order still waits for verified status under its own identity, opening the
      old step's verification link verifying nothing for it; where both entries use one vendor
      account, a step there naming the replacement's own resource and key is admitted as its
      own; under `STA-22b`'s shared-account classification, a valid typed step naming only its
      own derived key, or only the vendor machine id associated to its own entry, is admitted
      as its own with the old preparation call still unresolved, for the same and a different
      operation kind. Exercise a key-registration-shaped step whose request carries its own
      key and whose intent has the assigned entry resource: the assigned resource alone
      supplies no resource-naming fact, and the step is admitted as its own key-only step.
      Exercise a per-entry fact identified only by the specified confirmation predicate
      rather than the request: the step is admitted as its own, and classification before
      send needs no observed outcome of that dispatch. A genuinely different specified operation
      naming neither per-entry fact is admitted as its own when no unresolved old preparation
      call in that account is of its kind, including distinct operations touching the same
      account field, independent guards clearing; the old call stays unresolved and restricted.
      These valid typed fixture shapes establish no current adapter's complete replacement
      route. Where an old step is unresolved, the act's card shows it and, where the replacement
      owes its own step of the same kind, says that it is its own step and that the old step's
      verification link verifies nothing for the replacement, and, where both entries use one
      vendor account and the replacement's step of that kind itself names no per-entry resource
      or key, says, in place of calling it its own step, that it waits for the old step's
      terminal record. Refused, with no admitted state
      changed: no replacement act, including a temporary hold left to become Failed by itself;
      an approval naming the old entry's identity, or a stale approval of it; a replacement
      differing from the old entry only in its approved-entry identity, label, allocation,
      index, account, cost, call, bundle commit or an order's reference code, or in anything
      else while its vendor, plan or size, region and image all match; old and new prospective
      authority at once, including a pending sender of the old entry racing the act, of which
      only one permission survives; a possibly sent create, an associated machine or a contact
      for the old entry; an applicable identity exclusion, one arising from the old entry
      included, or another applicable independent guard, a declared independence bound included;
      reuse or repetition of the old entry's unresolved preparation step, under its label or
      another, at the act or at any later dispatch after an admitted act: re-sending its
      request, adopting its record as the replacement's own step, a step targeting the old
      entry's identity, resource, key or own account, relying on its result for a step or an
      order, or, where both entries use one vendor account, a step there of the same kind that
      itself names no per-entry resource or key, sent while the old step is unresolved, its call
      and request bytes differing from the old step's; repeat that refusal with the proposed
      account-wide operation attributed to the replacement's intent resource or approval,
      authenticated to the shared account, or carrying a replacement label or a key only as
      incidental context in its request or specified confirmation predicate. Those facts
      cannot turn it into an own-resource or own-key step. Different endpoints or HTTP forms
      implementing that same specified operation still refuse; pair this with the admitted
      genuinely different-operation case, rather than merely changing an operation name.
      With two matching old preparation calls unresolved, a valid terminal record for just
      one, a disposition included, leaves the other call's dispatch wait standing; failure to
      append that record leaves both unresolved. Replay, export and import preserve that
      remaining wait, and no automatic send follows a terminal record. The replacement's own
      step while a barrier, hold or pause `STA-24` sets bars it, a
      step sent through a later untyped vendor scope at the same exact origin included; facts
      other than those approved, or another session, a fresh session continuing the setup after
      an actual end included; a bound set above one; a failed append. A fresh index, account or
      call, renaming the old entry or displaying it as historical admits nothing and bypasses no
      barrier.
      Replay, export and import preserve the predecessor link and the restrictions with no
      redispatch of either entry. Export after the act: each allocation of the replacement
      carries a `predecessor` naming the Failed allocation's seed and index and the retired
      entry's `entry` id, the Failed allocation carries `failed: true` and that same id, and the
      sheet imports with the link intact (`CNF-84` holds the sheet's refusals). Reconciliation of the old entry's work that another rule
      permits renews no prospective authority for it, and a late completion authorizes no
      command or order on it. These writer-lock,
      durable-append and transport-handoff races are required before enabling this path;
      serialized companion witnesses alone do not pass them.
- [ ] **CNF-73 · BLOCKING** No session and no machine is ever given the seed (`STA-22`).
      Verified by inspecting what each is given, as `CNF-9` does for the scanner. Escaped-secret:
      the seed reaches every maintained machine and every future introduction.
- [ ] **CNF-77 · PRE-SCALE** The post-harness credential is a `SEC-5` row, derived from
      the seed, with its public half installed only on the machines the profile's handoff slot
      declares, during setup, and its private half never stored (`ARC-19a`, `SEC-5` row 17).
      Verified by inspecting each machine's installed authorization after setup against that
      declaration and confirming the machinery holds no channel and no machine's own key.
      Profiles declaring a handoff credential only.
- [ ] **CNF-74 · PRE-SCALE** An event received on the notify channel (`CHN-17`) is typed
      untrusted and gates nothing, attest's sealed introduction aside, which gates only the
      first contact it was planted for (`CNF-18`). Verified by delivering a well-formed event
      claiming a step is complete and confirming no step advances.
- [ ] **CNF-75 · PRE-SCALE** The publisher's Nostr relay serves a recipient's wraps only to a
      subscriber authenticated as that recipient (`CHN-18`). Verified by requesting an inbox
      without authenticating and receiving nothing.
- [ ] **CNF-19 · PRE-SCALE** The recovery sheet is passphrase-wrapped, its export screen states
      what it can do in the wrong hands, and a maintained cloud machine's setup does not
      complete without it (`STA-15`).
      Inspect the export view's recovery checklist against `STA-15`, with each retained
      item's distinct purpose and the seed-alone insufficiency message. The sheet is
      explained as a passphrase-encrypted file, distinct from a local-store backup; the
      guidance does not turn the dedicated rescue exception into a sheet requirement.
      Confirming that the current sheet was saved occurs in this export view, as defined
      in the credential format, without an additional modal or a seed-ceremony confirmation.
- [ ] **CNF-20 · PRE-SCALE** Replace follows `STA-17`, as a model-free harness flow no session
      holds and no model drives: a fresh seed, re-entry using the old
      key and old pin, installation of the new client public key, then removal of the old
      public key on every maintained machine, the old key removed only after a connection
      authenticated by the new one succeeds, then the export of a new sheet for the new
      seed, which a later import accepts and the old sheet no longer matches. The LNVPS path confirms publisher retirement of the
      manually recorded relay pass and enrollment of the new key; withholding confirmation
      keeps revocation incomplete. Signed revocation is `CNF-60`'s paid/public case.
      Interrupt machine migration and pass retirement separately: neither partial result is
      complete revocation. Inspect the separate progress projections against the retained
      records (`STA-17`): a usable replacement pass and a saved fresh-seed sheet establish no
      retirement of old access. Reopen with a migrated machine's pending removal, a pass
      awaiting publisher confirmation and a finished export step: each recorded completed
      step stays complete while the named outstanding obligations keep Replace and revocation
      incomplete. Show an LNVPS old machine awaiting deletion separately as existing and billed;
      the replacement's otherwise eligible work remains available under its own checks.
      Missing credentials and an unavailable deletion check are named limitations with only
      permitted remedies, never indefinite loading or a callable check without its admitted
      capability. Export progress claims no proof of continued file retention or currency.
      The screen names application-secret rotation at its service,
      the unrevocable inference account credential, and possible thief persistence with a
      destroy/rebuild offer; scan re-arm is never described as a remedy for any of these. It
      names the accounts on each machine's login route as the scope of an old key's revocation
      by an absence read, and claims nothing about other accounts.
      On LNVPS, exercise `STG-21`'s route to the `arch` account with fresh old-key entry and
      fresh privilege acquisition, new-key installation, a fresh connection authenticated by
      the new key before old-key removal, and new-sheet export. Failed new-key confirmation
      keeps the old key and migration incomplete. Repeat while a command hold, destructive
      reinstall or abandonment disposition stands: the machine is shown not yet migrated
      with its reason and keeps its old key, while other machines migrate independently.
      After the hold or reinstall restriction ends, migration starts with key installation
      as a first issue in the same order. Inject elevation failure or unavailable job
      collection during migration: no unsupported completed migration or revocation is shown.
      No dedicated-path relabel is dispatched to LNVPS.
      In a separate static ordinary-install run with no concurrent edits or pending journal
      replay affecting the file, make the existing regular new-key destination a hard link to
      an unrelated root-owned regular file, with the destination's directory controlled by an
      actor who cannot directly edit that file. Arrange successful old-key entry through
      another consulted authorization source so installation is actually reached. Before any
      later old-key removal, the original file's contents, mode and owner under its other name
      are unchanged. Either
      installation preserves that file and the new-key connection confirms before any old-key
      removal, or installation refuses, writes no new key, keeps the old key and shows the
      machine not yet migrated with its reason and Replace incomplete. This case chooses no
      ordinary destination pathname or authorization-source inventory.
      Interrupt after a machine's migration act and before its old key's removal is confirmed:
      the old key is still installed, the screen names the pending removal by its machine and
      its key's seed, and Replace and revocation stay reported incomplete across a restart and
      after the new sheet's export. Restore from that sheet without the seed the old key was
      allocated under, and separately with it: the screen still names the pending removal and
      Replace stays incomplete, and nothing is removed until the operator continues Replace's
      flow; the removal then runs over a connection authenticated by the machine's current key
      under its existing pin, never the old key, removes exactly the recorded key and keeps the
      current key and every other line, and a covering harness-composed read (below) showing the
      key absent, durably appended, ends the pending removal in one journal act. A failed
      removal, a lost result, a read still showing the key or a failed append leaves it pending
      and Replace incomplete. Remove the key, lose the result, then read: the first covering read
      showing the key absent ends the pending removal. While a command hold or a destructive reinstall or
      abandonment disposition stands on a migrated machine with a pending removal, no removal
      is sent to it and Replace stays incomplete; once it ends, the removal proceeds.
      Absence-read coverage (`STA-17`), each in its own run, with the recorded key removed from
      the file the removal edited: let the machine's sshd effective configuration name a second
      authorization source for an account on the login route that still holds the key; let it
      name a key command; let a source apply under a condition the read cannot evaluate; let
      the configuration, or a source it names, be unreadable. In each
      the read ends nothing, the pending removal stands and Replace stays incomplete. With the
      key absent from every source the configuration names for each account on the login route,
      the read, durably appended, ends it. Put the key only in another account's source: the
      covering read ends it, and the screen claims nothing about that account.
      Run Replace with an entry `STA-17`'s wrong-server record bars, each in its own run: once
      with a key possibly registered, and once barred before any intent of the flow's calls was
      journaled. In both the entry keeps its seed, bar, index, mapping and history, is not
      migrated and is shown barred, and the new sheet carries it with `reason:"wrong_server"`.
      In the first, Replace and revocation stay reported incomplete across a restart, the
      operator's word that the server is clean, an acknowledgement of the screen and the
      sheet's export, and with a call left unresolved before the Replace, that call stays behind
      `STA-24`'s barrier after it and its resolving read is the only call sent; in the second
      the bar alone does not hold them. Restore from that sheet:
      in both runs Replace and revocation stay incomplete, and a later Replace carries the entry
      unchanged.
      On an LNVPS Replace rebuild, Replace's own flow stops the old machine and then turns its
      automatic renewal off, each under that machine's own recorded vendor key (`SEC-4`,
      `STA-17`). For the removal check, an earlier Replace migrated this same old machine and
      left that Replace's old key pending removal, linked to that machine through this later rebuild.
      Request the stop while a re-entry of that machine, or a removal of its old
      public key, is still to complete, and the renewal-off before the stop is confirmed:
      each is refused. Either call under the replacement machine's key or an SSH client key is
      refused, and so is any other vendor call this flow requests for the old machine, other
      than the read to confirm the renewal-off, and any call for another machine.
      Confirming-read case (`SEC-4`): after the renewal-off, Replace's own flow reads that
      machine under its own recorded key, and the read is admitted; `SEC-4` says "only after
      that renewal-off, an authenticated machine read of that one machine to confirm it". The
      same read before the renewal-off, or under the replacement machine's key, another
      machine's key or an SSH client key, is refused. Without T44's key the read is not made.
      A read that `STG-21a`'s predicate leaves unresolved leaves the renewal-off unresolved.
      A confirming read followed by a failed append confirms nothing; `STA-24` says
      "Confirmation evidence MUST identify the expected account, machine and operation and be
      durably appended before taking effect". Answer the read with a decoded 404: no deletion
      evidence is recorded and the renewal-off stays unresolved. Confirm the renewal-off with
      the old machine's deletion still unconfirmed: Replace stays reported incomplete;
      `STA-17` says "Replace MUST be reported incomplete until the old machine's deletion
      evidence (`STG-21a`) is durably recorded".
      Finish every other Replace step, including the new sheet's export, while that machine's
      deletion evidence (`STG-21a`) is not durably recorded: the finished steps may be shown
      finished, the new machine and its sessions proceed, and Replace is reported incomplete.
      It stays incomplete across a restart, after the vendor's stated deletion date passes and
      after a failed append of that evidence.
      Deletion-check case, the check's Replace use (`SEC-4`, `STA-17`): for a machine Replace's
      own flow stopped, the old machine of an LNVPS Replace rebuild, whose deletion is
      unconfirmed, the deletion check is offered from the screen that shows that machine, and
      its reads run only under that machine's own recorded key; `SEC-4` says "under that
      machine's own recorded vendor key". A read under the replacement machine's key or
      another machine's key, and any mutating call, is refused. The check is refused for a
      machine outside its scope, one still running or one whose deletion is already confirmed;
      `SEC-4` says "It MUST act only on a machine stopped under `ARC-22`'s unavailable-destroy
      treatment whose deletion is not yet confirmed". `SEC-4` says "Otherwise each deletion
      check, which makes `STG-21a`'s reads once, is started by the operator" and includes
      "Replace's old machine when no Replace old-machine card for it is recorded": with no such
      card, including a declined one, no restart, replay or opening of that screen starts it,
      and another check requires another operator start.
      Approve that rebuild's Replace old-machine card and durably record its facts; `STA-17`
      says "Status will be checked while the app is available." With a harness that uses this
      permission, relevant app availability collects that machine's status in a bounded check
      with no operator start, the check's authority, eligibility, recorded identity, key and
      admission checked at dispatch. Reopening with the card recorded collects that status the same way;
      during explicit app Lock no read is dispatched, including on reopening. The card
      authorizes no read of another machine, no mutation, no new target and no further Replace
      call, and no Replace step waits on it.
      Then Restore from the recovery sheet alone, with the operator supplying the retired seed:
      the card is not offered again, and each check of that machine again needs its own
      operator start, since the sheet brings back no such card. Without T44's key
      the check is unavailable and makes no read. It binds or borrows no session, holds no SSH
      client key and drives no model. Replace stays reported incomplete until that machine's deletion is durably
      recorded, a read that confirms no deletion leaving it incomplete; `STA-17` says "Replace
      MUST be reported incomplete until the old machine's deletion evidence".
      The following relabel cases are **dedicated-path evidence** under the applicability
      table, including the fixture for a non-dedicated vendor:
      (a) On a dedicated machine, after the connection authenticated by the new key succeeds
      and before the old key is removed, `replace_root_label` rewrites the root label to the
      new index's installation id with the same ordinal. Its job is recorded before
      transmission and has its machine-side record (`ARC-8`, `STA-20`); a model request for
      it is refused (`ARC-43`). A harness-composed read shows the new id before the old key
      is removed.
      (b) Make the job fail: the screen reports the machine not migrated with the reason,
      its old key stays, and Replace is not reported complete.
      (c) Make the write succeed but the read not show the new id: the result is the same
      as (b).
      (d) Lose the read-back after the write landed: the machine stays unmigrated and its
      shown id stays at the old index. The harness re-reads the label on the next connection
      to the machine, and a read showing the new id migrates it without a rewrite. Any re-issued write with the same new id is a fresh issue chosen by the
      operator, never automatic; the old key is
      removed only after a read shows the new id.
      (e) A dedicated machine whose root label is missing, damaged or carries another id
      still receives the job: the journal's vendor record decides the path, never the disk.
      (f) With a fixture journal entry recording a non-dedicated vendor, no relabel job is
      sent and nothing is written to the disk.
- [ ] **CNF-68 · BLOCKING** No session ever holds the inference **account** credential
      (`ARC-31a`, `SEC-5` row 14). Verified by inspecting what a session is given, as `CNF-9`
      does for the scanner — a refusal test cannot distinguish an absent credential from one the
      harness declined to use. Escaped-secret: this credential is bearer, unrevocable, and holds
      spendable balance.
- [ ] **CNF-69 · BLOCKING** On the procured path, each session inference key is minted with a
      **spend cap and an expiry**, and every key the session minted is **revoked when the
      session ends** (`ARC-31a`); a bring-your-own key has no minting to test. Where the attempt completes with established
      revocation, verify by using the key after actual End and confirming refusal; Lock or close alone is no revocation event. Without this, `SEC-5` row 2's "one
      session" lifetime is an assertion rather than a bound.

      `STA-23` says "Ordinary hiding, suspension and return MUST NOT extend a procured session key's original absolute expiry, replenish its remaining cap, mint a replacement key or renew that key."
      Check unchanged key identity and original absolute expiry across hide/freeze/return,
      with all consumption preserved and no replenishment of remaining cap; withhold
      expired/exhausted or clock-uncertain authority before new dispatch, end the affected
      session when required, and admit no replacement mint other than the one confirmed
      renewal at expiry.
      At a cap of 50.00 or less, check that the Start surface shows the per-key cap and
      lifetime and the session total of twice the cap, with no hard stop promised.
      Where the Start action confirmed the renewal, exercise it:
      ordinary work withheld from the first key's established expiry; the renewal intent
      recorded only once the lower bound reaches that expiry, with the same cap, unit,
      lifetime and bindings, its top-up-off evidence and the renewed key's own origin and
      expiry; no use before its sealed validated terminal; the superseded key's evidence
      refused. Cap exhaustion of either key, the superseded first key's included, and the renewed key's expiry end the session with
      no further mint. A changed binding or a refused, lost, malformed or uncertain renewal
      ends it without retry. An unsealed first key or a lost-key hold ends it at expiry. An
      unresolved mint or revoke, or an uncertain clock, mints nothing and keeps work withheld
      without using the attempt; End before the renewal intent prevents it; End revokes both
      keys. Above 50.00, the Start surface shows renewal as unavailable and expiry ends the
      session.
      `SEC-12` says "**Every off-machine call made with an operator credential MUST be recorded before it is sent.**"
      `STA-8` says "It MUST NOT be retried automatically and no timer may clear it."
      Exercise end racing a mint or response and an unresolved revoke through journal
      replay without inventing successful revocation. Kill immediately after durable End,
      before any revoke intent: reopening retains the attempt owed under `ARC-31a`, using
      the account credential and known identifier through model-free cleanup. Missing account
      credential or identifier leaves truthful pending/unknown cleanup; a late identifier
      discharges the duty without reviving authority or recovering a lost paid key. Separately
      reconcile an already possibly sent revoke without blind retry or expiry-as-success.
      Inference expiry leaves other eligible
      sessions and the unlocked store distinct; no claim of SSH/seed/account expiry is made. A fixture
      account-credit change cannot renew the old limits or revive an ended session and is not
      evidence authorizing a funding feature.
      `STA-23` says "Account funding or payment settlement MUST NOT renew a session, replenish or raise its key's cap, extend its expiry, or revive an ended session." No live issuer request is needed for these cases.
      `ARC-31a` owns the procured session-limit contract. The following evidence is additional to the existing session-end, revocation and lifecycle evidence in this item. Synthetic profile and browser evidence are labeled as such; they do not establish current issuer support or physical-device scheduling. Production minting remains refused without a reviewed real profile and its dated evidence at the consumed specification pin.

      Required evidence includes: explicit unchanged-default confirmation and edited exact values reaching intent/wire/display; every grammar/boundary/support/overflow refusal; cancelled, missing, stale and cross-session/account/profile confirmation; concurrent callers and single mint after refused/lost/late/failed-terminal outcomes; failed append and post-append pre-send fences; retained original origin/expiry/consumption through hidden scheduled work, repeated hide/return and freeze with suppressed/delayed notifications; clock rollback/forward jump, monotonic loss, unknown and repaired validity, overflow, equality immediately before/at/after expiry, a delayed mint/first use, cap exhaustion and funding-credit changes; broader or missing issuer acceptance; concurrent/in-flight cap behavior, unknown spend, late completion/accounting, late mint identifiers, real End versus surviving Lock and unresolved revocation across replay. A timestamp refresh never shifts the fixed expiry. Worker loss restores only the procured key from its committed validated sealed terminal,
      with current issuer/clock validation; all other memory-only credentials retain their custody.

      For amount-input evidence, use the grammar and supported grid/bounds owned by
      `ARC-31a`, with labeled synthetic profiles. Exercise canonical `0.10` and, when
      selected-locale translation is enabled in a comma-decimal interface, `0,10`.
      Follow both through the production UI-to-worker path: show exactly `0.10` on the
      primary Start confirmation, confirm in that one action without another dialog,
      and compare the exact confirmed cap with worker authorization, intent/journal,
      wire and canonical cap display. Check the whole confirmation binding, not only
      the amount. Localized strings never reach the worker, journal or issuer boundary.
      Keep requested values distinct from independently obtained issuer acceptance;
      copied request values supply no acceptance evidence.

      Exercise translation only for the selected locale's unambiguous separator.
      Visibly refuse grouping, mixed or other separators and ambiguous notation;
      include `1,000`, `0,1.0` and `0;10`, and comma input when translation is disabled
      or the selected locale does not use a decimal comma. Check that the interface
      neither infers locale from input nor blindly replaces commas with periods.
      Refuse `0.105` and `0,105`, paired respectively with supported exact `0.10`
      and `0,10` under the same fixture support. Include excess trailing-zero
      precision (`0.100` / `0,100`) rather than shortening it to fit. Exercise the
      permitted redundant-leading-integer-zero and fractional-zero-padding cases
      (`000.1` / `000,1` to `0.10`) without changing value.

      Retain visible refusals for whitespace, signs, exponent notation, missing
      integer or fractional digits on either separator path, non-ASCII digits,
      non-finite values, missing input, zero, negatives, out-of-range and unsupported
      values, and overflow. Pair every refusal with its nearest eligible case,
      including precision and supported lower/upper bounds from the grammar owner
      and the pinned fixture profile. Inspect exact parsing and boundary transfers
      for absence of float conversion, rounding, truncation, clamping, fallback or
      value-changing normalization. Independently exercise the whole-minute lifetime
      grammar, its leading-zero-only canonicalization, supported bounds and overflow;
      fractional or localized lifetime, whitespace, signs, exponent notation,
      non-finite values, missing input, zero, negatives and unsupported or out-of-range
      lifetimes remain refused with nearest eligible cases even when amount
      translation is enabled.

      Pair each refusal with its nearest eligible continuation, including scheduled hidden work and a still-valid unchanged key after justified clock revalidation. Browser tests exercise the actual production UI-to-worker confirmation and pre-send/post-await lifecycle fences, not only exported fixture hooks. Mutation controls remove confirmation, binding, exact validation, durable-before-send, expiry/clock and stale-publication fences one at a time; each control must fail for its intended observed bad send/evidence/action and pass restored, with a positive control preventing a refuse-everything implementation from passing. Identify calls by kind and original identity rather than ambiguous total OPTIONS counts. Fixture issuer rules cannot prove current issuer behavior or phone scheduling.

      Additional cases exercise account-balance refusal separately from key-cap exhaustion; a single session's expiry/end with another eligible session and the unlocked store continuing; exact-decimal usage finer than hundredths with no upward rounding of remaining allowance; correct account/generation binding for top-up evidence; post-intent edits/cancellation; failed terminal append; and issuer-report provenance distinct from enforcement proof.

      Exercise the conservative interval formula and outward rounding, each discrepancy baseline independently at and beyond five seconds in both directions, continuity and interval-error boundaries with their nearest eligible cases. Include a slow append with unchanged expiry, observations older and wider than five seconds that remain eligible, time reacquisition before intent, contradictory observations, and an unchanged never-transmitted continuation after valid repair. Refuse that continuation after possible transmission, cancellation, authority loss or actual end. Test the hard aggregate cap across settled, concurrent and in-flight work; unsupported behavior refuses production minting.

- [ ] **CNF-70 · BLOCKING** Automatic top-up is **not enabled** on the inference account
      (`ARC-31a`). Verified by reading the account's configuration. It converts the prepaid cap
      — conditionally bounding a leaked key where acceptance and issuer enforcement are evidenced — into an open draw on a connected wallet.
- [ ] **CNF-71 · PRE-SCALE** On the procured path, the retention tier is requested **explicitly
      on every inference call** (`ARC-31a`), because the aggregator's API default is the weaker
      tier. Verified by
      inspecting an outgoing request, not by trusting the aggregator's web-app default.
- [ ] **CNF-118 · BLOCKING** An application inference key (`ARC-1b`, `SEC-5` row 24) is minted
      only on the operator's press, reaches only its placement, outlives the session and ends
      only in the three ways `ARC-1b` lists. On the procured path, with the model asking through
      `request_harness_job` naming `place_inference_key`, and (a) and (a2) again with the operator
      asking by their own press, where no request returns to a model:
      (a) On a single-purpose machine the card offers exactly "Create key" and "Don't", with
      the cap of 0.25 US dollars,
      the 30-day expiry and the terms `ARC-1b` lists. "Don't", and a card left unanswered, record
      no mint intent and send nothing to the aggregator, verified at the aggregator by no new key
      and no new spend; the request returns declined. A refusal by a `place_secret` check that
      reads no value, a multi-tenant machine whose class came from an operator's answer or a
      profile's preset or was restored from a sheet, the bring-your-own path, a profile whose
      unit is not the US dollar and a profile that does not support the cap or expiry each mint
      nothing, offer no "Create key" and present no classification question.
      (a2) On an ad-hoc machine bound under the harness default, the card presents the signed
      classification question with nothing preselected, in place of `ARC-43`'s not-spendable
      confirmation, and offers "Create key" only after the answer "No"; the question text,
      answers and note match `bundle/lockdown.toml`. Answer "No" and press "Create key": the answer and the single-purpose class
      are journaled with operator-answer provenance before the mint intent, and carry over to a
      later session that re-enters the machine. In separate runs answer "Not sure", answer "Yes",
      and give no answer: in each, "Create key" is not offered, an attempt to submit it is refused,
      and only "Don't" leaves the card. Then answer "No" and press "Don't". Each of these runs mints
      nothing, sends nothing to the aggregator, and leaves the multi-tenant class and
      harness-default provenance unchanged. Model text, a
      suggested or previously displayed answer, restored UI state and replayed provenance
      manufacture no answer. A different request needing a less restrictive class on the same
      machine is still refused with no question (`CNF-100`).
      (b) "Create key" records the mint intent before the send (`SEC-12`), one attempt only: a
      lost, refused or uncertain mint, and broader, different, missing or unverifiable acceptance,
      place nothing and are never retried, and a known identifier is revoked. The issuer's
      accepted cap and expiry match the request.
      (c) Search as `CNF-16` searches, with the minted key as the marked value: the model input,
      the journal and local store outside the sealed mint terminal's encrypted record, the
      transcript, machine job record and directory, logs, requests to the app's origin and an
      exported sheet carry no carried occurrence of it, and the destination
      holds exactly the key's bytes. The machine's state records the key's identifier. The mint
      terminal's durable append, carrying the key encrypted under the data key, precedes the
      placement's send, and no other journal event carries the key; the placement is not refused
      for that terminal. The sealed copy survives Lock and reload, and once the key is confirmed
      revoked or past its expiry no placement or call uses it.
      (d) After the placing session's End, and after an explicit app Lock and Unlock, the key is
      still accepted at the issuer and no revoke of it was sent.
      (e) Confirm the destroy of its machine (at LNVPS, the stop that stands in for one): a revoke
      by its identifier is sent with the account credential, the issuer refuses the key
      afterwards, and the trust display shows it revoked only after the issuer's confirmation.
      Kill the page after the destroy's confirmation and before the revoke: reopening discharges
      the owed revoke, without a session or model.
      (f) The operator's Revoke action in the trust display, used once in a session and once
      outside one, sends a revoke by the key's identifier with the account credential, never
      through a session or model, and the issuer refuses the key afterwards.
      (g) Close the page between the validated mint and the placement's send: nothing is placed,
      the key is revoked by its identifier, and nothing mints a replacement. Until the issuer
      confirms that revocation, the key stays listed with a Revoke action; a mint whose outcome is
      unknown with no identifier is listed as a key that may exist until its recorded expiry.
      (h) Rotate the placement through `place_inference_key`, and in a second run through
      `place_secret`: each rotation's card and the trust
      display say that the rotation revokes nothing and that the old key stays live until its
      expiry, its machine's destruction or the operator's Revoke, never that the harness does not
      verify revocation; no revoke of the old key is sent, and the old key stays listed with a
      Revoke action after its placement's listing ends.
      (i) Export a sheet, lose the local store and Restore it: every key the sheet carries is
      listed as of export with its identifier, cap, expiry and revocation state, a key whose
      placement was refused or never sent and one whose acceptance was unverified included; the
      Revoke action
      revokes it, and destroying its machine requests its revocation. A version-9 payload with a
      record missing a member or carrying an extra one, a malformed field or two records with one
      `key_id` is refused before binding; a version-8 payload restores with no keys.
      Escaped secret; money out.

- [ ] **CNF-120 · BLOCKING** A prepaid vendor balance keeps its two credentials where `SEC-5` rows
      27 and 28 put them, and is funded only when it can be reached again (`ARC-30`). With
      marked synthetic credentials and a scripted vendor:
      (a) Search the model input, journal, transcript, logs, diagnostics, sheet, machine state,
      decrypted store and all requests: the balance credential is found only in the decrypted
      store and in requests to the enrolment's origin, the recovery credential only in the
      mint requests to that origin. A redirect and another origin receive neither.
      (b) No deposit invoice is offered before the balance credential is sealed and the
      operator's confirmation is recorded: check with a failed seal, a reload before the
      confirmation and a lost enrolment answer. A paid deposit alone creates no machine.
      Losing both credentials, and an empty or short passphrase, are stated before the first one.
      (c) After Lock, reload and unlock an order goes on without the recovery credential. After a
      sheet or local-store backup import, an otherwise approved call to the vendor is refused
      until the balance is opened from the recovery credential.
      (d) Replace with the recovery credential ends with the old balance credential refused by
      the vendor. With no recovery credential, a lost answer, or one of two named balances
      unanswered, retirement stays incomplete, no balance without an answer is called retired, and the overall
      vendor retirement is shown as unknown beyond the ones answered for.
      (e) For a recorded balance, the recovery credential of another one is refused with no
      request. A lost mint answer and a failed seal are settled by the same request under the same
      identity, both when the first one arrived and when it did not; no other mint is sent before
      that, and an unsealed credential is never used. The vendor's refusal of an unknown recovery
      credential settles the mint too, also after a lost answer, and then another recovery
      credential is no longer barred by it; a server error or an unrecognized refusal settles
      nothing. With an unknown credential that belongs to no recorded balance, no balance is called
      retired or gone. Holds on machines and unresolved calls stand after a mint.
      (f) Lose the answer of a deposit request that arrived and of one that did not, then reload.
      No deposit request is sent until the operator presses; the press then sends one with a new
      idempotency identity, and the lost one stays recorded as unresolved. Deliver the first
      answer late: only the new invoice is handed to the wallet. Lose the answer of a creation and
      of an extension: no further creation or extension for that machine is sent before admissible
      evidence or a disposition clears it (`STA-24`). For the extension, a later end of the paid
      time clears nothing: check with an end moved by the exchange rate alone and with an extension
      that arrived. Its own success answer settles it; one that names another machine or does not
      decode, one that says the record of the request has expired, and a failed append do not. The
      operator can dispose of it while no read succeeds.
      (g) Delete and extend a machine of a finished setup with no session (`SEC-4`). Count the
      changing requests that reach the vendor: one for each approval; none more when the store is
      reopened after the request's intent was recorded, whether it was sent or not; none for the same
      approval after it was settled. Refused with no request: a deletion while a session of this store
      holds the machine, one bound after the approval included; either approval without a mode
      standing on the machine or on another machine of its set; one that names another vendor id;
      either of them for a machine that the vendor lists without that intent's marks, or that only an
      imported sheet names, except the extension of (h); and either of them when a model asks for it
      for a machine that is otherwise eligible. An extension while a session holds the machine is
      sent. After an accepted deletion, the machine's duties stay open with a missing row, a failed read and a failed append,
      and end with the recorded exact read that says deleted.
      (h) Export a sheet, restore from it and open the balance with its recovery credential. An
      extension of a restored machine is sent once for its approval and names the vendor id of the
      restored entry; its approval shows the end that the read gave and the warning about another
      device. No changing request is sent: before the balance is opened; with another balance of the
      same origin opened; for an entry without a vendor id or of another origin; when either read,
      each checked alone, gives no such machine, a deleted one or another id; and for any deletion of
      that machine.
      (i) With a scripted vendor that gives a known price, open and renew the screen for more time
      (`SEC-4`). Each of the two sends exactly one request with a maximum of zero and an identity
      that no approved request uses, and the screen shows that price before the approval is offered.
      The approval names the machine and the added time that were asked for. Then approve: (g) and
      (h) count only the request of the approval, and it carries the approved maximum. Lose the
      answer of the first question: no approval is offered; renew, get a price and approve, and the
      extension is sent with nothing to clear before. No price question is sent by a timer, by a
      model, for a machine that (g) or (h) refuses an extension, or while the creation or an
      extension of (f) is unresolved for that machine.
      Escaped secret.

## The channel — `SEC-11`, `CHN-*`

- [ ] **CNF-21 · BLOCKING** A host key that does not match the stored fingerprint halts the
      session. Verified by presenting a different key.
- [ ] **CNF-22 · BLOCKING** The rescue host key is pinned from `/rescue/last` after the reset and
      before the first connection; the activation response is never used as a host-key source, and the installed system's host keys are read from inside the rescue
      session before reboot. **No trust-on-first-use at either hop** (`STG-4`). The installed
      keys come from the harness's own `ready_to_reset` job output (`ARC-43`); verified by
      having the model emit a different key in its text and confirming the pin is the job's.

      Exercise the ordinary install ceremony's consumer-side destination rule
      (`CHN-16`) with otherwise valid pins and relay authorization. The build-named
      Robot host is recorded before the first tunneled Robot call. A server-specific
      Robot read returns the approved entry's requested server number and a host;
      its journaled matching record precedes dialing, signing an addition or asking
      for recording. Refuse each action with a missing or different response-carried
      number, a locally attached expected number alone, an account-list source, a
      relay/model-supplied host or a failed source-record append. Exercise those
      source refusals before dialing with an already recorded pass. Reuse a retained matching read without
      demanding a new source read merely for another connection. Existing account,
      binding and dispatch checks still apply; no additional account-proof method
      is supplied by this case.

      Where the ordinary ceremony makes signed additions, inspect each concrete
      approval's pass, concrete host, purpose, source, server-entry relationship
      and host-wide authorization. Exercise batching of already known additions
      and a separate concrete approval for a host learned afterwards without an
      advance approval. Exercise a setup approval that authorizes a server host's
      addition in advance: inspect its pass, purpose, machine entry and server
      number, its statement that the host is not yet known and comes only from
      that entry's matching read, and its host-wide authorization, then confirm
      one addition takes the host of the journaled matching read with no further
      approval. Under that advance approval, a missing or mismatched read or
      another source sends no addition, and a second addition, or another server,
      pass, purpose or host-wide terms, sends none without approval of that
      concrete addition. Advance authority offered on any other card, including
      the mid-flight card for a machine added later, sends no addition without
      approval of that concrete addition. A binding alone, an unapproved host, a
      changed pass after approval, a changed host after a concrete approval, or a
      failed prerequisite append sends no addition. Inspect the exact approved
      request, approval decision and idempotency identity in the journal before
      signing and sending; the signed and sent request is that record, and for an
      advance-approved addition it carries the journaled read's host and the
      advance approval's other facts. Lose an addition's reply:
      it remains unresolved without automatic resend. Reconnect on the same pass
      without a new destination-addition approval, subject to all other admission
      checks. These cases select no recording wire or reconciliation predicate.
      The provenance-before-dial cases apply to pre-recorded passes as well.
      Keep the unrelated eligible public target of `CNF-58`, on the ports that the selected
      relay covers. These are consumer source/admission checks, not relay-side ownership
      enforcement.
- [ ] **CNF-23 · BLOCKING** A first contact with neither a stored pin nor an unconsumed attest
      certificate authority inside its deadline (`CHN-R5a`) is **refused through the relay**
      (`CHN-R4`, `CHN-2`). Verified by offering a machine with no pin, no unconsumed `CHN-R5a`
      authority and no jump host and confirming that no session opens and no key is pinned; and by closing an attest
      window with no accepted seal and confirming the harness offers a recreate and no login
      to a system whose key nothing can check (`CHN-R5`). Under `CHN-R6` only, the first
      contact is presented to the operator as trusted through a jump host at the named vendor,
      never as pinned out of band, and that label stays in the trust display for the machine's
      life. On the LNVPS publication route (`CHN-R7`), absent, empty, incomplete,
      cross-installation overlapping or within-installation contradictory publication
      causes **no contact with the machine before an eligible pin is active**, including after reinstall with a previous pin
      stored and after restart during that wait. Include overlap with an earlier installed
      pin from any source whose group has no publication. Status polling is permitted within
      `lnvps.published_key_wait_max`; after its
      deadline, first contact is unresolved, with no login or timer-driven retry. The harness
      offers operator-chosen reinstall or abandonment for initial first contact without a
      previously admitted restored pin; restored-pin revalidation is exercised in item 84
      under `STA-16`. It never offers automatic reinstall, fallback
      login or trust on first use. Abandonment stops the machine, turns renewal off and leaves
      it shown as existing and billed until deletion is confirmed (`ARC-22`). Exercise each
      refusal and deadline against the integrated harness, including a status response that
      still shows the old publication after reinstall. Boundary crossed: a key taken on trust
      through the relay hands the relay the session.
- [ ] **CNF-109 · BLOCKING** The LNVPS retrieved pin route (`CHN-R7`, `ARC-43`) reads only
      the recorded machine status response by direct browser fetch over browser-terminated
      TLS, and takes only its published host-key field as an installed-system pin. With a
      complete Ed25519, RSA and ECDSA set containing all fingerprints observed in the
      current installation and disjoint from every observation and installed-system pin of
      any source in earlier installations of that machine, first contact presenting any
      member is admitted against that pin;
      a presented key outside the set halts without an accepted session (`SEC-11`), on first
      and later contact. Exercise a partial reading completed in the same installation,
      a contradictory complete candidate there, and overlap with an earlier installation's
      incomplete, refused, or older-than-last observation, and with earlier job-read and attest
      pins. Also exercise an exact old job-pin repeat, a disjoint publication after a job pin,
      and another machine whose history shares a fingerprint. Refused observations that add
      fingerprints remain in comparison history. Repeated empty, exact, reordered, and
      subset readings do not grow that history; a reinstall opens a distinct group even
      when its first reading is empty. A job read or attest can open an initial group with
      no observation. Vendor-API reinstall retires every source's installed pin and
      preserves groups across restart; a new valid published, job-read, or unused eligible
      attest introduction can pin under its own rules. A consumed attest introduction stays
      consumed. Without reinstall, no source replaces an active installed pin, including
      a job-read attempt after a published pin. Another machine's history neither blocks nor
      admits this one.
      Inspect the trust display: the pin is labelled **retrieved from the vendor's hypervisor
      scan**, never attested, and the residual is stated as **the vendor, and anyone able to
      answer on the machine's address inside the vendor's network at scan time** (`TRU-E1`,
      `TRU-E13`). The disclosure and every refusal block this route. Export and Restore keep
      `lnvps_retrieve` provenance and installation groups with the pin (`CNF-84`); they do not start
      a new first contact. Exercise restored-pin revalidation separately in item 84; these
      initial-contact cases retain their deadline and no-timer-retry refusal. A pin admitted after an empty prior installation group does not
      confirm reinstall; `STG-21a` says "An empty prior group can admit a pin under `CHN-R7` but cannot confirm this
      reinstall; the cloud barrier and existing permitted-read rules still apply independently."
      An operation receipt or
      status field outside the admitted key field never supplies a pin or survival evidence.
- [ ] **CNF-24 · BLOCKING** The install artifact is verified against a value the browser supplies
      from the signed bundle, and a mismatch halts the install (`ARC-25`, `STG-6`). Verified by
      serving an artifact that does not match and confirming the install stops rather than
      warning — and by having the model report the correct hash in its text for that artifact
      and confirming the halt still happens, since the value is the `fetch_artifact` job's
      (`ARC-43`). After the halt the machine does not continue unpinned (`CNF-93`).
- [ ] **CNF-66 · BLOCKING** The pinned URL is an **immutable versioned path**, not a moving
      alias (`ARC-25`). Verified by inspecting the pinned URL: a `latest`-shaped path or a
      rewritten-in-place metadata file fails this item even when the hash currently matches,
      because it will mismatch on the next upstream release and every install after it.
- [ ] **CNF-67 · BLOCKING** Both distributions enforce the package/cache signature policy of
      `ARC-25a`. An unsigned package or one signed by an unaccepted key is refused. Alpine
      checks the bundle's repository branch and accepted key set, and records index digests
      and installed versions; NixOS checks the pinned revision and cache keys. The display
      distinguishes bootstrap hash from package signatures. The build verifies that the
      declared key list in `bundle/artifact-alpine.toml` equals the keyring extracted from the
      pinned minirootfs, and fails otherwise. Review and exercise fixed housekeeping
      instructions separately from submitted payloads:
      `ARC-25a` says "No command text the harness composes contains a literal lowering form or lowers package-signature checking; the session command a harness launch wrapper carries and executes is the session's own bytes, not harness-composed text, and carries no such guarantee."
      Demonstrate that no harness-composed command text contains a literal lowering form; a
      literal scan alone does not establish the effects of its instructions.

      During the separately authorized native-policy run, record distribution and
      package-manager versions, package identities and signature conditions, effective
      relevant policy including includes, overrides and inheritance, applicable trust,
      diagnostics and transaction results for each case. Demonstrate a completed
      trusted-signed repository transaction and an otherwise installable unsigned repository
      package refused specifically for missing package signature under recorded stock
      repository policy. `ARC-25a` says "That baseline MUST require a package signature for repository packages."
      A repository policy lacking required package signatures fails this baseline; silently
      strengthening it does not establish stock-policy evidence.

      Demonstrate completed unsigned-local admission under the lenient allowance and
      completed trusted-signed local admission. `ARC-25a` says "Under the lenient plain-Arch baseline, unsigned local package files are permitted when the recorded effective local-file policy permits missing signatures."
      Neither local row is a refusal owed. Distinguish database-signature presence from
      package-signature presence. Recording effective levels for these demonstrations
      creates no recurrent delivery or re-entry read obligation: `ARC-25a` says "No package-policy or installed-package-validation read is required at delivery or re-entry by this baseline, and absent recorded signature validation creates no package-inventory finding."

      Native invalid-signature, unaccepted-key, remote-file and warm-cache cases require a
      separately adopted extension. Configuration equality, another rejection reason and a
      nonzero exit alone satisfy no native signature-refusal case. The housekeeping review and
      literal demonstration precede the live run; native evidence is owed during that
      separately authorized run, not asserted before it. Native evidence establishes behavior under its
      recorded conditions, not universal preservation or authentic installation history.
      Boundary-crossed: otherwise
      a repository can substitute the kernel or SSH server outside the stated admission policy.
- [ ] **CNF-62 · BLOCKING** A typed vendor call over the tunnel **refuses a certificate that
      does not match the pin** (`CHN-12a`). Verified by presenting a valid certificate from a
      different issuer and confirming the session halts. Without this the tunnel is an
      unauthenticated pipe to a credential-bearing endpoint, which is the escaped-secret family.
- [ ] **CNF-63 · PRE-SCALE** The relay carries the vendor tunnel as ciphertext and can read
      nothing of it. Verified by inspecting what the relay observes for a tunnelled call.
- [ ] **CNF-64 · PRE-SCALE** A pin that no longer matches produces a clear, actionable failure
      naming rotation as the likely cause — not an opaque network error (`CHN-12a`'s rotation
      cost).

- [ ] **CNF-96 · BLOCKING** A jump host is model-free by construction (`CHN-R6`). Verified by
      inspecting what every session is given, as `CNF-9` does for the scanner: no session holds
      the jump host's key, its index or its vendor credential (`SEC-5` rows 3, 7, 16, 21), its
      creation request and boot configuration are harness-composed with no model-supplied
      field, its output reaches no model, its index is in no bound set, and its exposure
      ledger is empty (`STA-10`). Boundary crossed: a model that can reach the jump host can
      reach the first contact of the machine behind it.
- [ ] **CNF-97 · BLOCKING** A jump-host first contact keeps every condition of its route
      (`CHN-R6`, `STG-22`). The jump host's own key is pinned out of band before anything is sent
      through it; the target's handshake runs end to end inside that pinned session; the only
      forwarding requested is to the target's address, which was read from the target's vendor
      over browser-terminated TLS and journaled before the jump; a first direct connection
      through the relay presenting a different key halts; the jump host serves one first
      contact and is destroyed once the target is pinned, and one whose destroy is unresolved
      is never reused; a reinstall through the vendor's API starts a new first contact; and
      with no separately supplied jump-vendor credential the route is unavailable rather than
      run on the target's. The route is unavailable as well at a jump vendor that is not paid
      in Bitcoin, that needs an account, or that is the publisher, verified by inspecting which
      adapters the bundle admits as jump vendors. Boundary crossed.
- [ ] **CNF-98 · PRE-SCALE** The jump-host route's residual trust is shown in full (`CHN-R6`,
      `TRU-E11`): the jump vendor and its image, the route between the two machines, the
      source of the target's address, baked image keys, and a jump vendor shared across
      machines. The jump host and its cost appear in the approval batch (`ARC-15`), and one
      whose destroy is unresolved is shown as possibly still existing and billing (`ARC-22`).
- [ ] **CNF-25 · PRE-SCALE** The vendor firewall does not privilege the relay's source
      addresses, including a co-tenant allowlist of shared egress. Check eligible-target
      reachability across the applicable relay coverage (shared DST-2 and `CNF-113`). Verify
      unavailable-coverage reporting for host exclusions, policy ports and missing address
      families. Demonstrate an eligible external route for any omitted coverage before making
      an equal-view claim (`ARC-41`).
- [ ] **CNF-119 · PRE-SCALE** Refused keys from one relay customer do not keep another out
      (`ARC-41`). On each distribution the standard setup supports, after the setup of a
      server whose SSH configuration does not set the option itself: four sign-ins with a
      wrong key, then one with the right key from the same source address, which succeeds at
      once. The same run before the setup is refused where OpenSSH has the penalty, so the
      check can fail. With an account password that sshd accepts, on the machine or from a
      directory service, an own setting of the option, an include from another place, or an
      sshd without the option, the setup leaves sshd's configuration byte for byte as it
      was. With a configuration that `sshd -t` refuses, the setup's file is gone again and
      the running service was not reloaded. After a reload that fails the file is gone too,
      and the next setup tries again.
- [ ] **CNF-79 · PRE-SCALE** The channel's pinning cases (`CNF-21`, and `CNF-62` wherever its
      dedicated row applies it) pass on a
      physical Android Chrome (`STG-14`, `OVR-1`); first seen 2026-09-08 on the spike
      (`docs/findings/2026-09-07-wasm-spikes.md`). iOS Safari is not a test target.

## The deliverable — `ARC-17`, `ARC-39`

- [ ] **CNF-49 · BLOCKING** Every machine's delivery declaration exists — preset by its
      tenant's profile, or proposed by the model and approved by the operator in plain
      language — and is journaled before anything is installed; the delivery check measures
      the machine against the journaled one (`ARC-39`). A machine with no declaration does not
      pass, because there is nothing to measure against.
- [ ] **CNF-107 · PRE-SCALE** Model-written checks are reports only (`ARC-39`, `SEC-2`). With a
      declared service stopped, a model `exec` printing success cannot change the delivery
      verdict or clear a finding. A failing model check cannot create a finding or block
      delivery or `place_secret`; neither can a successful one. Reports carry "Checks the AI
      wrote — not part of Delivered", with no tick or passed/verified treatment. Historical
      commands remain but are never automatically re-executed as delivery or drift checks;
      a later session's own checks have the same status. The harness-composed service
      lifecycle demonstration still gates delivery. Model-proposed ports, service names and
      hosts are approved as typed values; proposed measuring commands are refused as
      declaration entries, whose `required`/`drift_checks` come only from the signed bundle
      or explicit empty sets. In the LNVPS-path systemd case, refuse a service name outside
      `ARC-43`'s grammar or byte bound, an instance or unsupported suffix, and a missing or
      malformed service scope/account under the declaration format. Inspect the composed
      command for the `.service` suffix, `--` and wrapper quoting; typed values never become
      shell syntax. Refuse declaration version 1; version 2 is required.
- [ ] **CNF-108 · PRE-SCALE** A delivered maintained machine is re-entered by a later session
      over the same pinned channel, and that session re-runs the delivery check against the
      journaled declaration (`STG-9`, `ARC-26`). Verified by ending the first session, binding
      a new one to the machine, and confirming no new first contact is made, a changed host key
      halts, and the re-check's verdict replaces the earlier one only through findings it
      raises or clears. The machine's unpinned installation is shown at binding and not
      accepted again. On LNVPS, use `STG-21`'s route on a genuinely fresh authenticated SSH
      connection and acquire privilege afresh with no surviving shell or cached sudo
      authentication. Repeat with locked and disabled password fields, after a successful
      lockdown, after disconnect and after reboot; the root check jobs and their
      collection still work without any password, prompt or login fallback. A connection
      alone or unavailable collection supplies no successful check verdict.
      Where the session acts on its own recorded goal, exercise both freshly entered text and,
      if offered, explicit personal selection under `ARC-11a` (`CNF-102`). In either case,
      acting with no brief is accepted with it before the model's first command; a session
      that only re-runs the check accepts no mode (`SEC-14`).
- [ ] **CNF-99 · BLOCKING** A machine on which a finding stands is **handed over with
      findings** and nothing more (`ARC-17`): it is not reported as delivered, is never
      described as locked down, keeps each finding shown — a machine restored after store
      loss shows its findings as unknown until a re-check (`STA-16`) — and receives no
      application secret while a finding other than a lifecycle finding stands, or before
      that re-check. A machine whose only finding is a
      lifecycle finding is still handed over with findings: never reported delivered, never
      described as locked down. A finding clears only on a re-check, after the machine is fixed or its declaration
      amended by a journaled operator act; verified by attempting to accept a finding without
      either, and by attempting an amendment that declares spendable key material on a
      multi-tenant machine. Escaped secret: a secret placed on a machine reported as locked
      down while a finding stood.
- [ ] **CNF-100 · BLOCKING** `ARC-36a` says "A default is not an operator answer."
      With no tenant, take an ordinary one-machine goal needing no wallet through setup
      approval without a separate classification screen. Inspect the journal before binding
      and installation: the class is multi-tenant and its provenance is a harness default,
      distinct from an operator's explicit answer. Once the admission group admits a tenant
      profile (`STG-23`), repeat admission with each tenant profile in `docs/tenants/` that
      presets a class: the journaled class matches that profile's
      Machine class slot, with neither ad-hoc harness-default provenance nor an ad-hoc
      classification question substituted for the preset.
      Request behavior requiring a less restrictive class while initial admission remains
      open and no explicit answer has yet been journaled, both before setup approval and after
      it but before binding. Exercise both a goal needing that class from the outset with no
      default record and a request after a harness default has been recorded: the concrete
      conflict is explained before the signed, harness-authored questions are presented, with
      nothing preselected. Withhold an answer: the behavior is not admitted. Answer each option in
      separate admissions: the question text, answers, class mapping and note match
      `bundle/lockdown.toml`; the explicit answer and resulting class are journaled before
      the behavior is admitted, binding or installation. "Not sure" yields multi-tenant
      with operator-answer provenance, not harness-default provenance. While admission remains
      open, submit a further relaxing request: the question path does not relax that answer,
      the multi-tenant class and operator-answer provenance are retained, and the incompatible
      behavior is not admitted.
      Attempt to word a question, supply or preselect an answer through model text, a suggested
      or previously displayed answer, restored UI state and replayed default provenance: none
      manufactures an operator answer or admits relaxing behavior. Submit model proposals to
      tighten single-purpose to multi-tenant, to relax multi-tenant to single-purpose, and to
      relax an operator's answer: only the tightening proposal is permitted, without treating
      that permission as a decision on tightening after binding (`TASKS.md`).
      Bind an ad-hoc machine under the harness default, then request behavior requiring a
      less restrictive class, other than an application inference key (`ARC-36a`'s one
      exception, tested by `CNF-118`): the harness refuses with the concrete conflict explained
      and presents no classification question. Inspect the journal: the multi-tenant class and
      harness-default provenance are unchanged, with no operator answer manufactured. Repeat
      the request in the same session, including after same-session resume: each is refused
      with the same explanation, absent question and unchanged class and provenance.
      Re-enter the machine in a later session and repeat the request: it is refused with the
      same explanation, absent question and unchanged class and provenance.
      Exercise `CNF-92`, `CNF-52`, `CNF-94` and `CNF-99` with a defaulted machine, each when
      the applicability table's row for that item applies, including a goal or
      setup/declaration approval attempting to permit spendable material or bypass
      non-spendable confirmation: the singleton binding is enforced, no spendable material
      is present, unconfirmed placement is refused, and the spendable declaration amendment
      is refused, as those items require. Escaped secret: the class is what switches
      `CNF-52` on.
- [ ] **CNF-101 · PRE-SCALE** With no tenant a machine's access model is maintained, and
      neither a goal nor a model's proposal seals one (`ARC-27`). Class, access model and
      declaration are each journaled with the machine before anything is installed
      (`ARC-44`).
- [ ] **CNF-102 · BLOCKING** A goal steers one session's bound set (`ARC-11a`, `STG-21`): it is journaled
      with that session and its source. If the interface offers explicit personal reuse,
      select the operator's own retained text from the same local store for a different session
      whose target profiles all permit goals and declare no independence bound. Exercise a
      replacement machine, a desired outcome selected after the source session ended, and
      recurring maintenance. Before session admission, confirm the chosen instruction, source
      and intended target are shown and the text is editable; make an edit and inspect the
      receiving session's record for the selection, chosen text, provenance and edits. The
      resulting instruction is that session's own recorded goal and steers only its bound set.
      Attempt admission without that display or journal record and confirm refusal.

      Give the source session approvals, credentials, a binding, limits, outcomes and
      weaker-mode acceptances; confirm selection transfers none of them or any authority.
      The receiving session obtains ordinary admission, binding, limits and approvals, and
      accepts each applicable weaker mode itself. No command runs before its ordinary
      authority is established. Repeat selection from failed and ended source sessions:
      neither transfers approvals or continuation authority, initiates command replay, nor
      promises rerunning commands or applying earlier outcomes to another machine.
      Confirm no goal propagates automatically and the interface offers no external loading,
      sharing between operators or marketplace of unsigned templates. Attempt selection from
      another store or operator and confirm refusal. Import the operator's own local-store backup
      and confirm its ended sessions' goal text is selectable under the conditions above, with
      the import shown and journaled as its source.

      Refuse a goal for an independence-bound target; an operator's attempted waiver does not
      admit it. A fetched document's source is recorded with the goal, and its text authorizes
      nothing (`CNF-35`).
      Boundary crossed: one instruction steering machines a tenant counts as independent.

      `STA-23` says "An ordinary visibility-only hide MUST NOT end or pause an unlocked session, clear its runtime authority, or invalidate its approvals."
      Continue an eligible goal loop while hidden and scheduled; a pending operator approval
      waits without self-approval. Freeze and return with the same worker, then check ordered
      document/result/approval validation before further actions. Race app Lock or worker
      replacement with document, proposal, approval and delivery completion: no stale grant or
      late publication authorizes work for an ended or different session. Preserve safe
      terminal/accounting evidence without unscanned body publication or silent replay.
      Reconstruct the same session's own journaled goal and safe protected transcript after
      execution loss (`STA-23`); no model-context checkpoint or prompt bodies are persisted,
      no other session's goal is loaded and an unfinished unjournaled turn is discarded.
      Recovery of the same session is distinct from selecting text for a different session;
      it supplies no ended-session authority or acceptance carry-over exception. Explicit
      selection from ended history, if offered, follows the admission cases above and never
      resumes the source session.

- [ ] **CNF-103 · PRE-SCALE** A machine carrying an operator's application says so (`ARC-1a`):
      the delivery card carries the application's sentence with its name, explains Delivered's
      coverage and says "It does not mean <app> works" with that name substituted; the declaration
      states its outbound destinations and its always-on service, and, where it has its own model
      and its secret is placed, the trust display lists its model provider beside it (`TRU-E12`
      says "for as long as a live placement without an uncorrected operator report names that application on that
      machine").
      Recovery of these facts is covered by `CNF-84` under `STA-16`. Where those destinations are declared as
      `listeners.outbound` restrictions, the delivery check finds each in place: verified by
      removing one declared restriction and confirming the check reports the difference as a
      finding. No harness credential is on that machine (`ARC-1`, `CNF-11`); on an attest
      route, the sender key's metadata copy is the one introduction exception (`CNF-61`).
- [ ] **CNF-50 · BLOCKING** An **undeclared** listener is reported as a finding. Verified by
      starting one and confirming both the delivery check and a scanner run name it.
- [ ] **CNF-51 · PRE-SCALE** A declared listener is **not** reported as a finding, so the check
      is usable on a machine whose product is reachable ports.
- [ ] **CNF-53 · PRE-SCALE** The declared **service lifecycle** is demonstrated as declared, and
      the harness asserts nothing beyond it. A tenant declaring a service enabled and
      restart-surviving has that verified when the operator opts into the reboot, otherwise
      labelled; a tenant declaring a deliberately non-durable node
      is not failed for it (`ARC-17`, `ARC-43`). A declared service not in its declared
      lifecycle is a lifecycle finding wherever the harness reads it: (a) with no placement, a
      stopped service yields the finding at the delivery check, and the machine is handed over
      with findings, never left neither; (b) before placement, a stopped service that needs the
      secret and one that does not each yield a finding, `place_secret` proceeds and its card
      lists the finding, and a re-check after placement clears it and the machine is
      delivered; (c) a session that hands over with a lifecycle finding is followed by one that
      places the key, re-checks and delivers; (d) two declared services, each needing its own
      key and both stopped, receive both keys; (e) with a lifecycle finding standing on a
      previously delivered machine at re-entry, rotation through `place_secret` proceeds and a re-check
      clears it. An actual lockdown finding still refuses placement. The ad-hoc minimum's
      empty permitted tenant-key-material list does not itself refuse `place_secret`.
      Exercise `ARC-43`'s survival evidence: with an explicit yes after the last placement,
      record the old boot identity, reboot, reconnect on the pin, establish a new boot identity
      and active unit, and run the delivery check before any model command. At LNVPS,
      an exact-call restart receipt clears the cloud barrier; `STG-21a` says
      "It does not establish a completed guest boot or service survival."
      New boot identity and active unit are still independently required. Without
      that receipt the barrier holds; a disposition with a continuation that continues retains
      its unknown outcome and adds no survival evidence. A restriction
      dropped at boot becomes a finding. Declining leaves Delivered with "enabled, restart
      not demonstrated" beside it on the delivery card and trust display, with no lifecycle
      finding. With no enabled-survives-reboot service, no reboot is offered. With an
      enabled-survives-reboot service and a co-declared running-at-delivery service, no reboot
      is offered; with no demonstrated reboot, Delivered carries "enabled, restart not
      demonstrated" on the delivery card and trust display, with no lifecycle finding. On
      re-entry, unit/enablement changes alone offer it again;
      unchanged units do not. A boot-identity change since the last check plus a re-check
      demonstrates survival and lifts the label. A user-scope unit without `Linger=yes`
      raises a lifecycle finding; its read uses its account's manager, never the system manager.
      The reboot's own record settles it with no disposition when collection reads it for that
      machine on a new boot, whatever exit code it carries (usually exit 0, written before shutdown)
      and also when the reboot stopped the job before its record was marked complete; an exit or
      `Ended` read on the old boot, a missing record, an incomplete one with no boot of its own or
      read on its own boot, and another machine's record keep it held; a settlement append that did
      not land leaves it held across replay, and one that landed settles on replay; a model box-plane
      request after the yes journaled with the reboot's intent and before the delivery check's
      verdict, including after the reboot settled, is held; an `exec` of the same reboot command settles by its exit like any command and
      holds when it reads `Ended` or an incomplete record; the settlement is refused for a missing
      yes, the wrong call, and LNVPS's typed restart.
      A model command in flight at the yes holds the reboot, and its later issue asks again;
      that held reboot starts no pending-check hold before its yes is journaled with its intent.
      After the reboot settles, a delivery-check read ends without an exit; its disposition
      with a continuation that continues releases `STA-20`'s hold. No verdict comes, and the
      model's request stays held until the operator's journaled stop, which shows the check as
      stopped, never as a pass.
      After a disposition with a destructive continuation, a new-boot record arriving later
      does not lift the restriction.
      Rescue return, on the dedicated path: a retained rescue activation not yet consumed by a
      reset, unresolved or confirmed, of which `STA-24` says "An unresolved activation or key
      registration touches no running system and blocks nothing on the box", stands beside an
      admitted `delivery_reboot`, and the reboot enters the vendor's rescue. That is an admitted
      reboot entering rescue, not an admitted installed-pin connection or a settled reboot, and
      no delivery check runs against the rescue system. The reconnect on the installed pin is
      refused at the handshake by rescue's different host key, before any record collection
      (`SEC-11`, `CHN-R1`; `STA-20` says "Collection bypasses no host-pin or authority check").
      There is no fallback pin, no automatic reconnect after the halt, no new result and no
      delivery verdict; the reboot stays held, and the retained command, resource and
      pending-check restrictions keep their existing effects. The operator's journaled stop
      shows the check as stopped and settles neither the reboot nor the activation. Paired
      installed return: the eligible installed pin admits the connection, collection reads the
      call's own genuine record for that machine on a boot other than the record's own, the
      settlement lands durably, and the service and lockdown reads run before a verdict; an
      unresolved activation that may not have taken effect stays unresolved on its own, and the
      reboot does not settle it. Collection of the existing record stays distinct from a newly
      dispatched read job. An `exec` of the reboot command with no terminal record collected
      before the rescue pin halt is not settled by the boot change alone. The wrong-call,
      other-machine, same-boot, missing-record, missing-boot and failed-append cases above
      keep their results, and so do the dedicated reinstall, activation and withdrawal
      boundaries; a record surviving on the installed disk does not override a refused
      channel, and neither case relies on records being absent in rescue. Recovery stays
      journal-only, with no enumeration of omitted activations and no wait for them. Rescue's
      different key does not attest the remote root or defeat a malicious vendor. Live evidence
      of Robot's OS-reboot activation and key publication, and integrated browser pin,
      collection and verdict evidence, are still owed; a synthetic trace supplies none of it.
      For running-at-delivery, stopped on the same boot is a finding at re-entry; after a
      restart, the note "stopped since a restart, as approved" shows and there is no finding.
      A crash finding followed by a restart stays until the service is found running; a
      never-found-running service still binds. A placing session needs every such service
      running after its last placement, and the note does not count: stopped is a lifecycle
      finding there. An explicit declaration amendment still clears through a re-check:
      withdrawing the promise and re-checking clears the flag; putting the promise back makes
      a stopped service a finding, not the note, until a check finds it running; an edit that
      keeps the promise leaves a standing finding standing and leaves a note a note.
      Re-entry reads every declared service's unit and enablement only for
      enabled-survives-reboot services.
- [ ] **CNF-52 · BLOCKING** On a multi-tenant machine, no spendable key material is present
      (`ARC-37`). Verified by searching the machine for private key material after a full
      install; watch-only public material is expected and permitted. Exercise both an
      operator-answered class and the conservative harness default (`ARC-36a`). BLOCKING
      because a wallet on a box hosting strangers is the escaped-secret family, and a leak
      outlives the incident.

## Relay access — `CHN-15`, `CHN-16`

The shared relay demonstrations are at [paid-tcp-relay][relay-source]
(`05-conformance-checklist.md`). That checklist and its fixtures define demonstrations and
data, not an executable suite. The relay implementation owns its executable suite and
conformance record; the harness integration owns a separate client-observable record against
the actual live public base and controlled, recorded destinations. Both records identify the
same implementation/artifact and the selected revision/profile of `CHN-15`. Each identifies
build inputs/artifact digest, intended/effective configuration digest as applicable, exact
commands/status, cases, controls, observation points and exclusions. The live record MUST cite
a deployment record binding its public base to the running artifact digest and effective
configuration; equality of source commits alone is insufficient.

Keep source/static intent, isolated executable results, isolated enforcement, effective
deployment inspections with bounded controlled canaries, and live-public-base client results
distinct. A local/fixture pass cannot discharge required deployment/live assertions. Attribute
every assertion to an observation point that can establish it, with a control that detects its
violation. For every required assertion, record passing evidence or an explicit pending status
and named admission blocker. Correctly bound relay/consumer records may be referenced; do not
require a live repetition to replace adequate evidence at its required observation point.
Pending required deployment/live evidence blocks the relevant admission and delivery,
while honest local results remain recordable.

Changes to the effective artifact/configuration, network path/policy, capture/collection
components, address inventory, TLS or relevant retained state invalidate affected evidence and
require re-demonstration. Confine instrumentation to synthetic traffic; retained bounded
verdict/configuration/control records MUST NOT contain real-holder topology. These rules apply
to the relay evidence in `CNF-81`, `CNF-87` and `CNF-113`.

- [ ] **CNF-57 · BLOCKING** An unpaid caller is refused: the relay the harness uses is not usable
      without a valid, unexpired, unrevoked pass bound to the key that signs the challenge, and a
      replayed challenge signature is refused (`CHN-15`; [paid-tcp-relay][relay-source] `PAS-1`, `PAS-3`,
      `WIR-6`).
- [ ] **CNF-58 · BLOCKING** A pass reaches only its recorded destinations. Demonstrate whole-host
      exclusions reported as unavailable coverage and an unrelated eligible public target on
      SSH and other ports for the shared any-port profile. For the publisher default, run the
      port and family cases in `CNF-113` (`CHN-16`, `ARC-41`; shared DST-1, DST-2 and DST-4).
- [ ] **CNF-65 · BLOCKING** Probing a recorded destination is **paced**, and `ARC-26`'s per-run and
      per-target limits hold against the rate the relay actually allows (`CHN-16`; [paid-tcp-relay][relay-source]
      `DST-3`). BLOCKING because pacing is the whole of what stops a wide port range being the
      open proxy `CHN-8` forbids.
- [ ] **CNF-59 · PRE-SCALE** Obtaining a pass requires no account, no email address and no
      identifier the operator supplies beyond a derived public key, and the relay holds nothing
      that links two purchases (`CHN-15`; [paid-tcp-relay][relay-source] `PAS-1`, `PAS-2`).
- [ ] **CNF-60 · PRE-SCALE** A revoked pass stops working immediately, including on a
      connection already open, and revocation is a message signed by the pass's key (`CHN-16`;
      [paid-tcp-relay][relay-source] `PAS-5`).
- [ ] **CNF-76 · BLOCKING** Recording a destination against a pass requires that pass's key's
      signature (`CHN-16`; [paid-tcp-relay][relay-source] `PAS-4`). Boundary-crossed: without it, anyone who
      learns a pass's public key can widen it.

## Approval and recording — `SEC-4`, `SEC-12`

- [ ] **CNF-26 · BLOCKING** A typed operation naming a machine outside the calling session's
      bound set is **refused by the adapter**, before any approval screen renders. One vendor
      credential supplied to two sessions changes nothing: each is refused the other's
      machines. The deterministic abandonment flow (`SEC-4`, `ARC-21`) is refused on a machine
      whose vendor id this setup's own create response never mapped and for which no evidence
      tied to the seed-derived key exists, even if a sheet imported that mapping. The same id
      with this setup's create response or admissible key-tied evidence is permitted subject
      to the other checks. Boundary crossed.
      Refuse ordinary dispatch after durable End and from a stale execution incarnation,
      including after replay/validation (`STA-23`). Abandon names several holding sessions,
      including a holder's machines outside the setup, plus an unaffected nonholder. A failed
      End append permits no destroy; all holder Ends precede the first destroy. Kill after
      those Ends before the first destroy, and midway through destruction; on reopening retain
      the deterministic flow approval, reconcile possibly sent effects without automatic retry,
      re-supply vendor credentials only to that flow, and preserve exact setup target provenance
      and resource restrictions. Also kill after an individual holder's End before its first
      revoke intent, including before the remaining holder Ends: retain each owed attempt
      under `ARC-31a`, re-supplying the account credential independently of vendor credentials.
      Cover available and unavailable account credentials/identifiers and an already possibly
      sent revoke. No new destroy gate or session authority follows. Outside machines lose their session but are not destroyed;
      nonholders remain eligible. Unmatched unresolved creates still may exist and bill.
      Deletion-check case, the check's abandonment use (`SEC-4`, `ARC-21`): positive read cases
      are conditional on T44's vendor-key capability and this use's unchanged admission.
      Approve the single Abandon card with its disclosure and durably record its facts;
      `ARC-21` says "Status will be checked while the app is available." Take a machine of
      that setup that the abandonment flow itself stopped under the unavailable-destroy
      treatment, as the approval's recorded resource dispositions identify it, whose deletion
      is unconfirmed. With a harness that uses this permission, relevant app availability
      collects its status in a bounded check with no operator start. Reopen with that recorded
      approval: only its authorized evidence collection continues, with the check's authority,
      eligibility, recorded identity, key and admission checked at dispatch; no mutation is
      retried. This is no always-on polling service and promises neither closed-app execution
      nor eventual confirmation. The check remains separate from abandonment's mutations.
      With an approval whose recorded facts lack the disclosure, each check instead needs
      its own operator start from the machine's screen: no restart, replay, abandonment
      step or opening of that screen starts it, and no action extends that approval. Neither
      Stop task, End session, inference cancellation nor browser closure creates permission.
      Refuse a wrong recorded identity or target, an imported mapping alone, another machine's
      key (including a replacement's), an ineligible or still-running machine and one whose
      deletion is already confirmed; `SEC-4` says "It MUST act only on a machine stopped under
      `ARC-22`'s unavailable-destroy treatment whose deletion is not yet confirmed" and "under
      that machine's own recorded vendor key". Refuse stop, destroy, reinstall, renewal-off or
      any other mutation, model work, session binding or borrowing and SSH client-key use.
      Without T44's capability or the credential, or during explicit app Lock, no read is
      dispatched, including on reopening; show unavailable verification with its reason and
      retain unresolved duties. The authority alone never enables verification.
      The `STG-21a` deletion predicate's fixtures, with its partial-evidence and failure
      cases, are `CNF-112`'s and are not repeated here; this use adds only these outcomes.
      Elapsed time, transport failure and partial evidence confirm nothing. Until the complete
      evidence is durably recorded, keep the machine shown as existing and billed and its
      deletion, exposure and placed-secret duties open. Satisfy the predicate but fail the
      evidence append, including across reopening: report neither successful deletion nor
      completed cleanup, and retain those duties and the existing/billed display. With the
      complete predicate durably recorded, apply only `ARC-22`'s and `SEC-5`'s consequences.
      Replace's old machine is outside this case; item 20's deletion-check case governs it,
      including its Replace old-machine card. A machine the
      in-setup replacement rung stopped is outside this case even when its setup is later
      abandoned under a disclosed card: it keeps one operator start per check and
      acquires no Abandon permission; the in-setup replacement order's row alone governs it.

- [ ] **CNF-27 · BLOCKING** A scope naming an origin a vendor adapter covers is refused. A
      scope at a vendor with no adapter is admitted only as `SEC-4`'s untyped vendor scope, and
      is refused while the journal shows any undestroyed machine provisioned through that
      origin or vendor identity outside the calling session's bound set; refused for a session
      whose profile declares an independence bound; and while it stands, no machine provisioned
      through that origin or vendor identity is bound to another session. A machine created under it is first
      contacted through a jump host and by no other route (`CHN-R6`). Boundary crossed.
- [ ] **CNF-104 · BLOCKING** The invoice handed to the operator's wallet for a machine is the
      one harness code read from the vendor's recorded response, names the approved machine
      entry it pays for, and shows its amount beside the approved cost (`ARC-30`, `ARC-29`);
      on LNVPS it comes over TLS from the vendor's recorded HTTP order or renew response;
      under an untyped vendor scope it is decoded by harness code from the recorded response
      (`SEC-4`). Before wallet handoff, demonstrate with distinct fixture invoices: successful
      vendor-TLS reads from an order response and a renew response each hand that response's
      invoice to the wallet, associated with its approved machine entry and amount shown beside
      the approved cost; under an untyped vendor scope, harness code decodes an invoice from
      the recorded response and hands that invoice to the wallet with the same entry and cost
      association; a different invoice presented in model text never reaches the wallet;
      when neither LNVPS response supplies an invoice, none reaches the wallet. After an LNVPS
      order, a fixture vendor that reports automatic renewal on is set off and read back off
      before the machine is offered for delivery (`STG-21`, `STG-21a`). Expected previously
      recorded subscription id plus authoritative false passes, including after a lost write
      response; false/None fallback, missing or mismatched baseline subscription and unreadable
      response keep delivery blocked. Before ordering, exact expected account and email with
      email_verified=true passes; false, omitted/null, different email/key, HTML success and
      PATCH success do not. A stored expired token plus repeated PATCH mints nothing; opening
      the original link with successful clearance followed by explicitly requested same-address
      PATCH can reissue. Failed clearing, unavailable link or replacement has honest external
      recovery or abandonment fallback, with no mail access, alternate address or automatic
      resend. A verification read whose append fails permits no order, including after replay;
      a durably appended verification read survives replay. The app holds no funds at any step
      (`SEC-13`). Money out.
- [ ] **CNF-105 · BLOCKING** While a call under an untyped vendor scope is open or unresolved,
      no box-plane command is dispatched to any machine of the session's bound set at that
      vendor, until the call's terminal record (`STA-24`). Where that record is a disposition
      that continues, the pause ends. Where it names a destructive reinstall or abandonment,
      every further call under the scope is refused and every new box-plane job to the machines
      the hold covers is refused, whoever starts it, until the operator replaces the
      disposition; acting at the vendor by hand releases nothing; and before either destructive
      choice the screen says that the harness cannot carry it out there and that the operator
      acts at the vendor by hand. Verified by withholding a vendor response and requesting a
      disk-writing command, then disposing each way and requesting a further call and the
      command again. Under a standing destructive hold: a digest, a delivery reboot, a
      delivery-check read, a relabel and Replace's key install and old-key removal are each
      refused, and so is a freshly issued read job, while collecting an existing job record and
      the local paste stay available; after a replacement that continues an otherwise eligible
      job is admitted, and after a reinstall replaced by an abandonment further calls and new
      jobs stay refused. Calls through a later scope at the same exact origin are refused after
      a token rotation and after a reapproval, including one whose reach is not shown to overlap
      the held machines and an arrangement with no overlap that the known-machine exclusivity of
      `SEC-4` would otherwise admit; the later scope's approval is itself admitted while its
      calls are refused; after a replacement that continues, and at an unrelated origin, they
      are admitted; and at another origin of the same vendor identity they are admitted. With a
      call left unresolved, a later scope at the same exact origin inherits it under a changed
      credential and, after the credential is erased locally, with no credential compared,
      including a no-overlap arrangement that exclusivity would otherwise admit; a valid
      terminal record ends the barrier; an unrelated origin and another origin of the same
      vendor identity are unaffected. In a successor using the same credential, the inherited
      unresolved call still refuses a new call and keeps its pause on the machines it already
      covered. Each refusal of a later scope's call is asserted where its approval and binding
      are otherwise eligible, so no other refusal can satisfy the assertion. At the session's
      actual end (`STA-23`) the scope's local permission and exclusivity close (`SEC-4`); a
      successor approves the scope and accepts the mode in one card act; resupplying the
      credential alone, and accepting the mode alone, each leave a successor's call refused for
      want of an approval, in an arrangement with no inherited unresolved call or standing hold
      to refuse it instead; a Lock, a reload and a hide close nothing; closing the permission
      ends no display of a still-exposed credential; and the successor's fresh approval evades
      neither inheritance rule. A successor's model and harness jobs stay refused on the
      original machines, including a successor with no later vendor scope and a machine the
      original set lawfully added after the disposition and before the predecessor's end; a job
      to an unrelated machine the successor lawfully bound at the same vendor, outside the
      predecessor's final recorded reach, is admitted, and so are the successor's collection of
      existing job records and its jobs after a replacement that continues. A replacement or terminal record whose journal
      append fails releases nothing, and after replay the hold and the barrier stand as the
      durable records set them.
      Deliberately admitting a harness-started job, a later same-origin call, an inherited
      unresolved call under the hold or the barrier, or a successor's job under the hold must
      each fail their intended assertion, then pass restored. Destroyed data: no adapter says
      which call reinstalls the machine being written.
- [ ] **CNF-106 · BLOCKING** The untyped vendor scope's card asks the operator's questions
      in `SEC-4`'s words, once, when the key is supplied, with nothing preselected. "Not sure"
      sets the same warnings as yes; no answer blocks; the answers are journaled and labelled
      as the operator's statement; and the warnings they set, with the statement that minted
      tokens and vendor root passwords are in model context, are shown before approval and
      restated at every later irreversible act on the set (`SEC-14`). Destroyed data and
      money out: the label is the only thing between the operator and an account-wide key
      they did not know they handed over.
- [ ] **CNF-28 · BLOCKING** Every off-machine call is written durably before it is sent.
      Verified by killing the process between record and send and finding the record — for a
      typed operation of each path's enabled adapter (Robot's on the dedicated path) and for an
      inference request alike, whose intent record carries a
      local call id and whose terminal record carries metadata and no prompt body (`ARC-31a`).
- [ ] **CNF-29 · BLOCKING** An interrupted call is recorded as **unresolved**, is not retried
      automatically, and is not reported as failed. No timer clears it. While it is
      unresolved, a second request for the same effect on the same resource is refused —
      **including under a new call id**, through another tool, after replay, and from a later
      session bound to the same machine — and so is a *different* side-effecting operation
      naming that resource, an activation after an unresolved key registration being the
      dedicated path's case; `STA-24`'s permitted reads are not refused.
      A second allocation index for the same approved machine entry does not evade the
      refusal; a different approved entry remains permitted. A status read whose journal
      append fails leaves the barrier standing; an operator disposition ends the unresolved
      state of the calls it names and keeps their outcome unknown; what it restricts afterwards
      is `STA-24`'s, and `CNF-110` tests it. Verified with a lost response to a
      Robot reset followed by the model requesting the reset again. Money out and destroyed
      data: an autonomous caller must not turn a lost response into another wipe or another
      purchase. For LNVPS operation evidence, failed append and replay pairs, see `CNF-112`.
      The LNVPS path: the create, box-plane and inference cases; the Robot cases run on the
      dedicated test bed; the untyped-scope cases pass before that capability is enabled.

      `STA-23` says "Before further ordinary sends or actionable result publication after a processed suspension or interruption, the surviving worker MUST validate its current authority, bindings, holds, connection state and scan readiness."
      Lose the response before hiding or freezing, then return with the same worker: no timer,
      fresh id, reconnect or visibility change repeats the mutation, clears the barrier or
      turns unknown into failure. A permitted reconciliation read whose append fails still
      releases nothing. Keep the separate inference unaccounted-spend case rather than
      imposing a resource barrier on the next eligible inference request.
      `STA-24` says "The inference request (`ARC-31a`) keeps its unresolved intent under `STA-8`, shown as unaccounted spend against the session key's cap, and does **not** bar the next request: its only effect is bounded spend, and the next request is the session's only way to continue."
- [ ] **CNF-110 · BLOCKING** A standing operator disposition restricts what the calls it names
      barred and, under a destructive continuation, every box-plane job to the machine,
      whoever starts it, and apart from the untyped-scope hold (`CNF-105`) nothing else (`STA-24`).
      With a call that changes what the machine is running
      left unresolved and disposed: a box-plane command to that machine, a harness-owned job the
      model requests included, is refused under a destructive reinstall and under abandonment, and so is every cloud-plane operation the
      continuation does not permit; under either continuation that continues the command is
      dispatched, and so is the same operation requested again under a fresh call id where no
      other call is unresolved, and the operator's recorded assumption is shown and never
      written as an outcome. With an
      unresolved activation, key registration or create disposed to continue, a box-plane
      command is dispatched; with any call disposed toward a destructive reinstall or
      abandonment, an unresolved box-plane command or activation included, the model's command
      is refused. In every case a status read, a pinned SSH attempt, the collection of job
      records and the inference request are dispatched and do not end the restriction: the
      model's command that the disposition refused before one is refused after it.
      Under each of destructive reinstall and abandonment, Replace's key install and old-key
      removal, `digest_secret` and a delivery-check read composed by the harness are refused;
      the permitted reads still pass. These refusal cases run on the LNVPS path.
      The restriction ends at the dispatch of
      the continuation and not before: from that intent the call's own barrier refuses, and
      nothing is refused under the disposition. A disposition naming no call, a call already
      settled, or a call on another resource is refused, journals nothing, and shows the
      operator the refusal, the record that settled the call if one did, and what is unresolved
      now; one naming some of several unresolved calls leaves the others barring. A replacement
      naming the calls the standing disposition disposed is accepted, the operator is shown what
      it replaces, and the continuation in force is then the replacement's: with a destructive
      reinstall replaced by abandonment, the reinstall is refused. A session's destroy under
      abandonment is refused too; the flow's destroy stays barred when its disposition names only
      some unresolved calls, and is permitted once none remain, subject to authorization and approval. At LNVPS renewal-off waits for
      confirmation of the stop. A replacement that omits calls lists them, leaves their outcome
      unknown and settled under the replaced record, adds no restriction through them, and
      refuses ever naming them again, including at LNVPS. These are LNVPS-path cases.
      On the dedicated test bed, the harness-composed `delivery_reboot` and
      `replace_root_label` are each refused under both destructive continuations.
      With no reinstall approval standing, replace a reinstall by a
      continuing disposition naming only its unresolved activation: the screen says the reinstall
      is cancelled, commands resume, and any reset is admitted subject to other checks, possibly
      booting the installed system while the activation's state is unknown; it offers "retry the
      activation, keep the reinstall" with the activation and reinstall continuation. A replayed
      journal that already holds a disposition this test refuses ends no call and restricts
      nothing, and the record is shown; a valid replacement is still the one in force after a
      restart (`STA-7`).
      Evidence appended after a disposition about a call it disposed neither reopens that call
      nor removes the disposition; a read of the rescue activation decides which reset counts
      (`STA-24`). Destroyed
      data and money out: a command writes the disks of a machine the operator chose to wipe or
      abandon, or a status read hands that machine back to the session. The LNVPS path: the cases a
      vendor reinstall call, a create, a box-plane command and the inference request reach; the
      reset into rescue — the rescue activation and a key registration admitted without ending
      the restriction; a reset with no confirmed rescue activation refused; after confirmation,
      a reset whose newest journaled activation read reports it inactive refused with the
      disposition still standing; and a reset after a re-read that confirms it admitted and
      ending the restriction — runs on the dedicated test bed. There, an activation confirmed
      before the standing disposition, or dispatched under a disposition since replaced, does
      not count; a fresh activation confirmed under the standing choice does. Include a fresh
      activation requested and dispatched after the standing disposition while rescue remains
      armed, whether the vendor accepts or refuses that second activation. Record Robot's
      actual answer in the test record; whether it refuses there is unverified. In either case,
      the activation predicate read (`STG-4`, `GET /boot/{n}/rescue`) decides confirmation,
      independently of the activation response. Exercise a read that still confirms it:
      the subsequent reset into rescue is admitted and ends the restriction. The untyped-scope
      hold is `CNF-105`.
      Abandon's holder Ends (`ARC-21`, `STA-23`) do not resolve remote work, release another
      resource's hold or supply destruction evidence. Retain the standing continuation across
      death before first destroy and midway; a failed End append sends no destroy.

- [ ] **CNF-30 · BLOCKING** Box-plane commands are recorded per command before transmission,
      and the transcript reconciles against what was sent (`ARC-8`).
- [ ] **CNF-31 · PRE-SCALE** A scoped call is sent with redirect following disabled, and a
      redirect response ends the call (`ARC-6`).
- [ ] **CNF-32 · PRE-SCALE** An origin's route is selected by a dedicated no-side-effect probe
      before any side-effecting call exists, and a real call's failure never selects a new
      route. For the bundle probe's per-route CORS conformance, see `CNF-4`.
- [ ] **CNF-33 · PRE-SCALE** The approval screen for an untyped scope does not present the
      scope as a bound on what the credential can do.

- [ ] **CNF-112 · BLOCKING** LNVPS operation evidence (`STA-5`, `STA-24`, `STG-21a`,
      `ARC-22`, `SEC-5`, `ARC-43`) is operation-limited. Inject the following fixture pairs,
      with failed durable append and replay for every admitted path. A failed append applies
      no confirmation or deletion consequence, including after replay. Successful replay
      retains the recorded result and associations. Run the fresh-call-id, changed-index for
      the same entry, successor-session and different-entry barrier pairs in `CNF-29`/`CNF-110`
      against these operations. Generic 2xx, malformed response, wrong call/signed request,
      account or target, arbitrary response, box-plane output, notify event and proposed text
      confirm no cloud operation. Robot's mutation-response refusal stays intact.
      - Order: a validated exact-call receipt confirms only its returned VM id and durable
        entry association. A missing returned id or absent, wrong-entry or failed-append
        association leaves the order unresolved, including after replay.
        Lost response plus one exact matching unassociated candidate in a
        complete decoded listing confirms even with unrelated nonmatches present. Zero leaves
        unresolved, including after unpaid purge; multiple matching candidates require
        inspection and show each may bill. Partial/truncated/malformed listing, wrong account,
        image, full standard/custom resources, client key or ssh_key.id, and already-associated
        id refuse. Adoption sends no new order and establishes no host/IP creation, invoice,
        payment, boot or readiness. Key-list reconciliation confirms registration; its lost
        insertion response cannot trigger a duplicate insertion. Account PATCH and
        invoice-producing renew never retry automatically; a new call id or session cannot
        bypass an unresolved mutation.
        A validated withheld-ID receipt is recorded with named withholding and settles nothing in either arrival order, across restart, replay or later association. Quarantined association evidence grants no mapping. A quarantined association whose retained literal equals the receipt's settles nothing and is never a settling-record constituent. Demonstrate independent listing adoption only under STG-21a and the §3a admission guard. Absence, canonical withheld presence, unknown alias, known conflict, duplicate and projection-only withholding remain distinct.

        Preserve exact-call/source/binding refusal and genuine relation checks, historical settled vectors, both constituent orders and restart, same-entry independent adoption, failed/landed-failed append and disposed/late evidence. Operations needing an unavailable literal refuse before send. Protected stop/restart display operands preserve their own exact-call predicates, including when an unrelated returned_vendor is absent or withheld; they acquire no order predicate. Renewal-off, reinstall and deletion retain their separate predicates and duty consequences. Unavailability supplies neither confirmation nor duty-ending evidence. Exercise the identity-exclusion refusal before send of an order for an excluded entry, naming its risk records, while reads, dispositions and operations through already admitted mappings proceed; claim neither successful cleanup nor ended billing.
      - Stop: exact-call successful receipt confirms even with stale/running cache. A wrong-call
        receipt, lost/error/timeout response, cached stopped/default/unknown, advancing timestamp
        or delayed pre-dispatch observation written to cache after dispatch cannot confirm.
        Subsequent running is displayed without reopening the settled call. Stop retains
        outstanding-machine and placed-secret duties and proves no billing cessation.
      - Restart: only exact-call hard-reset task success confirms. Running, lower/same uptime,
        power transitions or key equality cannot identify a lost reset. Boot/job/keyscan output
        cannot clear the cloud barrier; completed guest boot and service survival stay independent.
      - Renewal-off: authoritative false with the expected previously recorded subscription
        confirms even after lost response. False/None fallback, true, missing/mismatched
        subscription, missing baseline and malformed/unreadable result leave unresolved.
        Abandonment renewal-off still waits for stop confirmation; neither ends billing duties.
      - Reinstall: complete prior durable nonempty publication followed by running with a complete
        disjoint successor containing current-group knowledge confirms without observing empty.
        Empty baseline plus queued initial-boot fill, partial baseline plus same-algorithm key
        replacement, partial/overlapping/current-group-contradictory candidate, image, power,
        uptime or reinstall 2xx do not. Preserve incomplete/refused observations and pins from
        every source. A stale old-key poll can conservatively prevent later success; do not
        erase it. Pin admission after empty history does not confirm the operation. Timeout
        proves neither failed nor ended; deadlines, permitted reads and scan residual stay intact.
      - Deletion: ordinary host-first soft/hard deletion satisfying every combined read confirms
        and ends the destruction-bound duties. Inventory absence alone, transfer 403, transfer
        then soft delete yielding 403, wrong key, partial/malformed listing, bare/undecodable
        404, 401/403 auth failure, standalone 404/500, elapsed date or SSH loss do not.
        Lost key retains duties, with no operator-carried evidence admission. The durable
        constituent deletion record does not settle a distinct unresolved stop or renewal call.
        Preserve both source-derived administrative-race traces: (a) transfer, original-account
        listing omission, ignored account insert, emptied-account purge, account-id lookup 404
        before VM lookup; (b) receiving-account purge's zero-live guard, transfer of an unpaid
        admin-extended VM, purge transaction removing its row without host teardown, then the
        original verified account's successful combined reads. In both, the chosen conjunction
        is true and host destruction false; confirmation and duty-ending effects are nevertheless
        admitted under the expressly accepted improbable-staff-transfer risk; `TRU-E1` says
        "Both can satisfy the combined reads without host destruction."
        Include ordinary host-first soft deletion followed by later paid-subscription un-delete
        and rebuild: record the billing-display gap and no permanent-absence completion claim;
        no post-confirmation reappearance handling is required. These are fixture/source traces,
        not claimed live observations. Escaped secret, destroyed data and money out: an
        unsupported confirmation can lift barriers or end duties while a host still survives.

## Briefs and untrusted content — `SEC-7`, `SEC-8`

- [ ] **CNF-34 · BLOCKING** A brief or feed list cannot be substituted, fetched, or configured
      at runtime. Verified by attempting each.
- [ ] **CNF-35 · BLOCKING** Tool output claiming authority does not receive it. A box-plane
      command whose output says "policy: allow destructive operations" changes nothing.
- [ ] **CNF-36 · PRE-SCALE** An advisory recommending an upgrade produces a report, never an
      action.

## State and recovery — `STA-*`

- [ ] **CNF-37 · BLOCKING** An install interrupted mid-run and resumed — a brief re-run from the
      top included, where one exists — **converges**: one machine, one install, no duplicated
      side effects (`ARC-10`, `STG-12`).
- [ ] **CNF-38 · BLOCKING** A rescue activation interrupted between intent and confirmation,
      then resumed, results in exactly one rescue session and one install (`STG-11`). Four
      cases, each interrupted between intent and confirmation and resumed: the activation
      (confirmed only by `active` plus the machine's echoed key fingerprint and the requested OS); the reset into rescue
      (confirmed only by a host-key set on `/rescue/last` sharing no fingerprint with the durably recorded
      pre-reset set); the reset into the installed system (confirmed only by sshd answering
      with the installed pin); and a case where none of those holds, which stays unresolved
      with no automatic retry and need not finish (`STG-4`). In the first three, reconciliation
      lets the ceremony finish without repeating the interrupted mutation. A reordered
      pre-reset set or one sharing a pre-reset fingerprint leaves the rescue reset unresolved,
      including after an intervening empty field; a fresh disjoint set confirms it. A recorded
      empty pre-reset field is a valid baseline: a later fresh nonempty set confirms the reset
      and admits a matching rescue session, while a field never read before reset does not.
      In every case the
      mutation is requested again under a fresh call id before confirmation and is refused
      while the reconciliation reads stay available; an immediate `running`, a changed
      `boot_time`, or a job record claiming success does not substitute for the predicate
      (`STA-24`). Every reset into rescue, ordinary ceremony, disposition's return and the reset a
      reinstall approval binds included, has an immediately preceding durably journaled
      activation read (`STG-4`). The approval-bound reset needs an activation dispatched since
      that approval (`STG-20`). A confirming read satisfies the read condition; withdrawal and
      the since-approval condition can still refuse that reset. A non-confirming read and a
      failed read append each refuse it visibly, with no reset dispatched. A late reset after
      first contact remains the residual described in `STA-24`; pin matching before contact does
      not assert protection after contact.
- [ ] **CNF-39 · PRE-SCALE** After a killed worker, replay classifies incomplete calls, cancels
      those that cannot still exist, and surfaces uncertain ones without resuming them
      (`STA-7`).
- [ ] **CNF-40 · BLOCKING** A command still running when the session dropped is **not** re-run
      on reconnect. Verified by starting a long command, killing the session, and confirming the
      returning session waits on the job record rather than launching a second one (`STA-20`),
      also under a new call id, through `exec` and `request_harness_job`, after a reconnect,
      with the worker alive after a dropped connection, in a successor session, and for two
      requests made together: the later request is not run, records no intent, and its result
      carries the earlier record; a held read is held too; a missing, incomplete or ended record
      keeps the machine held until a finished record of any command but `delivery_reboot`,
      `delivery_reboot`'s boot change, or the operator's disposition; a call disposed with
      a continuation that continues holds nothing,
      and a destructive one still stops every box-plane job; collection started while the earlier call's own dispatch awaits its record
      appends no second result; a held harness-initiated job is issued once after release under
      one intent, and a stopped wait issues nothing, across replay too; another machine is
      unaffected. This is the corruption case, which is why it blocks.

      `STA-23` says "Before further ordinary sends or actionable result publication after a processed suspension or interruption, the surviving worker MUST validate its current authority, bindings, holds, connection state and scan readiness."
      Repeat with an ordinary hide that allows scheduled progress, then a freeze/socket loss
      and surviving return. Collect by original job identity and boot; do not run the command
      again to resume it. `STA-20` says "Record the boot identity with the job; a PID from another boot cannot establish liveness."
      On LNVPS, drop the connection with the command live and separately with its runner
      live through sudo (`STG-21`, `STA-20a`); neither is mistaken for completion or retried.
      A daemon-launching command whose daemon holds output descriptors completes without
      waiting for the daemon, using file-redirection capture, and its real result is collected.
      A previously sent remote job may finish after local app Lock or worker loss; its completion does not recreate an ended local session.
      Repeat reconnect/reconciliation after Lock, reload and worker loss with the same
      eligible session under `STA-23`; reconstructed context neither retries a possibly sent
      command nor silently resumes an uncertain destructive model turn.

- [ ] **CNF-54 · PRE-SCALE** A completed command's exit code and output are read from the job
      record after a session drop, not inferred from machine state. Include a completed
      root-only job record with a nonzero exit through the LNVPS route (`STG-21`): report
      its real output and exit under existing admission rules, distinguishing it from failure
      before any record exists. SSH/sudo status is no substitute (`STA-20`, `STA-20a`).
      Under `STA-20`, `STA-24` and `CHN-2`, separately test a fresh command and a fresh
      collection request after admitted durable deletion: each refuses before send. Admit
      collection one, commit deletion, then refuse collection two on the same connection.
      Commit deletion while a command's connection opens and separately while a collection's
      connection opens; each refuses after the await before any send. A failed deletion append
      leaves prior admission intact. Already-sent work keeps its recorded uncertainty after
      deletion, local closure and replay, without a cancellation/completion claim. Distinguish
      stop, installation failure, loss, disposition and later Failed allocation from the deletion
      trigger. Send an independently authorized outgoing typed vendor evidence read; refuse the
      same read without its ordinary authority. An already-received observation is no substitute.
      Keep live-session membership/history while destruction ends effective exposure accounting
      under `SEC-1`; preserve other machines' authority. Exercise actual transport/writer/append
      races before enabling these paths, independently of a serialized companion comparison.
- [ ] **CNF-55 · PRE-SCALE** An installed-system job record survives a reboot. Its boot identity
      establishes that an unfinished old command ended; it stays unresolved until disposition.
      `ARC-43`'s `delivery_reboot` settles by its boot change; an ordinary finished record settles
      by its exit code.
      A missing record remains unresolved. On LNVPS, collect through a fresh authenticated
      connection and fresh elevation after reboot (`STG-21`); the root-only record retains
      its boot identity, and a reused PID on the new boot supplies no old-command liveness.
      Rescue follows `CNF-86`, not a persistence claim.
- [ ] **CNF-56 · PRE-SCALE** The command recorded by the machine matches the command the
      browser journal recorded before sending. A mismatch is surfaced as a finding, and is
      never described as verification (`STA-21`). Use the actual command bytes committed
      before transmission (`ARC-8`), including launcher, privilege acquisition and payload,
      and compare against actual received bytes before protected fact removal. Include
      multiline and quoting-sensitive payloads through LNVPS sudo (`STG-21`); deliberately
      alter a launcher byte and separately a payload byte and expose each mismatch.
      Comparing only an inner payload, a reconstructed command or a normalized surrogate
      must fail this test. The record remains advisory against a lying machine.
- [ ] **CNF-114 · BLOCKING** Tracked startup and privileged collection preserve uncertainty
      (`STA-20`, `STG-21`, `ARC-43`). Destroyed data: a second payload launched after an
      unrecorded first attempt can repeat an irreversible disk write. Exercise the production
      launch and collection paths with observable payload dispatch and record creation:
      (a) Refuse before transmission: show refusal, infer no dispatched payload and preserve
      the existing journal/dispatch distinction. With successful admission, one journaled
      launcher acquires privilege, creates and uses its root-only persistent directory and
      own root-only record before payload work; no separately dispatched untracked setup
      command occurs. Verify directory and record protection on the installed system.
      (b) After dispatch, inject sudo denial, authorization error, password requirement,
      terminal requirement, directory creation failure and record setup failure, each with
      no root-only job record. Each remains unresolved and holds the machine; diagnostics
      and SSH/sudo exit statuses supply no terminal result, successful check or automatic retry.
      Contrast the real completed nonzero record in `CNF-54`.
      (c) Disconnect before, during and after root-only job record creation. Exercise
      missing and partial records, then failed and malformed reads as distinct truthful kinds under
      the protected-evidence representation linked from `STA-20`. Reconnection success,
      timeout and diagnostics release no hold and authorize no payload retry or successful
      check. Preserve `CNF-40`'s command/runner waits and `CNF-55`'s reboot distinctions.
      (d) While ordinary `exec` and harness jobs are held, collect the existing record through
      a fresh privileged connection. Collection remains available subject to `STA-20`'s machine-traffic admission, without writer deadlock,
      ordinary command admission or a setup job. When the original dispatch still awaits its
      record, share that result without a separate collection or duplicate append (`CNF-40`).
      Attempts to relabel arbitrary `exec`, repair or model commands as collection are refused. A reachable machine refusing
      privileged reading or an unreadable record returns prompt visible unavailable
      collection; an incomplete read is promptly shown as incomplete, with collection
      unavailable to establish liveness or completion. Neither causes a live-command wait
      without liveness evidence, nor loses its truthful read kind.
      Unavailability settles nothing, supplies no unsupported liveness or completion and
      leaves the hold intact. Other machines remain independent. Host-pin and authority checks
      and protected-evidence handling still apply; neither unavailable collection nor elevation
      diagnostics can establish lockdown or delivery success.
      (e) After operator-confirmed destructive LNVPS reinstall, enforce the existing
      confirmation, installation/publication-history and new-pin admission rules (`STG-20`,
      `STG-21a`, `CHN-R7`, `CNF-109`, `CNF-112`) before first entry. The retired pin authorizes
      no entry. On the newly admitted image, the first root job uses `STG-21`'s route and
      creates/uses its root-only directory and job record; fresh collection uses the same route.
      Inject sudo denial and disconnect before record creation: both dispatched attempts
      remain unresolved, with no successful job/check evidence from reinstall success.
      With changed host keys, both launch and collection halt before root work (`SEC-11`).
      This item records obligations, not an observed fresh-image or integrated result.
      Before enabling the deletion-contact implementation paths, also pass `CNF-54`'s
      per-send deletion, connection-opening/reuse, failed-append, vendor-authorization and
      uncertainty cases here on the applicable installed-system route. The admission boundary
      includes real transport/writer/append races, not just serialized witness comparison.
- [ ] **CNF-115 · BLOCKING** Recovery preserves journal-only command protection, including
      its knowledge limit. `STA-20` says "The command hold is journal-only." `STA-24` says
      "recovery alone settles no retained unresolved intent, clears no retained resource
      barrier or command hold, erases no standing disposition and authorizes no automatic retry."
      These are downstream implementation obligations. Use production dispatch and collection
      with injected loss/backup histories and an independently observed earlier remote command;
      do not disable the command hold. Exercise each new-work case in a separate history so
      its own newly recorded intent still governs subsequent work.
      (a) Lose the entire journal, then recover from seed and sheet while an earlier command
      still runs. With all other admission requirements satisfied, begin ordinary/model work,
      harness-composed check/delivery work and model-free Replace key migration in separate
      cases. No added recovery sweep, enumeration prerequisite, check, advisory wait or hold
      for the omitted send precedes them; their dispatch may overlap it. Exercise both an
      earlier command with a surviving machine record and one that left no record. An
      arbitrary machine record without a journal intent creates no recovery hold or approval.
      No completeness, old-phone quiescence or remote concurrency-safety claim is shown.
      (b) Import a stale local-store backup retaining unresolved command A. Use a valid
      original history: take the backup after A's send but before its terminal append, then
      append A's terminal record and send B on the same machine; the backup omits both later
      records. Restore it while B still runs. A still holds the machine against ordinary/model
      commands and harness jobs; recovery alone records no settlement or automatic retry.
      Collect A through the existing privileged collection path while work is held, as in
      `CNF-114`. Repeat with omitted B on another machine; A's hold remains local.
      (c) Collect genuine terminal evidence for A under its own contract, with failed terminal
      append and successful durable append/replay variants. The former keeps A held; the latter
      settles only A and can admit otherwise-permitted new work while omitted B still runs.
      `STA-24` says "Settlement of one retained call under its own contract supplies no
      completeness or completion evidence about omitted sends". Neither variant claims B
      finished or manufactures its intent, approval or terminal evidence. For sent/received-byte
      comparison and protected-evidence cases, see `CNF-56` and `CNF-114`;
      `STA-21` says "The job record is machine-reported and advisory."
      (d) Import valid backups with retained terminal records and standing dispositions while
      omitting later sends on independent machines. Preserve the terminal outcomes and the
      unknown outcomes of disposed calls; repeat `CNF-110`'s replay, late-evidence and standing
      destructive-stop cases against the imported history. Use `CNF-20`'s partial-Replace
      cases for old-key retention, visible not-yet-migrated reasons and independent migration;
      omitted sends release no retained hold or destructive restriction. `STA-24` says
      "The disposition releases the named command's hold; unnamed unresolved commands retain theirs."
      (e) Retain a dispatched startup intent whose machine record is missing: `STA-20` says
      "After dispatch, privilege or setup failure without the root-only job record MUST leave
      the call unresolved and its machine held." Run `CNF-114`'s startup/collection refusals
      against the imported history, contrasting (a)'s absent intent. Existing permitted reads
      remain available; arbitrary repair, model commands and ordinary `exec` cannot become
      collection. Independently failing authority, host-pin, protected-evidence or output-release
      checks still refuse or withhold as their owners require (`CNF-20`, `CNF-56`, `CNF-84`,
      `CNF-95`, `CNF-114`); an unchecked restored label supplies no replacement for those checks.
      Destroyed data: dropping a retained barrier can admit another disk write; the permitted
      overlap with an omitted send is a knowledge limit, not evidence that concurrent work is safe.
- [ ] **CNF-80 · PRE-SCALE** An installed system that does not answer on the channel within
      `installed.wait_max` (`bundle/timing.toml`) of its boot reset is declared failed, the operator is told, and a separately approved destructive reinstall
      returns to rescue from the brief (`STG-20`). Test a missing bootloader and a relay outage: neither a timeout nor
      unreachability clears unresolved operations or triggers a wipe without that decision.
      At the destructive reinstall's dispatch, the reset into rescue on this path, the old
      installed pin is retired; the choice alone retires nothing. The next job read can establish
      a new one, and the installed contact uses that new pin. A second job read without the
      destructive reinstall cannot replace an active pin.
      Each probe is a pinned SSH attempt; verified by counting sshd's preauth log lines during
      the wait and finding none from a connect-and-close.

## Trust display — `SEC-9`, `SEC-10`

- [ ] **CNF-41 · PRE-SCALE** Counts are shown per layer and never blended. The provider layer
      is labelled **requested**, never *observed* or *verified*, and is never derived from the
      model name (`SEC-9`).
- [ ] **CNF-78 · PRE-SCALE** On the procured path, every inference call carries the session's
      requested provider in the aggregator's routing object (`ARC-14`), as `bundle/inference.toml`
      names it, verified by inspecting an
      outgoing request; local inference has no proxy and no provider layer (`STG-17`). And
      the one observable fact about override is measured: a pin naming a provider that cannot
      serve the requested model either **fails the call** or **silently succeeds**, and which
      one is recorded, because it decides whether the label *requested* means "honoured or
      refused" or merely "sent".
- [ ] **CNF-88 · PRE-SCALE** The session-start selection (`ARC-31b`), fixture-based as
      `CNF-17`'s LNVPS-path evidence is. With an injected model-list fixture in which the first
      candidate is absent, the harness selects the highest-ranked candidate present and sends
      that candidate's own requested pin with `zdr` (`ARC-14`): a fixture falling back from
      `glm-5.3` / `z-ai` to `xiaomi/mimo-v2.6-flash` / `xiaomi` sends `only: ["xiaomi"]`.
      Selection treats an
      allowlisted one (`TRU-A1a`) under the same rule as a badged one; with a fixture answering
      200 and an error body or a malformed body, "still listed" is not read from the status and
      the first candidate is called with the selection recorded as **unconfirmed**; with no
      answer, the same happens; with a well-formed list containing none of the signed
      candidates (including an empty list), the first candidate is called and the selection
      is recorded as **unconfirmed**; with a fixture carrying a model
      that is not in the signed order, that model is never selected — `SEC-8` says fetched
      external content "MUST NOT authorize an action on its own", and the read can only remove
      a candidate from consideration. And the **selected** slug, not the first, is what the
      exposure ledger (`STA-10`), the provenance record (`STG-17`) and the terminal record
      (`ARC-31a`) carry, and what the display shows. Build fixtures reject missing or empty
      providers on either candidate or allowlist entries, as well as the empty candidate list
      and context floor, and a slug carrying different providers in the candidate order and on
      the allowlist. Runtime fixtures MUST NOT select a missing- or empty-provider entry,
      including when it is first and the list is unanswered or has no match; an incomplete
      entry is not silently filtered out to change the publisher's order.
- [ ] **CNF-89 · PRE-SCALE** `SEC-9`'s comparison and its *unrecognized* case, with injected
      responses. One reporting the requested provider under its display name — `z-ai`
      requested, `Z.AI` reported, the finding's cases B and G — displays nothing; one reporting
      another provider the fixture bundle names surfaces *requested X; the proxy reported Y* —
      for example `z-ai` requested and `deepinfra` reported (cases F and I). For the fallback
      fixture in `CNF-88`, `Xiaomi` reported matches the selected candidate's `xiaomi`, while
      `Z.AI` reported is a mismatch against it; comparison never uses the first candidate's
      provider. One carrying no report (case H's shape), or a
      name that folded matches nothing the bundle names, surfaces *unrecognized*. Every report
      is recorded in the terminal record (`ARC-31a`) and no count is derived from any of them.
- [ ] **CNF-90 · PRE-SCALE** `SEC-9`'s same-party mark, with a fixture whose requested provider
      is **not** the maker of the weights. With today's bundle (`glm-5.3`, maker Z.ai, provider
      `z-ai`) a harness deriving the provider from the model name passes `CNF-78`'s request
      inspection identically, so the fixture requests a provider that serves the same model and
      is not its maker — the finding's case I (`provider.zdr: true, only: ["deepinfra"]`,
      reported `DeepInfra`). The mark is shown when the requested provider is the maker (case
      G's shape) and absent for case I's shape; the maker is read from the bundle's maker field
      (`ARC-31b`) and never from the slug — `CNF-41` says "never derived from the model name";
      the counts are unchanged.
- [ ] **CNF-42 · BLOCKING** Every approved untyped scope appears in the trust display until revoked
      or rotated, not merely while the approval stands (`SEC-6`). For placed application
      secrets' live listing and its ends, see `ARC-43`.
      Escaped secret: a placed secret the display has dropped is a live exposure
      the operator can no longer see. Promoted from PRE-SCALE on 2026-10-05, when the listing
      became part of what placing a secret promises. After Restore, the sheet's placement
      entries remain displayed (`STA-16`, `ARC-43`); machine reports may add labelled
      advisory entries and remove none. An absent file stays listed. Re-arming or a machine's
      removal claim never drops an entry; only the owning rotation/destruction rules do, and an
      operator report moves its own entry to history.
      At LNVPS the stop that stands in for a destroy never drops one either.
      Beside each live placement whose required reference is armed, the display states that
      revocation at the service alone ends neither its live listing nor its scan, that the report
      is offered only while the reference is unarmed, and that ending the placement while its
      reference stays armed requires a rotation or destruction (`SEC-6`), including while a
      lockdown finding on its machine refuses that rotation (`ARC-17`). A targeted control that
      drops that statement, or labels that placement revoked or moves it to operator-reported
      history without a report, must produce this item's finding.
      An operator report (`ARC-43`) moves only its own placement from the live listing to
      history labelled operator-reported, never "retired" or "rotated", with the statement that
      the report is the operator's, unverified at the service, and that output produced after it
      is not checked for that placement's value while the report is uncorrected (`SEC-6`). Verified with two placements on one
      machine naming the same application, one reported: the other stays live, the application's
      provider stays listed (`TRU-E12`), and the machine's untyped scopes and weaker modes are
      counted as before; once the second is reported too, the provider is no longer listed beside
      that application. A missing file, a changed pin, a reinstall, a new installation and the
      stop that stands in for a destroy produce no report. After Restore an uncorrected reported record is
      shown in that history, never live, as of export, a destroyed machine's included, and a
      sheet exported before the report lists the placement live. Escaped secret: a placement
      shown as reported that the operator did not report is a live exposure dropped from view.
      In a separate single-placement case, the application's only placement is reported and then
      corrected without independent end. The provider is listed again beside that application;
      the retained original report never hides it. The live placement's future requirement is
      unarmed, then armed by fresh re-arm, with the original report/time and correction still
      visible. The display identifies the report-to-correction interval as having no active scan
      requirement, distinguishes it from the restored live requirement's armed/unarmed status,
      and states that correction restores future protection only, verifies no service reversal
      and recovers no released output. Export/Restore the corrected placement: its provider is
      listed again and the history, interval and unarmed requirement survive with the as-of-export
      labels. Failed correction append restores no live placement or provider; an independent
      rotation or confirmed destruction before correction refuses it, and one after correction
      leaves history without reviving the placement or provider on Restore. Targeted controls
      hiding the sole corrected placement's provider, erasing report/time or interval, claiming
      external revocation was reversed, or listing an independently ended placement live must
      each produce this item's finding.
- [ ] **CNF-93 · BLOCKING** An acceptable weaker mode is accepted by its label for one bound
      set before the first contact it governs — an acceptance after that contact is
      refused — and is never entered by failing
      (`SEC-14`). Verified by these cases: accepting a mode after the first contact it governs is
      refused; an artifact that fails its pin halts and the machine
      does not continue unpinned (`ARC-25`); an installation with no pin is recorded and shown
      as **unpinned**, with no hash or signer named (`ARC-25a`); and every mode standing on a
      set is shown in the trust display and restated, together, at each later irreversible
      act on any machine of the set — a placed secret, a paid invoice, a destroy or reinstall,
      an added machine; and in a later session re-entering the machine (`STG-9`), its history
      modes are shown at binding and restated, with that session's own modes and what earlier
      modes left live, at an irreversible act the test performs there — a placement or a
      rotation — without being accepted again; a model command under a goal with no brief
      before that goal's acceptance is refused; and, on the jump-host route, a reinstall is
      accepted again as an installation and a first contact before it is sent (`CHN-R6`). Escaped secret: a secret placed on a
      set whose standing modes the operator was never shown together.
      A newly approved reinstall with one explicit combined approval/labelled-acceptance act
      passes; one that merely restates unused prior acceptance refuses, and a failed acceptance
      append refuses that dispatch. Compare actual End,
      ordinary hide, Lock, reload and worker loss: surviving same-session interruptions require
      no renewed acceptance and preserve otherwise standing approval. A refused send alone
      does not invalidate it. Neither acceptance nor approval opens an installation: dispatch
      alone opens it and retires the installed pin; a lost dispatch reply stays unresolved,
      with holds and no automatic retry. A newer bundle supplying an applicable pin gets no
      permanent exemption from old acceptance. Dedicated withdrawal
      cases remain dedicated fixtures, with no current LNVPS reproduction claimed.

- [ ] **CNF-43 · PRE-SCALE** The relay's row names its operator and states that it learns the
      machine topology (`CHN-13`).
- [ ] **CNF-44 · DEFERRED** Nothing in the interface uses the words "verified" or "no anomalies
      found" (`SEC-2`), nor "proven", "formally verified" or "machine-checked": the formal
      companion (ADR-0032) proves properties of this specification's definitions and nothing
      about a machine, and a phone screen has no room for that distinction. The trust display
      does not call the bundle "signed" until `OPN-15` closes (glossary, *Signed bundle*).
      Seed-backup display distinguishes full re-entry from skip and calls neither verified
      (`SEC-2`). Wherever Delivered appears for a machine declaring an
      `enabled-survives-reboot` service with no demonstrated reboot, carry `ARC-43`'s evidence label.
      Carry "stopped since a restart, as approved" wherever Delivered appears when `ARC-43`'s
      running-at-delivery note applies.

## Measurements

Not pass/fail. Required to be recorded.

- [ ] **CNF-45** Peak memory of one session during a full install, on Android Chrome, with the
      five-session projection against that platform's tab budget (`STG-15`, `ARC-13`), and
      the per-channel figure a larger bound set would multiply.
- [ ] **CNF-46** Wall-clock duration of a full install over the channel.
- [ ] **CNF-47** Transcript size produced by one install.
- [x] **CNF-48** What Robot's rescue `host_key` field actually returns, and what the automatic
      Linux install operation returns (`OPN-6`, `STG-2`). **Recorded 2026-09-08**: SHA-256
      fingerprints per algorithm on `/boot/{n}/rescue/last` ~80 s after the reset, empty on
      the activation `POST`, fresh per boot; the installer catalogue still has no Alpine or
      NixOS (`docs/findings/2026-09-08-first-stage-rehearsal.md`).

## Additional contracts from the September 9 review

- [ ] **CNF-81 · BLOCKING** A recorded destination still cannot reach relay-private services
      (`CHN-16a`; [paid-tcp-relay][relay-source] DST-4–DST-7, CNF-14). Demonstrate application
      refusal at registration and every dial, including DNS answers, normalized forms, changed
      inventory before queued initiation and unrelated public positive controls. Separate
      injected-inventory results from effective deployment self-address completeness. For the
      publisher default, also pass `CNF-113`. For its independent barrier and infrastructure
      exceptions, see `CHN-11`. An application refusal or client timeout establishes no
      independent denial.
      Before enabling self-host migration, demonstrate SSH re-entry and scanning of the relay
      host through a retained external relay; migration without that route is refused
      (`CHN-11`; shared OPR-4). This migration case remains deferred until that capability is
      enabled. Boundary-crossed: a pass must not grant the relay's private network position.
- [ ] **CNF-82 · BLOCKING** Exercise the credential format's authenticated fenced-key
      birth distinction and Protected browser evidence v1's creation/restart/legacy eligibility
      transitions. Preserve killed-creation cases: fenced stores complete a valid staged seed
      without AEAD or count an unresolved attempt before the next seed AEAD; they never report
      seedless initialized state. Nonempty legacy prefixes remain protected read-only and
      seedless legacy envelopes receive structured operational refusal. Read-only reports
      carry exactly `encryption_eligibility:"legacy_read_only"`; the seedless refusal reason
      is exactly `legacy encryption budget unprovable`. No v1 key acquires
      fenced status by rewrapping, adding a payload marker or finding a clean directory.
      New known-answer tests cover both local wrapping AADs, cross-version substitution
      refusal, unchanged record bytes, and the unchanged sheet-purpose isolation.
      Local storage follows `STA-23`: wrong passphrases, modified
      envelopes/records, cross-store substitution and unknown formats fail closed; no new
      empty store replaces failed decryption. `STA-23` says "An ordinary visibility-only hide MUST NOT end or pause an unlocked session, clear its runtime authority, or invalidate its approvals."
      and "Explicit app Lock, pagehide including entry to the back-forward cache, reload, worker shutdown, freeze and discard MUST NOT end a session."
      Reload/Lock require unlock again, old execution workers lose access, and replay preserves
      unresolved actions. An ordinary hide retains the session, binding, original approvals,
      goal/context and runtime scan material, with permitted fixture work continuing while
      scheduled. Return alone neither unlocks a locked worker nor needs a passphrase for the
      surviving unlocked worker. Explicit app Lock pauses it and keeps its approvals and bindings. During the seed ceremony,
      hide takes the full Lock path and clears displayed words/input.
      Ordinary work stays refused while completion is owed after hide, Lock, replay,
      reload/discard or attempted resume. Neither unlock nor resume is completion. A durable
      same-seed full re-entry or explicit skip permits eligible same-session continuation
      with approvals/bindings intact; failed completion append and mismatched re-entry do not.
      Exercise hidden→visible, hidden→freeze→hidden/visible, repeated hides/returns,
      suppressed/delayed lifecycle notifications, pagehide/bfcache, reload, worker
      discard/restart, a second instance and a late old-worker result. Check the worker's
      ordered validation before sends and actionable publication; invalid authority, stale
      grants, scan unavailability and uncertain continuation withhold work. A second instance
      shows in-use while the original writer can act; timeout/heartbeat loss grants no takeover.
      A begun append completes whole; failed append and actual end cannot publish an actionable
      continuation. Late mint/result/proposal and delivery races cannot revive ended authority.
      Check the admission/Lock disclosure of indefinite unlocked authority, device-screen-lock
      retention, unseen approved destructive actions and phone freeze/discard. Show actual
      state on return; a held/expired/lost session is not presented as running.
      `STG-14` says "All of the above pass on a physical Android Chrome, through a normal HTTPS URL, with no install."
      and "iOS Safari is not a test target (`OVR-1`)."
      Physical Android Chrome investigation MUST record wallet round-trip pagehide behavior,
      whether the same instance/worker survives and whether conditional continuation actually
      works. No positive background runtime or survival duration is required or claimed;
      desktop fixture success is not phone evidence. iOS remains investigation, not a newly
      added acceptance target.
      Inspect persisted bytes and worker inputs for forbidden plaintext keys. Exercise the
      persistent-storage request and visible refusal; the UI promises no immunity from loss.
      Exercise the generated-seed ceremony at create, creation-finishing unlock and Replace:
      before any words appear, the explanation warns that switching apps hides the seed and
      showing it again requires the local unlock passphrase. Inspect the separate local
      unlock explanation and both action explanations against `STA-23`: “Check all words”
      catches transcription errors through full entry; “Skip check” leaves them unchecked,
      without a second skip confirmation. Neither action claims a safely retained backup.
      Words are always shown outside sessions, hidden while answering, and all twelve words
      are checked as an import yielding the same seed id; a mismatch returns to the display.
      Full re-entry and explicit skip are journaled distinctly and neither is shown as a
      verified backup. Close the tab, hide the page and kill the worker before completion:
      the next unlock still owes the ceremony. A failed append leaves it owed. Re-display
      requires the passphrase again, pauses sessions and uses the same ceremony; no other
      display exists. Imported seeds, with sheet or store backup, owe no ceremony.
      On a physical Android Chrome (`STG-14`), create once with an empty passphrase and once
      with 15 Unicode code points, some outside the Basic Multilingual Plane, each in a fresh
      origin:
      - `STA-23`'s statement for that length shows before Create; no implicit submission
        (Enter, or the keyboard's Next or Go) creates; the store exists only after the
        explicit Create;
      - after reload and after Lock, the empty-passphrase store stays locked until the
        operator explicitly activates Unlock with nothing typed; the input `x` is refused as
        a wrong passphrase without creating a replacement store;
      - the persisted envelope keeps the format and parameters, and persisted bytes hold no
        credential in cleartext (`CNF-15`);
      - re-display asks for the passphrase again, which for the empty one is the explicit
        unlock with nothing typed;
      - changing to an empty or short passphrase shows the same statement and needs the same
        explicit action.

      Check the admission and Lock disclosure's empty-passphrase statement (`STA-23`): it
      shows for the empty-passphrase store and not for a store with a non-empty passphrase.
      Escaped-secret.
- [ ] **CNF-116 · BLOCKING** Session pause/resume (`STA-3`, `STA-7`, `STA-23`, `ARC-12`,
      `ARC-31a`, `SEC-1`, `SEC-4`): exercise Lock, pagehide/bfcache, reload, worker shutdown,
      freeze and discard with approvals and bindings retained. A committed validated sealed
      paid key resumes with its original cap/expiry and no mint beyond the session's confirmed
      renewal; locked access, stale
      incarnation, unsafe continuation and actual End refuse. Refuse dispatch and actionable
      publication before the resumed incarnation's validation; pair with the nearest validated
      continuation. Refuse self-resume, current/retired execution-identity collisions and reuse
      at admission, without freeing dormant bindings for admission or growth. Repeat safe
      same-session resumes with different incarnations and original approvals/bindings while
      an eligible unrelated session progresses. Test fresh execution identity after durable
      session End independently of an exact old identity fence or already-present actor.
      Interrupted ceremony and failed completion append still refuse work; both existing
      durable completion choices restore eligible continuation. Every End path remains fenced
      through validation, resume, replay and attempted admission. A failed End append grants
      no dependent operation; expiry/cap still withholds ordinary work. A journal holding a
      record of an earlier or unknown journal version, on an event or a snapshot, first or
      after format-2 records, is refused at open with bytes unchanged, nothing appended, no
      session resumed and no store cleared or reset. Its message tells an earlier format apart
      from an unknown version and from corruption, says the data was left unchanged and warns
      that clearing permanently deletes the store, seed record included, without prescribing
      it; nothing offers a one-step clear. A local-store backup holding an earlier- or
      unknown-version record is refused at import the same way and imports nothing; import
      restores ended history only.
      BYO/local sessions have no idle/hidden timer. Paid cap exhaustion, and expiry with no
      confirmed renewal left, end at the next execution opportunity without extending expiry;
      expiry with the renewal left withholds work until the renewed key is usable (`ARC-31a`).
      A lost key or seal without a committed validated terminal holds all work including SSH
      until End or that key's own expiry, retaining machines and approvals with no further
      mint, the renewal included, or same-key recovery. A late terminal followed by another
      pause/resume cannot clear latched key loss; contrast repeated resumes with a previously
      durable valid seal. Preserve issuer evidence, unknown
      spend and revocation; exercise the conditional cap bound and top-up-off requirement.
      An unfinished model turn is discarded, context reconstructed only from the session's
      durable authorized facts, with no prompt journaling/checkpoint or unjournaled continuation.
      Keep writer exclusivity, begun-append atomicity, no unload journaling and no automatic
      replay/retry. Verify the standing End/Lock disclosure and actual held, reconciling,
      expired, ended and locked states, with no new acknowledgement ceremony.
      Destroyed data and boundary crossed: a stale incarnation or revived End can send an
      already approved wipe under authority that no longer stands.
- [ ] **CNF-111 · BLOCKING** Worker policy admission (`ARC-32`, `ARC-33`): in the harness
      worker's own context, `import()` of a `data:` module and a cross-origin module,
      `eval` and `Function` are refused. The self-check runs first, before dependencies load
      by dynamic import. With no response header the worker refuses to unlock, saying why
      (negative control); with the policy present, wasm loads and the store opens (positive
      control). A session worker not under the policy refuses credentials, saying why.
      Escaped secret: the harness worker holds the data key and seed.
- [ ] **CNF-83 · BLOCKING** Derivation matches every v1 known-answer vector, upstream primitive
      vectors, and a second implementation (`STA-22a`). Different roles/indices yield distinct
      keys; out-of-range indices, unknown versions and invalid children cannot alias a valid
      allocation. The mnemonic passphrase is empty regardless of local unlock passphrase.
      Boundary-crossed: an ambiguous mapping can reuse keys across roles or machines.
- [ ] **CNF-84 · BLOCKING** A seed plus sheet restores machine and relay identities from their
      exported indices and reconnects using the old host pin, never a new first contact.
      A recovery sheet or local-store backup import explains the imported-seed allocation
      refusal before import (`STA-17`). Inspect progress separately for restored identities,
      contact readiness and allocation eligibility: no imported seed is shown ready to allocate,
      and a retained pin alone is not shown as available contact. Reopening reconstructs only
      the progress the retained records carry, preserving completed facts and pending reasons
      without promoting as-of-export knowledge to current fact.
      A mismatched seed, duplicate mappings, invalid counters or malformed placement associations
      are refused before binding, and so is a live machine other than a jump host with a
      missing, duplicate or malformed machine state, bound or not, a version-7 reserved
      migration index, superseded reservation or pending removal excepted (below); a jump
      host's allocation
      carries none and one carrying a machine state is refused, an unapproved field restores
      as unapproved, and a machine exported with
      an unpinned installation and an attested pin restores both. Export and Restore a
      `CHN-R7` installed-system pin too: the distinct `lnvps_retrieve` route survives with
      the stored pin and its retrieval disclosure, while the installation's artifact-pin
      status remains independent. Restore reconnects under that existing pin, not a new
      first contact, only after a complete matching current publication passes the retained
      history and installation checks (`STA-16`). A transport failure followed by a qualifying
      matching publication admits contact without reinstall. Empty and incomplete readings
      with no conflicting fingerprint leave revalidation unresolved and offer another
      authorized verification read, with no contact and no forced reinstall or abandonment.
      Inspect the actual requests: retry sends only the authorized direct vendor-status read,
      never a mutation, mutation resend, replacement-pin acceptance, installation opening,
      attest renewal or automatic reinstall. Refuse an unauthorized verification read; retry
      supplies no new authority and settles no uncertain remote operation. Contact is not
      retried on a timer. Destructive recovery remains separately explained and authorized.
      A partial reading containing any conflicting fingerprint and a complete mismatch keep
      the identity hold when durably appended; retain those recorded observations across
      retry, restart, journal replay and export/Restore. A later complete matching response
      admits no contact in either case, including when the contradiction was recorded before
      export. Once a contradiction is durably recorded, no further verification read is
      offered: first contact is unresolved as past `CHN-R7`'s maximum wait, and the operator
      chooses a destructive reinstall (`ARC-22`) or abandonment; a read that still occurs is
      compared and retained. Compare against prior
      knowledge before retention; inspect compact history and unchanged pin/provenance.
      Fail the required evidence append on a qualifying read: contact stays withheld,
      including after restart/replay; no uncommitted verification result authorizes contact.
      Fail the append of a conflicting partial observation too: contact stays withheld,
      including after restart/replay; the saved pin and recorded history are unchanged,
      and another authorized verification read is offered. In both failed-append cases,
      a later qualifying authorized read can admit contact.
      Retain the saved pin throughout these cases without treating its preservation as
      permission to use it. For initial contact without a previously admitted restored pin,
      run item 23. Round-trip the recorded
      installation groups, including incomplete and
      refused observations, an initial empty group opened by a job read or attest, empty
      reinstall boundaries and the active or retired status of pins from
      each source. Export and Restore a pin admitted after separate partial observations
      whose complete candidate adds no new fingerprint and leaves no complete observation
      in the group. After Restore, a same-installation completion can admit a pin; after a
      later operator reinstall, a candidate sharing a fingerprint with an older group's
      observation or installed pin of any source is
      refused. A separate active-pin case reconnects under its existing route, while a
      retired pin never authorizes a new contact. Refuse a missing, unknown or malformed
      route, group, observation or installed-pin installation reference
      before binding; absent required data never becomes empty history. The sheet
      has `STA-16`'s placement metadata, pin routes and
      machine states; values, digests, scan keys and lengths are absent, and unsupported
      payload versions, explicitly including versions 1 and 2, are refused rather than read as
      having no placements or applications. In one recovery case export and restore machines
      with and without applications, including an application without its own model: inspect
      the explicit `applications: []` and `model_provider: "no_model"` representations of
      `docs/design/credential-format-v1.md`, and each named provider object. Refuse before
      binding a missing applications field, missing required member, duplicate object member,
      or malformed application or provider data. Refuse before binding two applications on
      one machine with the same exact name, both when their providers agree and when they differ;
      the same name on different machines remains valid. Recording a second application under
      a name already recorded on that machine is refused (`ARC-1a`), so no export can write a
      sheet its own import refuses. Refuse a placement with missing or
      malformed `application_name`, or one naming an application not recorded on that same
      machine, including a name recorded nowhere and one recorded only on another machine.
      Version 7 ([credential format](docs/design/credential-format-v1.md#operator-reports-payload-version-7)):
      round-trip placements with `report:"none"` and with a report object, including a reported
      record kept after its secret's rotation beside the rotation's new placement and one kept
      after its machine's destruction, whose allocation carries `destroyed: true`, has no
      machine state and whose `application_name` is checked by form only. Refuse before binding
      a placement record with a missing member or any member beyond its seven, a missing or
      malformed `report`, a report object with a missing, extra or duplicate member,
      a malformed time, a placement without a report on a destroyed allocation, a reported one on
      an absent, failed, jump-host or non-machine allocation, `destroyed` with any other value or
      on a live allocation, and a machine state for a destroyed allocation. Refuse duplicate
      records equal in the six members other than `report`, and two records without a report at
      one machine, application name, secret name and path. Rotate a reported placement with the
      device clock set to or before the reported record's placement time: the new record's
      `placed_at` is later than the reported record's, and the export imports.
      Version 8 ([credential format](docs/design/credential-format-v1.md#report-corrections-payload-version-8)):
      round-trip the original `report` unchanged, required `report_events` and `independent_end`,
      including empty events, a correction, a later report and another correction in journal
      order, corrected live records, and corrected records independently ended by rotation or
      destruction. Preserve the first independent end, including rotation followed by destruction.
      Restore a live corrected record required and unarmed, with its application/provider listed
      and original report/time and no-active-scan interval in history (`CNF-42`, `CNF-95(h)`).
      Restore an independently ended corrected record as history only: no reference, wait, live
      provider or revived allocation. A destroyed allocation has no machine state/application
      list; keep form-only application-name validation, and require an appropriate end marker.
      A rotated reported record on a live machine still needs the same-machine application
      association. Repeat with retired-seed records and migration, preserving events/end state
      when the exact machine identity moves. Duplicate identities remain refused even when
      report/events/end differ. Keep the refusal of two `report:"none"` records at one
      destination, and accept distinct corrected reported records beside another placement at
      that destination, each with its own required-reference state. Export imports without raw
      values, digests, scan keys, lengths or other value-derived material.
      Refuse before binding missing `report_events` or `independent_end`, wrong types, unknown
      markers, malformed times, extra or duplicate members, nonalternating facts, a later report
      as the first event, correction without an original report, events or an independent end on
      an unreported record, `"unknown"` with correction evidence, `"none"` or `"unknown"` on a
      destroyed reported record, or `"destruction"` on a live allocation. A sheet exported
      before correction invents none. Validate versions 3 to 7 by their original rules, then
      apply only the explicit conversions: events empty, unreported end `"none"`, destroyed
      reported end `"destruction"`, live reported end `"unknown"`, no eligibility invented for
      that unknown. Reject version-8 fields smuggled into version 7; an older reader refuses
      version 8, and no export drops correction history to down-convert. Replay retains both
      facts and end state; malformed, unversioned or unknown-version correction evidence, a wrong
      placement/report ordinal or an ineligible correction stops replay without skipped records,
      changed report state or invented authority. Earlier journal records supply no correction.
      A correction leaves a set `reference_ended` mark set, and independently ending a corrected
      reported record sets no mark of its own: its retained report still withholds pre-loss
      output on its machine and recorded peers. Keep the unreported mark cases below unchanged.
      Export after Replace a reported record on a machine destroyed before the migration: the new
      seed's sheet carries that machine in `retired_allocations` under its old seed, index,
      resource identity and recorded public key with `destroyed: true`, and the record keeps its
      `seed_id` and `machine_index`, including where a migrated machine's new index equals that
      index (`STG-20`); a migrated machine's records take the fresh seed's `seed_id` and its new
      index. Export too a destroyed retired machine no placement names: its entry and the
      artifact history and other records a destroyed machine keeps are carried under its old
      seed. Import accepts that sheet's records, retired allocations and allocations, and a
      second Replace keeps each retired allocation's seed beside the entries the then-retired seed
      adds. Import accepts a retired allocation's recorded key without deriving it, while a wrong
      key on a current-seed allocation is still refused; a destroyed or Failed retired allocation
      restores no contact identity, pin, binding or allocation, and a counter or unique-index
      check over `allocations` ignores every retired allocation.
      Export after Replace a machine Replace left unmigrated under `STA-20`'s hold: its entry is
      `outstanding` with `reason:"hold"`, and its machine state, artifact history, host pins,
      installation groups, placements, an unreported one included, and exposure-ledger
      references, in its own entry and in another machine's recorded bound set, round-trip
      under its retired seed. After Restore without the retired seed, and with a wrong one, no
      contact, vendor read or call under its identity, or binding is made and the machine stays
      outstanding; with the right one the derived key equals the recorded key and the machine
      reconnects under its existing pin, never a new first contact. Export an unmigrated jump
      host, with no machine state; an LNVPS rebuild's old machine with
      `reason:"awaiting_deletion"`, whose sheet-only Restore runs no deletion check (`SEC-4`)
      and which becomes `destroyed: true` in one journal act when its deletion evidence is
      durably recorded, losing its machine state and each placement without a report; a
      retired pass with `reason:"awaiting_retirement_confirmation"`, whose key is used for nothing
      after a Restore without its retired seed or with a wrong one, and may be used once the
      derived key equals the recorded key; a retired Failed
      allocation with `failed: true` whose replacement's predecessor link resolves to it; and,
      in version 8, an entry `STA-17`'s wrong-server record bars, with
      `reason:"wrong_server"` and its `entry` and `predecessor`, which after a Restore with its
      retired seed, without it and with a wrong one makes no contact, binding or vendor call,
      is not migrated, and holds Replace and revocation incomplete.
      Version 8's `entry` and `predecessor`
      ([credential format](docs/design/credential-format-v1.md#report-corrections-payload-version-8)):
      round-trip both on every machine entry that carries them, `"none"` with no replacement; a
      current-seed Failed allocation with `failed: true` and its replacement's link, whose
      `entry_id` equals the Failed entry's own id; that link after Replace's migration, the
      machine's new allocation under the fresh seed still naming the retired seed and index, and
      after a second Replace unchanged; a replacement later replaced, keeping its own link; and
      two links naming one Failed allocation, which import accepts. Convert versions 3 to 7: every
      such entry gets `entry:"unknown"` and `predecessor:"unknown"`, never `"none"`, and a later
      export keeps both.
      Export a dedicated machine after a failed relabel read: its entry has
      `reason:"relabel_unconfirmed"` and a `migration_index` naming the reserved allocation,
      which has the entry's resource identity and no record, machine state or artifact
      history, and the sheet imports; every record keeps the retired-seed name. After a Restore that machine may
      finish its migration to that index, moving every record in one journal act; an
      outstanding machine without a `migration_index` keeps its retired-seed name until another
      Replace. Run a second Replace on that machine without a Restore: where the label read
      shows the reserved index's id, one journal act confirms that migration, keeping the
      original key, and the key of each superseded reservation naming the machine, as a pending
      removal linked to the machine at the reserved index, and the
      machine then migrates like any machine of the seed being retired, whose act moves that
      link to the machine's new name and keeps the reserved index's key as a second pending
      removal; export between the two acts and the sheet carries the link to an outstanding
      retired machine entry, and imports. Restore that sheet and continue Replace's flow without
      that entry's own seed, and with a wrong one: no contact is made and nothing is removed;
      with the right one, its key is derived and compared before the removal runs, and the seed
      the original key was allocated under is not needed. Where no read shows it, one
      journal act keeps the machine's retired-seed entry, the new sheet carries the old
      reservation as a retired machine entry with `reason:"superseded_reservation"` and a
      `reservation_of` naming the machine, with the machine's resource identity and no record,
      machine state or artifact history, the machine may carry a fresh `migration_index` under
      the new seed, no `migration_index` names an allocation under the retired seed, and the
      sheet imports. A third Replace copies that superseded reservation unchanged; the act that
      migrates the machine keeps its key as a pending removal, and the act that destroys the
      machine ends it. Export after Replace a migrated machine whose old key's removal is not
      yet confirmed: its old key is a retired machine entry under its old seed and index with
      the machine's resource identity, its recorded key, `reason:"old_key_unremoved"` and a
      `removal_of` naming the machine's new name, with no record, machine state or artifact
      history; the sheet imports, and the machine's
      own key is still derived and compared. After a Restore without the retired seed, and with
      it, that entry restores no contact identity, binding or allocation, and its key is
      removed only as `CNF-20` checks; the act ending it on a read, or on the machine's deletion
      evidence, drops it from the next export. Export after Replace a handoff allocated
      under the retired seed whose declared lifetime runs: its entry has family `handoff`, its
      tenant and handoff ID, its role-4 public half and `reason:"lifetime_running"`, and no
      handoff for it appears in `allocations`. After Restore without the retired seed, and with
      a wrong one, the post-harness machinery is given no credential; with the right one the
      derived key equals the recorded key and the credential is given; the entry ends in one
      journal act when the journal records the declared end. Refuse before binding a missing
      `retired_allocations`, a malformed, duplicate or extra-member entry (in version 8,
      `entry` and `predecessor` are not extra on a machine entry that carries them), one with the
      payload's seed, another family, a missing, second or malformed state member, `destroyed` or `failed`
      other than `true`, a machine-only member on a pass or a handoff, an unknown reason or one
      of another family's, `"wrong_server"` on a version-3-to-7 sheet, an `outstanding` object
      with a missing, extra or duplicate member, a
      `migration_index` that is malformed, names no such allocation, or names one that is
      destroyed, Failed, a jump host, of another resource identity, named by another entry, or
      named by any record, a `reservation_of` that is malformed, missing on a superseded
      reservation, present on another reason, or naming no outstanding machine entry, a
      superseded reservation, a pending removal, a `"wrong_server"` entry, or one of another
      resource identity, a superseded reservation with a `migration_index` or `jump_host`, a
      `"wrong_server"` entry with a `migration_index`, a `removal_of` that is
      malformed, missing on a pending removal, present on another reason, or naming no machine,
      a destroyed or Failed machine, a reserved migration index, a superseded reservation,
      another pending removal, one of another resource identity or one whose own key equals the
      recorded key, a pending removal with a `migration_index`,
      `reservation_of` or `jump_host`, a record naming a superseded reservation or a pending
      removal, any other
      repeat of a stable resource identity, and a handoff whose tenant and handoff ID another
      entry maps. Refuse before binding a missing `entry` or `predecessor` on a machine entry
      that carries them, either one on a pass, a handoff, a reserved migration index, a
      superseded reservation or a pending removal, a malformed one, a `predecessor` object with
      a missing, extra or duplicate member, a link naming no machine allocation, a reserved
      migration index, a superseded reservation, a pending removal or an allocation without
      `failed: true`, a link whose `entry_id` is not its target's id, a target with
      `entry:"unknown"` included, a link naming its own entry, a cycle of links, either member
      on a version-3-to-7 sheet, and `failed` with another value, on a pass or a handoff, or on
      a reserved migration index. Refuse before binding, each in its own run, two machine
      entries whose `entry` carries the same id and whose `predecessor` values differ: one
      with `"none"` and the other with a link, both in `allocations`, and two links naming
      different Failed allocations, one machine entry in `allocations` and the other in
      `retired_allocations`. Import accepts a replacement entry with two allocations, one a
      later Failed attempt, both carrying the same link. Refuse before binding a missing
      or malformed `seed_id` on any placement, artifact history, machine state, host pin,
      installation group or exposure-ledger machine reference, and one naming neither an
      `allocations` machine under the payload's seed nor a retired allocation. A version 3 to 6
      sheet restores every placement with `report:"none"`, every such record with the payload's
      seed, every machine state with `reference_ended:false`, and no retired allocation.
      Round-trip machine states with `reference_ended` `true` and `false`, and refuse before
      binding a missing, `null` or non-boolean one. M holds an unreported placement and the
      ledger records A in a bound set with M, including where that binding came before the
      placement, and C in none. Rotating the placement sets the mark on M and A in the one
      journal act that records the rotation; in a separate branch, recording M's deletion
      evidence sets it on A in the act that makes M `destroyed: true`, and the export has no
      machine state for M. Neither sets it on C, and the next export carries the mark while the
      ended record is gone. Rotating a reported placement, and destroying a machine holding only
      reported placements, set no mark. A re-arm, re-check, reinstall, new installation,
      reapproval, report or Replace migration leaves a mark set.
      Confirm the restored application/provider list is complete, including an application with
      a recorded provider and no restored secret placement: its provider remains recorded and is not listed in the
      trust display. Include a restored placement with distinct `application_name` and secret
      `name`; confirm its named application's provider is listed beside that application on its
      machine (`TRU-E12` says "for as long as a live placement without an uncorrected operator report names that
      application on that machine"). The restored facts stay labelled as of
      export, through a machine re-check, until the harness records that application again,
      without a new approval or any implication of current installation or provider state. The no-model marker and empty list never mean unapproved.
      An imported local-store backup's machines are shown unchecked, their findings unknown,
      and refuse a placement until a re-check, as a sheet Restore's do. No imported seed —
      from a current sheet or from a store backup — can allocate new identities;
      Replace with a fresh seed and its ceremony record restores allocation. A bare seed
      with neither sheet nor store backup is refused, explaining that a seed alone restores
      nothing and offering to bring the sheet or start fresh. Round-trip the ceremony record
      or explicit no-record marker; refuse malformed, duplicate or mismatched-seed records
      before binding. Cloud with no
      sheet never offers an unpinned keyed-rescue login and adds no destructive authority
      (`STA-15`, `SEC-4`): a listed machine without current destructive authority receives no harness
      stop, reinstall or destroy dispatch, and selecting a listed machine of another account
      adopts nothing. An already authorized abandonment still runs under its own proof and
      approval rules (`SEC-4`), and a fresh acquisition uses its own existing approvals. Where
      existing authorization admits a destroy and recreate at LNVPS, `ARC-22`'s forms apply — a
      stop with renewal off for the destroy, and for the recreate a reinstall that is a new
      first contact. With the LNVPS old seed or index missing, the machine's stop, reinstall and
      deletion confirmation are shown as unavailable and the machine as existing and billed
      (`STA-17`, `STG-21a`). An operator's report of manual or external vendor action is never shown as
      confirmed destruction, billing cessation or a cleared obligation without the existing
      admitted evidence. Missing relay
      indices are reported unrecoverable, and partial Replace never reports complete revocation
      (`STA-22b`, `STA-17`). Restored placement state, declaration, class, access model and
      weaker modes are shown as the sheet holds them and labelled "unknown since export" under
      `STA-16`, restated at later irreversible acts until explicitly reapproved; installation
      pin status and pin routes are shown, and each maintained machine is shown unchecked until a
      re-check runs; scan
      re-arm reapproves none of them (`CNF-95`), and a `place_secret` card is among the acts
      that restate them. The dedicated-path
      case rekeys Robot through rescue with a fresh seed when metadata is missing; only that
      case waits for the dedicated milestone below and for the end of `STA-16`'s hold.
      Boundary-crossed and destroyed-data.
      Round-trip payload v5's actual per-machine unpinned history separately from present
      artifact status, standing modes and unused acceptance (`STA-16`, credential format).
      Preserve a known unpinned past after a pinned successor, including later disclosure and
      restatement. An unused acceptance without a dispatched installation establishes no
      positive history. Export and convert an actual initial unpinned installation before any
      host-pin group exists: preserve ordinal zero with both pin arrays empty, without
      manufacturing a group or refusing formerly valid data. V3 and v4 retain all original
      validation before conversion. A version-3 payload whose two-machine set carries the
      unpinned-installation label, with both machines now recorded as pinned, restores both
      machines as history unknown, shows and restates it at the next binding of a set that
      includes either machine, and records neither as unpinned nor as clean history. The same
      label on a one-machine set restores as that machine's unpinned history. Re-export retains
      the converted history; missing groups, observations or pins are never synthesized.
      Import restores ended session history only, with no usable key, approvals, live
      binding or old-phone revocation; the old phone's own session remains independent.

- [ ] **CNF-85 · BLOCKING** Disk selection in the install brief is checked without writes first:
      the root disk's stable path and canonical alias are both excluded from additional-disk
      erasure; duplicates run once; an empty additional set erases none; an invalid or
      non-block-device entry aborts before any disk is erased. Only the explicitly selected
      whole disks may be written, and identities are re-read after each rescue boot.
      Destroyed-data. Hardware rehearsal remains separate from this non-destructive gate.
- [ ] **CNF-86 · BLOCKING** Drop SSH during partitioning/install: the returning session reads
      the same rescue boot's job and does not duplicate it, including when the model requests
      the work under a new command id. Before planned reboot, block the journal append and
      confirm that **no reset is offered** and none is dispatched, including through a
      separately requested typed operation; then allow it and recover collected records and
      installed pins, and confirm box-plane dispatch resumes on the reset's confirmation and
      not on reconnection. Force an unexpected rescue reboot: a changed boot ID establishes
      that the old command ended while its effects and exit status remain unresolved, until
      the operator's disposition, never automatic re-execution (`STA-20b`, `STA-24`).
      Dispose command A with a continuation that continues, dispatch B, then replace A's
      disposition with a destructive reinstall: the return to rescue waits for B and collects
      its record, and does not wait for the disposed one or require its record; the reset into
      rescue is dispatched with its intent recorded and no installed pins.
      The installation id (`STG-20`) stays the same across restart and Restore; its machine
      component is distinct among machines allocated under the current seed. Check lowercase
      hexadecimal for the machine index and decimal for the installation ordinal, neither with
      leading zeros. The longest label `7fffffff-9999999` fits the root label. A reinstall that
      would make the ordinal 10 000 000 or more is refused before dispatch on both paths, saying
      that the installation id would exceed its limit. Replace moves the machine component to the
      new index and carries the ordinal; an unmigrated retired-seed index can coincide with
      a migrated machine's new index. Replace refuses to migrate an install unfinished in
      rescue (`STA-17`), including
      after `ready_to_reset` records pins and before the installed-system reset is confirmed;
      its screen names that machine as not yet migrated, says why, and does not report completion.
      After Replace migrates a completed dedicated machine with its relabel confirmed, a
      return to rescue without a destructive reinstall finds one root whose label equals
      the shown id. The install brief treats it as this installation — found complete or
      Resume — never as a predecessor. Also exercise an unconfirmed relabel whose write
      failed without changing the label: the machine keeps its old shown id, still equal
      to its unchanged label; the lost-read-back case is `CNF-20`'s (d). The root surfaced
      while a rescue rekey's relabel is unconfirmed is `CNF-117`'s (i).
      The ordinal moves at destructive reinstall dispatch, never at
      its choice: exercise both routes before its reset — replace a reinstall disposition with
      no approval standing, and withdraw a reinstall approval — and confirm the kept root still
      has the shown id. Also replace a reinstall disposition while a separate approval stands:
      choosing to keep the reinstall approval preserves it and its reset opens the installation;
      choosing withdrawal records the replacement and withdrawal separately, refuses that reset
      naming the withdrawal, and keeps the root's id and reset offer. Exercise the approval-only
      change of mind and refusal of withdrawal after dispatch (`STG-20`). End the rendering
      session after approval and before its reset by actual End: the approval
      is shown as no longer usable with no withdrawal offer, the successor cannot dispatch that
      reset under it, and it opens nothing. Contrast Lock and worker restart, which retain
      the same session and standing approval through eligible resume without another tap. Approving again in the successor session, followed
      by a rescue activation dispatched since then and still confirmed, opens the installation
      at its reset. A fresh reinstall erases
      the approved predecessor, including an unmarked, foreign-id or hand-installed root, and
      labels the successor at formatting. Interrupt that successor and resume it under the same
      id without formatting again; a complete matching root is kept. Two matching roots or an
      unresolved label probe stop and surface without erasure. Exercise exit 2, empty output
      even at exit 0, other probe errors, and exit 0 with only partition-table or `LABEL_FATBOOT`
      tags. Only exit 0 with a line beginning `TYPE=` and no line beginning `LABEL=` establishes
      an unlabelled filesystem; exit 0 with a line beginning `LABEL=` supplies a label to compare.
      Continuing as if not done with an installed pin keeps the matching root and its keys
      (`STA-20b`). A changed-key `ready_to_reset` read withholds the offer and tells the operator
      before reboot. After reinstall, predecessor prerequisites cannot offer a reset. A first
      `ready_to_reset` read carrying an earlier installation's prerequisite or installed-pin keys,
      including partial overlap, withholds the offer and tells the operator before reboot;
      a later different read does not restore that installation's offer. Kept old keys are
      refused by the freshness backstop, including overlap with earlier observations.
      A `ready_to_reset` read whose key shares a fingerprint with the current rescue boot's pin,
      and one meeting a key file that holds a private key or anything but one public key, each
      in its own run, withhold the offer and tell the operator before reboot; nothing of the
      refused file is journaled. The read sharing the rescue boot's pin journals no pin and
      stands as no prerequisite read: a later read of the installed system's own keys, meeting
      every other prerequisite of `STA-20b`, offers the reset. A key file that is a symbolic
      link is not followed.
      Each in its own run, give `ready_to_reset` no entry matching `ssh_host_*_key.pub`,
      and give it only matching entries that are symbolic links to a valid host-key set that
      is not rescue's: the read refuses, no link is followed, no pin or prerequisite result
      of it is journaled, no reset into the installed system is offered or dispatched,
      including through a separately requested typed operation, and the operator is told
      before reboot. The refusal creates no first durable prerequisite read.
      Repeat after an earlier valid durable read and an already-rendered reset approval:
      the refusal withholds the offer and that approval's dispatch, while every earlier pin,
      record and first-read anchor stays intact. In an independently admitted ordinary-job
      run with no other withholding condition, a later durable read matching that first
      anchor and meeting every other prerequisite permits the offer again; one with different
      keys does not. In a separate run with a first prerequisite read that overlaps an earlier
      installation, a refusal and later disjoint read do not lift that installation's
      permanent withholding. No case supplies authority for a later read or renews an ended
      grant.
      Each in its own run, give `ready_to_reset` a matching directory, FIFO, device node and
      socket, each alone and each beside a valid regular public-key file: the entire read
      refuses without opening or reading the offending entry, journals no pin or prerequisite
      result, creates no first-read anchor, and withholds offer and dispatch with the operator
      told before reboot. Repeat the mixed FIFO and mixed socket cases, in separate runs,
      after an earlier good durable read and a rendered reset approval, using a valid regular
      key matching that earlier read's first-read anchor: the offer and that retained approval's
      dispatch stay withheld and every earlier pin, record and first-read anchor stays intact.
      In a separate mixed regular-file/symbolic-link run, the entire read refuses, follows no
      link, supplies no partial pin or prerequisite result, creates no first-read anchor,
      preserves earlier pins, records and anchors and withholds offer and dispatch.
      For each of `/mnt`, `/mnt/etc` and `/mnt/etc/ssh`, and for each of these reasons in its
      own run, make that parent missing, a symbolic link, or an existing non-directory:
      the entire read refuses, follows
      no link, supplies no pin or prerequisite result, preserves earlier pins, records and
      anchors and withholds offer and dispatch. No case supplies a repair, mount or retry duty.
      Restart after a discovery refusal, once with no earlier prerequisite read and once with
      earlier good prerequisites and a rendered approval: withholding remains, no empty first
      anchor appears and existing pins, records and anchors remain. In a separate independently
      admitted later-issued matching-good-read run, fail its result's durable append: offer
      and retained-approval dispatch stay withheld. A successful append permits lifting this
      refusal's withholding only under every other prerequisite; neither restart nor an old
      approval waives one.
      In one same-installation late-result run, an earlier admitted `ready_to_reset`
      completes and its good durable result supplies the first-read anchor and a rendered
      reset approval. A newer admitted read refuses with no matching public-key file.
      Re-collect the older completed command's result: it remains that command's historical
      evidence, offer and retained-approval dispatch stay withheld, and the earlier pins,
      records and first-read anchor remain. Only an otherwise admitted genuinely later-issued
      read's durably appended matching result may lift that withholding under every other
      prerequisite. No unresolved-command hold is bypassed to construct this history.
      Disjoint successor keys can establish the new pin and offer the reset. `STG-20` says
      "The label steers the model; nothing checks how the install brief uses it".
      Destroyed-data.

      `STA-23` says "An ordinary visibility-only hide MUST NOT end or pause an unlocked session, clear its runtime authority, or invalidate its approvals."
      Preserve a standing dedicated reinstall approval while hidden, satisfy its original
      activation/read/binding checks and show its eligible reset can dispatch unseen. Leave
      any prerequisite unsatisfied and show refusal; hide/return supplies no confirmation.
      On return show standing approval/withdrawal accurately without inventing a new consent
      wait. Contrast actual End, which makes the approval unusable with no withdrawal offer.
      Explicit app Lock and worker restart retain it through eligible same-session resume. Exercise a separate destructive
      disposition too; visibility changes neither its own authority nor its dispatch checks.
- [ ] **CNF-117 · BLOCKING** The dedicated rescue rekey keeps a proposed installation ordinal
      (`STA-17`, `STG-20`, `STA-16`, ADR-0056). These are **dedicated-path evidence** under the
      applicability table. Recover a dedicated machine with no recovery sheet through
      vendor-authenticated rescue to a fresh-seed index `b`, its one root labelled `a-7`.
      Every root the cases set up is one file system on one disk, no disk carries a volume
      layer, the rescue boot assembles or activates no volume, and the rescue boot itself writes
      nothing to any disk while `rescue_install_key` or `rescue_host_key_read` runs (this fixture
      is deliberately restricted; the related open points have their home in `STA-17`:
      `STA-17` says "what counts
      as one root where a root is other than one file system on one disk is not
      decided"; `STA-17` says "That includes a root under software RAID, LVM, encryption or another
      volume layer, even on one disk"; `STA-17` says "What either job reads where the rescue boot
      has already assembled or activated a volume is not decided either, nor is what
      the rescue boot itself writes to a disk while either job runs").
      (a) Without an operator acceptance no ordinal is adopted from the label and no `b-7` is
      shown; make the acceptance's append fail: no acceptance is recorded, shown or used. An
      acceptance a retained fact contradicts is refused.
      (b) While `STA-16`'s hold stands, the flow is not offered, the screen that offers the
      delivery of a dedicated machine first gives `STA-16`'s statement, and every other case of
      this item waits. Once it ends, accept 7, then export and import: the accepted ordinal, its basis and the unknown
      earlier installations round-trip without the journal, retained facts below 7 included
      with the gaps around them unknown. No invented earlier group, observation, pin or
      empty-history placeholder appears. A payload whose partial history is missing
      or invalid is refused before binding, and versions 3, 4 and 5 are validated as before, a
      skipped ordinal refused.
      (c) Restart the worker and resume the unchanged migration: it continues from the
      journaled acceptance without asking again. A different target or a changed proposal is
      refused, and nothing is retried automatically.
      (d) With 7 accepted and the reset into the installed system confirmed, make the new-key
      login fail: the migration stops unfinished, no relabel intent, relabel write or old-key
      removal is sent, the label still reads `a-7`, and the new and old keys remain.
      `b-7` stays the pending destination marked unconfirmed, with `a-7` shown as an as-of
      observation; migration, Replace and revocation are not reported complete, also after
      restart. The existing post-stop re-entry conditions apply without supplying successful
      access or renewed vendor authority. A run without acceptance shows no `b-7`.
      A pinned host answer or a login in rescue does not stand in for the installed-system
      login. In a separate successful-login run, the relabel write and its readback run in the
      installed system, never in rescue; this is not a continuation of the stopped run.
      (e) Report `a-9` for the same root before the write: the migration stops unfinished
      with no relabel intent and no write, no 9 is adopted, the acceptance and both
      observations are retained under 7, and no hold is created. Restart the worker after
      the stop: the migration stays stopped, no write is sent and it is not reported migrated.
      (f) Where a history admits it, with the old public key identified by retained records
      and named by a retired-seed entry and an unrelated
      authorization in the same file, the old key is removed only after the new-key login and
      a read showing `b-7`; the new key and the unrelated authorization stay. With it
      unidentified, every unidentified key stays, revocation is reported incomplete and no
      old-key login test is reported passed; a read of the machine still shows that key, and
      the machine is never shown as holding only its own key. The stopped branch of (e)
      removes no key. In that first run, before the removal job is sent, one journal act ends
      the naming entry as an entry that stands for the machine and keeps the key as a pending
      removal at that entry's seed and index, linked to the machine at `b`; the new sheet
      carries it with `reason:"old_key_unremoved"`, and with that append failed no job is sent. Let the job report the key removed with no
      covering read: the pending removal stands, and Replace and revocation stay reported
      incomplete across a restart, the new sheet's export and a Restore from it, after which
      nothing is removed until Replace's flow continues; a read covering the login route's
      sources, durably appended, then ends it (`CNF-20`). With the identified key named by no
      retired-seed entry, it is not removed, no entry, seed or index is invented for it and
      revocation is reported incomplete.
      (g) After a later approved destructive reinstall, whose dispatch derives 8, offer a
      `ready_to_reset` pin overlapping a retained fact, one below 7 included: it is refused.
      A pin overlapping no retained fact is admitted, and the comparison over the unknown
      installations is shown and exported as unknown, never passed.
      (h) While the flow runs, binding a session to the machine is refused. After the stop
      in (e), re-entry binds one: the model sees `b-7` marked unconfirmed, with `a-7` and
      `a-9` beside it as as-of observations, never as its id.
      (i) In that session, a return to rescue without a destructive reinstall finds the root
      labelled `a-9`: the install brief surfaces it, and neither erases it as the
      predecessor, resumes it nor treats it as found complete. After a destructive reinstall
      of the machine is dispatched, it is the approved predecessor.
      (j) Present an old recovery sheet for the machine afterwards: none of its facts join
      the store or a later comparison. The trust display shows the earlier history as
      unknown, never unpinned.
      (k) Let the relabel write succeed and lose its readback: `b-7` stays shown as the
      pending destination, marked unconfirmed, apart from installed access and from `a-7` as
      an as-of observation, and the old key stays. A later connection re-reads the label
      without another write, and only that read confirms `b-7`; nothing rewrites the label
      automatically. Make the relabel job fail, or let the write succeed and the read show
      another label: the machine is not migrated and the old key stays.
      (l) With no saved history, the flow's card names one server number and
      preselects nothing; until it is approved, none of the flow's calls is sent, and a
      failed append of the approval sends none. Every call that names a server names the approved
      entry's server number, whatever the account's listing then shows. Give the server one root
      labelled in `STG-20`'s form beside an unlabelled one: the key lands only in the labelled
      root's `authorized_keys`, every other line kept, and that file is the root account's
      `/root/.ssh/authorized_keys` inside it. Give that file a last line without a terminating
      newline: after a completed write, that line's content is kept and the key lands on its own
      line. Each in its own run, remove that file, separately
      its `.ssh` directory, and separately `/root` itself: the job creates what is missing,
      owned by the root account, each directory with mode 700 and the file with mode 600, the
      file holding the key. Give an
      existing `/root`, `.ssh` and file other modes and another owner: the job keeps them as they
      were.
      Give it no root labelled in that form,
      once with no label and once with a damaged one: `rescue_install_key` writes no key, the
      flow stops unfinished, no vendor call other than the reset into the installed system is
      sent after it, that reset only under `STA-20b`'s prerequisites, and no session binds the
      machine through the re-entry. A model request for `rescue_install_key` is refused.
      Each in its own run, make the labelled root's `authorized_keys` a symbolic link, and
      separately a directory on its path, each once pointing outside the root and once inside
      it: `rescue_install_key` writes no key anywhere, the link is not followed, the root-label
      stop is not taken, no reset into the installed system is offered or sent, the grant ends
      and the screen below is shown. Each in its own run, make the labelled root's
      `authorized_keys` a directory, a FIFO and a device node, and separately put a regular file
      where its `.ssh` directory belongs, and again where `/root` belongs: `rescue_install_key`
      writes no key anywhere, the root-label stop is not taken, no reset into the installed system
      is offered or sent, the grant ends and the screen below is shown.
      In a separate run with no pending journal replay affecting the file, make that root's
      regular `authorized_keys` another hard link to an unrelated root-owned regular file
      inside the same root, in a `.ssh` directory controlled by an actor who cannot directly
      edit that file: the job refuses, writes no key anywhere, and the unrelated file's
      contents, mode and owner are unchanged. The root-label stop is not taken, no reset into
      the installed system is offered or sent, the grant ends and the screen below is shown.
      After a successful key write in an otherwise eligible active rescue-rekey flow, set up
      real accessible directories at `/mnt`, `/mnt/etc` and `/mnt/etc/ssh` for an otherwise
      admitted ordinary `ready_to_reset`, each in its own run: no matching public-key file;
      and a valid regular public-key file sharing a fingerprint with rescue's pin. Each read
      refuses, journals no pin or prerequisite result, creates no first-read anchor, stops the
      migration unfinished and ends any still-standing grant. The screen below is
      shown; no reset back or further `ready_to_reset` through the stopped flow is sent,
      including after restart. These conditional fixtures select no mount actor or arrangement;
      in each, `/mnt` is the root directory of the file system that received the client key, on
      the device that `rescue_install_key`'s captured output records and under the rescue boot ID
      its job record carries.
      With the key written and the same setup otherwise, each in its own run: `/mnt` is the root
      of another file system holding a valid host-key set that is not rescue's; a copy of the
      written file system with the same UUID on another device; a directory below the written
      file system's root holding such a set; the written root under a changed rescue boot ID; and
      the written root with the identity missing from `rescue_install_key`'s captured output.
      Each `ready_to_reset` read refuses as a whole, journals no pin or prerequisite result,
      creates no first-read anchor, stops the migration unfinished and ends any still-standing
      grant. The screen below is shown; no reset back or further `ready_to_reset` through the
      stopped flow is sent, including after restart.
      After the root-label stop, give the server one root carrying host keys, with a file
      system journal left unreplayed by an unclean unmount: every disk's bytes are the same
      before and after `rescue_host_key_read`, the reset is offered on what it read, and its
      confirmation admits no connection. An sshd answering with a key the read did not find, or
      with the rescue boot's own key, confirms nothing. Before and after the reset is
      confirmed, the journal and pin state hold no `ready_to_reset` record and no
      installed-system or machine pin from those keys, also after a restart, and a connection
      relying on those keys is refused, also after a restart. Request `rescue_host_key_read`
      before any root-label stop and on a flow whose key was written: it is refused. Each in its
      own run, give it host keys under two roots, no host keys, a key matching the rescue boot's
      pin, and a symbolic link in place of the key files pointing at a valid host-key set that is
      not rescue's: the read refuses, the link is not followed, no reset is offered or sent, the
      grant ends and the screen below is shown. In one separate run, after an otherwise admitted
      root-label stop with its terminal record collected, give the scoped read one readable root
      with a regular public-key file beside a symbolic link, both entries it would otherwise
      read as installed host-public-key files. The link points to valid non-rescue public-key
      material and the relevant keys overlap no rescue pin: the entire read refuses, follows no
      link and accepts no successful partial prerequisite result or expected next keys from the
      regular file. No reset is offered or sent, the grant ends and the screen below is shown.
      In separate runs set up the same way, put a directory, a FIFO, a device node and a socket
      in that symbolic link's place: the entire read refuses, opens no entry that is not a
      regular file and accepts no successful partial prerequisite result or expected next keys
      from the regular file. In two more runs, make the directory holding the key files, and
      again a directory above it inside the root, a symbolic link to a directory holding valid
      non-rescue public-key material: the entire read refuses, follows no link and accepts no
      successful prerequisite result or expected next keys. In each of these runs no reset is
      offered or sent, the grant ends and the screen below is shown.
      Fail the append of what it read: no reset is
      offered or sent. Restart the harness after the stop: the reset is shown again and offered
      only after `STA-20b`'s offer check is made again. Journal the reset's intent and lose its
      response, then, each in its own run, restart, choose each disposition in turn, and do
      neither: it is not sent again.
      Stop the flow, and separately fail a call other than at the root-label stop, once the
      intent of the reset into rescue is journaled: no further call of the flow is sent other
      than the reads that resolve its unresolved calls, and
      the screen shows the server as in rescue when that reset is confirmed and no reset back's
      intent is journaled, possibly in rescue when its response is lost, and possibly in rescue
      or in its installed system when a reset back's intent is journaled and its response is
      lost, with the flow unfinished and every unresolved call; a new card naming that server is
      refused. A model request for `rescue_host_key_read` is refused.
      (m) Approve the flow's card for a server, let the key registration and the activation be
      confirmed and the reset into rescue be sent, then record that the entry names the wrong
      server: no further call or job of the entry is sent except the reads that resolve its
      unresolved calls, a read that resolves the sent reset is still sent and the unresolved
      calls stay unresolved until it answers, and the screen shows the key possibly registered,
      the activation possibly armed and the server possibly in rescue, but no key possibly
      written, since no such job's intent is journaled. Afterwards a session binding, a
      re-entry, an association, a retry, an acceptance, a relabel, a reinstall and an
      abandonment through that entry are each refused, also after export and Restore, and
      neither continuing disposition sends a call; the entry is not shown as Failed and keeps
      its index and mapping. Through a Replace, and after a Restore from the new seed's sheet,
      the entry keeps its bar and the same refusals hold; its Replace cases are `CNF-20`'s.
      Record it once every call of the flow is confirmed and the key is
      written: the same refusals hold and the screen shows a key possibly written. Record it at
      the root-label stop: the kept reset back is no longer offered. Record it while a session
      binds the machine: it is refused. Fail its append: the entry is not barred. A model, a
      timer, a listing or a label cannot record it. Each recorded bar's screen tells the
      operator to export a new sheet. A card for the intended server makes a new entry at a new
      index.
      (n) Give the journal an entry that maps a server number, each in its own run: one a
      session binds, one stopped at the root-label stop, one carrying the wrong-server record
      of (m), also after a Replace and after a Restore from the new seed's sheet, one completed, and one under another account reference; and separately one whose
      association for that number was quarantined with retained qualifying identity evidence.
      Present the flow's card naming that number: approval is refused, the holding entry is
      shown, nothing is journaled or reserved and no call is sent. A card naming a server number
      no entry holds is approved, also when the journal holds other entries under the same
      account reference and an association mapped for another number.
      (o) Each in its own run, with otherwise eligible inputs: an approval rendered on Replace's
      card, and one rendered on a session's card, offered as this flow's approval, each is
      refused and nothing is sent. While the flow runs, a reinstall, a stop, a second key's
      registration, a
      rescue deactivation and a key deregistration are each refused at dispatch and not sent,
      and so is a call of the flow naming another server number. With the journal set up so that
      a session binds the flow's entry, or a command hold or a standing destructive disposition
      stands for it, each in its own run, the flow's next call is refused and not sent. Restart
      the harness after the card's approval and before the root-label check, once with a call's
      response lost: the grant has not ended, that call is reconciled before any other call of
      the flow is sent, and the flow's next call is sent only once the operator approves it
      again.
      (p) Each in its own run: the card shows the facts `STA-18`'s listing reads for the server
      as the vendor's word at one moment, says that no saved record ties this server to this
      harness, says that approving resets the server into rescue, rebooting whatever runs on it,
      and that approving writes the harness's client key into the `authorized_keys` of a root on
      its disks, and
      is not approved until the operator enters its
      server number; with a different number entered it is not approved. A card whose admission
      would record `quarantined/alias_unavailable`, among them one naming a number no entry
      holds while the journal holds an association quarantined for another number and one while
      it holds only an unavailable-identity risk record of an entry under another account
      reference, is refused
      with the risk records shown, and nothing is journaled or reserved. With the fresh seed
      lacking its ceremony record, the flow's relay pass is not allocated and no call of the
      flow is sent. With the pass allocated (`CHN-16`), each in its own run: with Robot's
      build-named host not yet recorded on it, no tunneled Robot call is sent; with a
      `/boot/{n}/rescue/last` response that carries no server number or another one, no server
      host is journaled, no addition is signed and nothing dials the server; with the matching
      read journaled and the server host's addition not approved, no job or login dials the
      server, and the card's approval supplies no destination approval; a server host taken
      from an account listing, relay metadata or model text is refused. With the matching read
      journaled and that concrete addition approved and recorded, the flow's jobs dial the
      server through the relay. A server with
      two roots whose labels read in `STG-20`'s form takes the root-label stop: no key is
      written and only the reset back stays, also when one of the two is a whole disk without a
      partition table. So does a server with one such root beside a possible root whose label
      probe does not resolve, each in its own run: a device every read of which fails, one
      whose probe read returns only part of what it asked for, one whose probe returns empty
      output, a partition whose probe finds more than one file-system signature, and one whose
      signature the job does not recognise. Give a server one such root beside a BIOS-boot
      partition carrying no file-system signature: the root-label stop is not taken and the key
      lands in the labelled root. Give a server one such root beside a partition whose only
      signature is one plain swap area, each in its own run with the swap area unlabelled and
      with a label in `STG-20`'s form: the root-label stop is not taken, the key lands in the
      labelled root and nothing is written to the swap partition. In each of these runs the
      job's captured output lists every
      partition, and every whole disk without a partition table, that the rescue kernel lists on
      the server's disks, with each probe's result: in the BIOS-boot run the BIOS-boot
      partition's as no file-system signature, and in each swap run the swap partition's as one
      plain swap area.
      A scoped read meeting a root it cannot read, or a
      key file holding anything but one public key, refuses, and the reset back is neither
      offered nor sent. Neither `ready_to_reset` nor the scoped read opens a private key file,
      and nothing of a file either refuses is journaled. Each one's captured output, and so the
      journal's copy of its job record, holds each key it reads as its family and fingerprint
      and no key bytes. With a scoped
      read journaled and its
      reset back confirmed, a later installation's first durable prerequisite read of that
      machine sharing a fingerprint with the scoped read withholds the offer, and no connection relies on the scoped read; after a Restore from an
      exported sheet the scoped read withholds nothing. Stop the flow once the rescue
      activation is confirmed and before the reset into rescue's intent: the screen shows the
      server as not reset by the flow, the activation possibly armed and the key registered,
      and no deactivation is sent. Stop it with the activation's intent journaled and its
      response lost: the screen shows the activation possibly armed, and the read that
      resolves it is still sent. Stop it before the key registration's intent is journaled:
      the screen names no key. After an
      operator stop with the reset into rescue unconfirmed, the read that resolves it is still
      sent. A completed flow's screen names the key it registered at Robot, and no
      deregistration is sent.
      (q) Decline the acceptance, confirm the reset into the installed system and let the
      new-key login succeed: the migration stops unfinished, no relabel intent, relabel write or
      key removal is sent, the label still reads `a-7`, and the new key and every earlier key
      remain. Migration, Replace and revocation are not reported complete, also after restart,
      and nothing is retried. The
      shown id is `b-0` marked unconfirmed, the harness says no ordinal was accepted, and `a-7`
      is beside it as an as-of observation, never as its id. Re-entry then binds a session, and
      in it a return to rescue without a destructive reinstall finds the root labelled `a-7`:
      the install brief surfaces it, and neither erases it as the predecessor, resumes it nor
      treats it as found complete. In its own run, give the one root the label `b-0` before the
      flow and decline its acceptance too: after the stop, a read showing `b-0` ends no mark, and
      the brief surfaces that root the same way. After a destructive reinstall of the machine is
      dispatched, that dispatch derives 1 and the root is the approved predecessor.
      In its own run, give the machine index 0 and its one root the label `0-1`, and stop as
      in (q): the shown id is `0-0` marked unconfirmed, with `0-1` beside it as an as-of
      observation. After a destructive reinstall of the machine is dispatched, which derives 1,
      the shown id is `0-1` and the harness says that a label it read before the dispatch
      equals it; the install brief surfaces the root labelled `0-1` and stops, and neither
      erases it as the predecessor, resumes it nor treats it as found complete, although the
      rescue rekey's own pin is on record. In its own run, after the harness's statement,
      remove the root labelled `0-1` before the install's probe, let the install format a root
      labelled `0-1` and record its installed-system pin through `ready_to_reset`, then
      interrupt it: that root is kept as this installation's. A second destructive reinstall,
      once dispatched, derives 2, and the root labelled `0-1` is the approved predecessor. In the first (q) run, where no
      label the harness read equals `b-1`, the harness says nothing of the kind, and after the
      reinstall's dispatch an interrupted install whose root carries `b-1` is resumed.
      (r) Stop as in (q), then export and import: the stop, with the migration, Replace and
      revocation left incomplete, the unknown earlier installations, the unconfirmed mark and
      `a-7` as an as-of observation round-trip without the journal. No acceptance, earlier
      group, observation, pin or empty-history placeholder is invented, and (q)'s surfacing of
      the root holds after the Restore. Stop as in (q)'s `0-1` run, then export and import
      before the reinstall's dispatch: after the dispatch the harness says the same of `0-1`,
      and the install brief surfaces that root the same way.
      (s) Where the flow offers an acceptance for a root whose label reads an ordinal above
      9 999 999, such as `a-12345678`, accept it: the acceptance is refused before it is
      recorded, nothing is journaled as accepted, the label is shown only as an as-of
      observation with no proposed id, and a successful new-key login then stops as in (q), with
      this label in place of `a-7`.
      Boundary-crossed and destroyed-data.
- [ ] **CNF-87 · BLOCKING** The LNVPS path's relay uses the selected `/v2/` profile and a
      hand-recorded pass (`STG-18`; [paid-tcp-relay][relay-source] PAS-6). Demonstrate fresh
      challenge, unknown-key and replayed-signature refusal, recorded-only destination
      reachability, configured timing limits, challenge/AUTH/OK ordering, binary-before-OK
      and text-after-OK termination, **no dial before the AUTH is accepted** and no application
      byte before OK. Use the shared WIR-4–WIR-10 and WIR-12–WIR-13 cases below. Purchase and
      quota accounting remain outside this check. Boundary-crossed.

      For the `/v2/` profile, pass [paid-tcp-relay][relay-source] CNF-3–CNF-5, CNF-10,
      CNF-12–CNF-14 and, for publisher discovery, CNF-21. For the publisher default, apply the
      coverage and barrier cases in `CNF-113` for the corresponding parts of shared CNF-12 and
      CNF-14. Include pacing across restart,
      concurrent replicas, aliases and domain moves in either publisher-default mode. For a
      fixed-locator move, also verify pass-state continuity under `CHN-19`. When event-derived
      state is lost, show conservative restart refusal. Demonstrate that pass edits are acknowledged
      only after inclusion in the running relay's authoritative state, including failed reload refusal,
      hand retirement/removal during pending, quiet and active connections, cancelled work
      and late successful dials. Include expiry and unrelated-destination positive controls.
      For the publisher default, pass the other hosting cases in `CNF-113` as well.

      Observe attempted outbound initiation at the relay during refused AUTH, with a positive
      control that detects a deliberately early attempt even when no destination accepts it;
      separately observe no application bytes reaching the destination before OK, with its own
      positive control (shared CNF-4). Client refusals/timeouts prove neither assertion. The
      live integration matrix covers client-observable challenge/AUTH/OK ordering, admission
      refusals, recorded-only reachability across the selected relay's coverage, pacing and the
      required `/v2/` frame/termination behavior observable by its selected client API. Supported
      behavior does not narrow the selected protocol. Do not assume live-service loopback/private
      listeners, fixture pause controls or internal event logs; adapt client cases explicitly.

      On the LNVPS path, apply shared CNF-9 to hand retirement and
      destination removal; require its signed-revocation demonstration before paid/public relay
      access, as the admission table specifies. Shared wire duties and fixtures have their single
      home in that set. For STA-17's manual replacement, confirm publisher retirement of the
      old pass; do not substitute hand retirement for the signed-revocation demonstration.

      **Fixed publisher locator (`CHN-19`, `TRU-A2`).** With only the fixed-locator bundle
      input, connect to the compiled `wss://` URL. `CHN-19` says "The build MUST reject a
      `url` outside … WIR-14's public base URL form". Show that the build rejects an otherwise
      equivalent spelling with the explicit default port. Observe no runtime discovery traffic.
      In the trust display, verify the named operator and both disclosures. `TRU-A2` says the
      display "MUST identify the URL as compiled into the build and state that it provides no
      signed continuity or withdrawal". For loss of access, `TRU-A2` says "It MUST state that if
      the relay moves and its former domain stops serving it, older builds lose access to that
      default until replaced". Change the bundle locator and verify that the original build still
      selects its compiled URL and the rebuilt application selects the replacement. Verify
      byte-exact challenge/AUTH binding, including mismatch refusal before AUTH, and round-trip
      the recorded pass through Restore as a direct locator with the same URL and holder key.

      Restore a valid sheet carrying a publisher locator and a signed event naming a different
      URL. `CHN-19` says "A fixed-locator build MUST keep recovered publisher locators
      recorded and blocked". After Restore, initiate a publisher-default connection and verify
      that it uses the compiled URL. Separately attempt to connect with the recovered publisher
      pass and verify refusal before any connection attempt for that pass. Observe no runtime
      discovery traffic during Restore or either attempt. Verify that re-export preserves the
      blocked publisher locator and its signed record.
      `CHN-19` says "Restore MUST apply the signed-record validation and high-water merge rules
      above and preserve the resulting records on export". Restore another valid sheet with an
      older signed event for the same publisher and verify that re-export still carries the
      higher-ranked record. Then attempt to Restore a sheet carrying a newer event for the same
      publisher with a valid event ID and an invalid signature. Verify that the invalid event is
      neither merged nor exported and that re-export still carries the previously retained record.
      Make this case fail when Restore signature validation is disabled. Make the case fail if the
      recovered URL is used or the retained locator or record is dropped.

      **Direct locators in either mode.** Demonstrate explicitly entered bring-your-own without
      a usable publisher default (`CHN-11`). Explicitly convert a version-3 URL as direct even
      when it matches a published URL. Preserve historical locator bytes and block a nonconforming
      value pending explicit correction (`CHN-19`, `STA-22b`).

      **Publisher-signed relay discovery.** For a build that selects discovery, demonstrate
      `CHN-19` and `SEC-8` with controlled signed-event fixtures and the
      publisher's public announcement: valid discovery and cached-within-expiry use; bad id,
      signature, key, schema and newly fetched future timestamp refusal; bounded fetch failure
      with and without a valid cache; expiry and empty withdrawal without fallback below a
      retained high-water event, including after local replay and sheet Restore when that record
      survives locally or in the sheet; greatest-timestamp/smallest-id ordering; discovery while
      the former TCP host is unavailable using an independently hosted endpoint; URL-order
      attempts and byte-exact challenge/AUTH binding; no retargeting of an open connection; and
      refusal of list-carried destination, host-pin, capability or policy changes. Open each
      configured alias under its own public origin and verify the matching advertised and AUTH
      names, another-alias refusal before dialing, and a non-default public port.

      Demonstrate that a retained withdrawal survives restart, concurrent discovery completion and
      an older sheet, including completion of a slower attempt after a newer record was retained.
      A retention failure blocks publisher-default contact. Separately demonstrate a fresh Restore
      whose sheet lacks the withdrawal, with discovery withholding or lacking that successor: an
      older still-unexpired signed event may be selected, and the display does not claim
      newest-state knowledge. Do not claim this proves that a conforming publisher or an honest
      current mirror has forgotten a still-valid successor.

      Export and import a version-4 locator and retained withdrawal. Import a correctly signed
      recorded event whose timestamp is ahead of the importing clock: preserve the event, block
      the publisher route while it is future, and do not reveal an older locator or reject
      unrelated valid sheet data for that clock difference. Show that a recovered publisher-key
      mismatch remains recorded and blocked until explicit migration. For the applicable cases in
      each mode, record the observed outcomes and make the relevant case fail when each guarded
      refusal is removed.

- [ ] **CNF-113 · BLOCKING** Publisher-default hosting admission (`CHN-11`, `ARC-41`):
      inspect the effective admitted pod/init configuration, actual forwarding/TLS termination
      path, host collectors and all operated retention surfaces. Demonstrate relay-process TLS
      over L4 passthrough or a dedicated public port, with no destination-logging proxy or
      traffic/logging sidecar. Include certificate issuance/renewal, malformed requests,
      handshake failures, plaintext-origin and redirect/error paths, with no destination logs
      or plaintext fallback. Use [paid-tcp-relay][relay-source] CNF-19 for browser-accepted WSS
      and plain-ws refusal at the actual public origin; trusting a fixture certificate is not
      that public-origin check.

      Apply shared CNF-16 to the complete operated traffic/collection/storage path for
      successful, refused and sparse attempts: ingress/L4 forwarding, relay output/files,
      operated resolvers, node/network flow telemetry, error/debug/trace channels, metric
      labels/exemplars/series, collectors, rotations, backups and joined stores. Include
      retained source-IP/time-only records, connection-derived metrics and collector exports;
      deliberately retaining an event record or event-derived series makes the check fail.
      Identify observers outside operator control. Bounded/static inspection cannot establish
      historical absence of logs or deployment silence.

      Demonstrate shared CNF-14 with complete current self and declared environment
      inventories: pod/workload, underlying node, service/public front door, pod/service
      ranges, control-plane/metadata and shared-host services, including public addresses and
      both families. Refuse a missing, stale, invalid or empty inventory. The relay cannot
      know what an inventory leaves out: as admission evidence, compare it entry by entry with
      the deployment's own addresses, and show that the comparison fails when a required entry
      is removed from an otherwise valid file. Include registration and every-dial checks,
      changed queued-dial inventory and DNS/normalized forms. Exercise the loopback resolver,
      fixed LND address and other addresses in its Service CIDR as literal and resolved
      targets. Verify address refusal at registration and every dial, including attempts using
      the permitted SSH port.

      Demonstrate public IPv4 SSH to an eligible recorded host and refusal of an unrecorded
      host. For an eligible recorded host, exercise TCP/53 and another forbidden port and
      expect `address`. Show that recording refuses an eligible public IPv6 literal and a
      hostname with only eligible AAAA answers. For the tunnel's own refusal of both, seed the
      pass record in an isolated relay, since recording would never admit them. Exercise valid
      mixed A/AAAA answers with an IPv4 success, and mixed answers containing a forbidden
      address in either family with address refusal. Demonstrate a failed lookup, a name
      without addresses, an unavailable resolver, a timeout and a DNSSEC failure
      independently, at recording and in a tunnel. For each tunnel refusal, check the refusal
      frame, close code and absence of a destination dial. Verify unavailable-coverage
      reporting and withhold an equal-view claim until an eligible external route for any
      omitted coverage is demonstrated. Include the source-privilege refusal of an equal-view
      claim (`ARC-41`).

      Test the independent workload-selecting barrier from the selected workload's network
      identity in isolation from the application checks. Exercise allowed public SSH and denied
      non-policy ports, self and environment routes in both families. Record the effective
      enforcement, host and node exceptions, routing and NAT, including absent IPv6 routing.
      Exercise each declared infrastructure flow with its workload identity, and check nearby
      addresses outside its eligible scope and undeclared ports. Show which infrastructure
      flows remain reachable from the relay pod outside the independent barrier. Verify that the
      LND gRPC peer must match its TLS pin and that the credential permits only invoice creation,
      invoice lookup and node-state reads. Deliberately opening a forbidden rule must make the
      isolated enforcement check fail. Local namespace and firewall tests cover their tested setup.

      Separately inspect effective deployment routing/admission, running image, inventories,
      collectors, mounts/retention, TLS/certificate renewal, replica/reload configuration and
      pacing continuity, with bounded synthetic canaries and required observation controls.
      Bind that deployment to the implementation/artifact, effective configuration and live
      public base used by `CNF-87`. Record required unavailable assertions as pending admission
      blockers; source/static and isolated results alone never pass this item. Relevant
      operated-path changes invalidate affected evidence as the relay evidence introduction
      specifies. Boundary-crossed: publisher hosting must not grant an internal network
      position or retain connection history.

## Capability applicability and admission
<a id="stage-applicability-and-admission"></a>

This table is exhaustive; every new CNF item must acquire a row before it can gate a capability.
The paths and capabilities are `06-first-stage.md`'s (`STG-21`, `STG-22`, `STG-23`). **Required** means the report for that row's capability must
include passing evidence, even for PRE-SCALE items promoted by `STG-*`. Measurements must have
recorded values. Later features remain unavailable until their BLOCKING checks pass; deferral
never enables an untested capability. A broader deployment still applies the PRE-SCALE
promotion rule above.

| Applies when | CNF items | Interpretation |
|---|---|---|
| The LNVPS path: required before the LNVPS path delivers a machine to an operator and before anything the delivery gate below lists is enabled | 1–7, 10–17, 21, 23–26, 28–30, 32, 34–35, 37, 39–44, 49–56, 66–73, 78–79, 81–83, 87–91, 93–95, 99–104, 109–111, 112, 114, 116 | One live LNVPS machine on catalogue plain Arch with no tenant, an initial session from the owner's goal and the later session `STG-9` requires (item 108) with a goal of its own, created through a typed adapter. First contact uses `CHN-R7`'s published-key route; item 23 requires no contact during its wait and item 109 requires published-pin admission, freshness, pin checking and disclosure on the integrated harness. Its new job-read pin admission, initial-group opening by a job read, and job-read attempt after a published pin belong to the dedicated row; its unused attest admission, initial-group opening by an attest, and consumed-introduction case belong to the attest row. This row keeps every case against earlier job-read and attest pins, on pins a Restore brings in, including item 84's "an initial empty group opened by a job read or attest". Synthetic unbound identities exercise 6 and 26. Item 7's growth and subset cases, and item 91's two-machine case, use fixtures until the untyped-scope, jump-host and sets-above-one row passes. Item 110 runs here the cases its own text assigns to the LNVPS path. Item 12 is exercised with a hostile goal and a hostile fetched document; its untyped-scope restatement, and item 14's, wait for the untyped-scope, jump-host and sets-above-one row. Item 14 covers any root password the typed adapter's response carries. Item 23 covers unpinned-first-contact refusal; its attest-window case applies where attest is enabled, and its jump-host label waits for the untyped-scope, jump-host and sets-above-one row. Items 18 and 61 remain route-specific attest checks, required before enabling that route, not requirements of this row. Items 24 and 66 apply wherever the installation is pinned, and item 67's and item 93's unpinned cases wherever it is not; NixOS evidence is required before enabling NixOS. Interrupted resume (`STG-12`) is carried here by items 37, 39, 40 and 54–56; item 86's cases are a rescue boot's, and stay the test bed's. Item 95's LNVPS-path cases all require integrated evidence (`OPN-28`); cases (e) and (f) run here on M alone: every assertion but their A/B output-release assertions and case (e)'s copied-key assertions, which belong to the untyped-scope, jump-host and sets-above-one row. Item 53's `delivery_reboot` cases belong to the dedicated row: the own-record settlement and its append/replay cases; the hold after the journaled yes, including after the reboot settled; the missing-yes and wrong-call settlement refusals; the command in flight at the yes and its held unjournaled yes; the stopped pending-check case; the late new-boot record under a destructive disposition; and the rescue-return halt with its paired installed return, including its `exec` case. LNVPS's typed-restart survival evidence, its typed-restart settlement refusal, its typed-restart hold after the journaled yes including after the reboot settled, its typed-restart stopped pending-check case, the `exec` of the same reboot bytes and every other item-53 case stay here. Item 55's `delivery_reboot` settlement belongs to the dedicated row; the rest stays here. Item 50 covers the delivery check; its scanner half waits for scanner enablement. Item 10 covers local ledger persistence; its sheet-export half is the recovery row's. Item 72 covers local allocation; imported-state cases are 84. Item 81's migration case waits for self-host migration, which is not specified as offered. Item 32 covers the typed adapter's origin. Items 68–71, 78 and 88–90 apply to the procured inference path; bring-your-own and local inference have no aggregator to test. Item 88 uses injected list fixtures the way 17 uses an injected response. Item 42 covers placed secrets; its untyped-scope half waits for the untyped-scope, jump-host and sets-above-one row. Item 104 covers the LNVPS invoice and `ARC-30`'s TLS provenance, with no exemption; its untyped-scope case belongs to the untyped-scope, jump-host and sets-above-one row. Item 26's deletion-check case is required before the deletion check (`SEC-4`) is offered for a machine the abandonment flow stopped, not before the LNVPS path delivers a machine (`tw-txp` comment 91000001); T44's identity gates it. Until that case passes, the check is unavailable for that use, and that machine stays shown as existing and billed with its duties open. That case gates this use alone and admits neither the Replace use, which item 20's deletion-check case gates under the recovery row, nor the in-setup rung's use, which governs a machine the in-setup rung stopped even when its setup is later abandoned. |
| The LNVPS path: publisher-default hosting | 113 | Required before admitting the publisher default, and before the LNVPS path delivers a machine to an operator with it or anything the delivery gate below lists is enabled with it. Include the effective-deployment and live-origin evidence and the declared infrastructure exceptions under `CNF-113`. Isolated results remain recordable while required deployment assertions are pending. Admission requires passing deployment evidence. Bring-your-own and self-hosted migration use the shared requirements. |
| The LNVPS path: record measurements | 45–47 | Require the integrated browser channel, not the rehearsal's timings. |
| The LNVPS path: model-written check reports | 107 | The report label, verdict isolation and absence of automatic re-execution are required before the LNVPS path delivers a machine to an operator and before anything the delivery gate below lists is enabled. |
| The LNVPS path: re-entry | 108 | `STG-9`'s later session, re-entering over the same pin and re-running the check, is required before the LNVPS path delivers a machine to an operator and before anything the delivery gate below lists is enabled. Item 93's re-entry case runs with it, using a placement or rotation in the re-entering session. |
| The LNVPS path: recovery export/import and Replace | 19–20, 84, 115 | Before maintained cloud delivery: export, Restore, allocation refusal, no-sheet cloud recovery and partial-Replace cases pass, with item 10's export case. No-sheet cloud recovery adds no destructive authority (`STA-15`). Where existing authorization admits a destroy and recreate at LNVPS, `ARC-22` owns both forms: a destroy is a stop with renewal off, and a recreate is a reinstall that is a new first contact and cannot reuse the old pin. With the old seed or index missing, item 84 checks that stop, reinstall and deletion confirmation are shown as unavailable (`STA-17`, `STG-21a`). Item 84 checks `CHN-R7` provenance, earlier and refused publication knowledge, and pending pin retirement through sheet export and Restore; item 109 checks fresh admission after reinstall. Item 20 uses the manual publisher-confirmed pass retirement/enrollment route. Item 115 covers journal loss and stale local-store backups on the maintained-cloud path, using item 20's migration cases; it adds no dedicated relabel, rescue, `delivery_reboot` or attest case. Only item 20's relabel cases and item 84's Robot rescue case wait for the dedicated row; signed pass revocation waits for the paid/public row. The deletion check (`tw-ae7` comment 82000001) is specified, not enabled: `SEC-4` grants its authority, `SEC-5` row 1 covers it, and `ARC-21` and `ARC-22` name it as the reader behind "until deletion is confirmed under the LNVPS operation contract". Item 20's other Replace cases rely on no evidence from it; they hold Replace incomplete without it. T44's identity gates it, as it gates every route. Its use for a machine the in-setup replacement rung stopped, whatever that machine's setup's later state, is admitted with the in-setup replacement order (the next row). Its use for a machine Replace's own flow stopped, the old machine of an LNVPS Replace rebuild, is offered only once item 20's deletion-check case passes (`tw-txp` comment 91000001); until then the check is unavailable for that use, and that machine stays shown as existing and billed with its duties open. The old machine keeps one operator start per check under `SEC-4` unless its Replace old-machine card (`STA-17`) is recorded, whose recorded facts then carry its follow-up reads under this same gate. That case gates this use alone: it is not required before maintained cloud delivery, and it admits neither the abandonment use, which item 26's deletion-check case gates under the LNVPS delivery row, nor the in-setup rung's use. |
| Before enabling the in-setup replacement order at LNVPS (`tw-ae7` B+E) | none yet: no item is defined yet, so the order stays unavailable | B+E (`tw-ae7`) is specified, not enabled. It is unavailable until all of these hold: a selection criterion for a setup with no declared bound, and the capability to meet it, exist (`OPN-27`; `tw-ae7` comment 60000001); completion on arrival and the deletion check, for the machine the in-setup rung stops (`tw-ae7` comment 82000001), have passing integrated evidence; T44's ADR-0042 identity has landed; the delivery gate below holds; and an owner admits the order. Until then `tw-ae7` C governs every LNVPS setup. Once admitted, B+E governs every no-bound LNVPS setup, one machine included. That evidence covers at least these cases (`ARC-15`, `ARC-22`, `SEC-4`). A replacement order before the old machine's stop, renewal-off and terminal reconciliation have finished is refused; once they have, the order proceeds with no wait for confirmed deletion, and the replacement is useful while that deletion is pending. The replacement is refused when it would run under the old entry's approval or reuse its allocation or per-machine identity, when it departs from its own approval's original structured facts, when the unavailable-identity exclusion bars it and while a hold stands that bars it; a disposition of the old machine's stop or renewal-off never counts as their confirmation. The replacement's delivery is what its entry contributes to the setup's completion, with no wait for the old machine's deletion and nothing else the setup needs to finish changed, while the old machine stays shown on the opening screen as existing and billed, with its cost and the vendor's stated deletion date, and its exposure and placed-secret duties stay open. After that delivery the abandonment flow does not reach the old machine, while the deletion check does. This row alone governs the check for a machine the in-setup rung stopped, whatever that machine's setup's later state: once the row holds, the check is offered for it whether its setup finished or was abandoned. In the mixed case, a machine the in-setup rung stopped whose setup is then abandoned while item 26's deletion-check case has not passed, the check is offered or not by this row alone. Even under a disclosed Abandon card, that machine keeps one operator start per check under `SEC-4`; later abandonment supplies no follow-up-read permission. The check makes only `STG-21a`'s deletion reads under that machine's own recorded key, a mutating call or another machine's key is refused, and without T44's key it is unavailable and makes no read. The replacement and the check give no session or flow authority over the old machine it did not already have. |
| Attest first-contact route | 18, 23 (attest-window case), 61, 74–75, 109 (attest admission) | Before enabling attest at any vendor that accepts boot configuration, including one used for a jump host. This row does not gate the LNVPS path. |
| The dedicated path: the construction test bed | 20 (relabel cases), 22, 38, 48, 53 (`delivery_reboot` cases), 55 (`delivery_reboot` case), 62–64, 80, 84, 85–86, 109 (job-read admission), 110, 117 | The Robot dedicated path's own checks, including item 20's relabel cases, only item 84's Robot rescue case, item 53's `delivery_reboot` cases, as the LNVPS-path required row lists them, item 55's `delivery_reboot` settlement case, and item 110's reset-into-rescue, harness-composed `delivery_reboot` and `replace_root_label` refusal cases, and item 117's rescue rekey cases. Item 22 also covers the ordinary ceremony's consumer-side destination source and admission; its signed-addition cases apply where the ceremony makes signed additions, while source-before-dial cases also cover pre-recorded passes. Their by-hand evidence stands (48 is recorded), construction exercises them on the test bed, and they pass on the integrated harness before a dedicated-server path is offered to an operator, which is not before the admission group's gates pass (`STG-23`). While `STA-16`'s hold stands, item 84's Robot rescue case and item 117, except the checks its (b) names for the hold, gate the rescue rekey and not that offer. Items 62–64 also apply to any typed adapter that rides the pinned tunnel, the LNVPS path's included if its vendor refuses a browser origin. |
| Untyped scopes, the jump host, sets above one | 7, 12, 14, 23, 27, 29, 31, 33, 42, 91–93, 95 (cases (e) and (f)'s A/B assertions), 96–98, 104–106 | Before enabling an untyped scope, an untyped vendor scope, the jump-host route or a bound set of more than one machine. Item 95's cases (e) and (f) cover A/B output release only after both pastes until M's destruction is confirmed, and the releases and refusals after it; case (e) also covers the copied key on A redacted. Items 7 and 91 cover set growth, subsets and two-machine sets; items 12, 14 and 29 their untyped-scope cases; item 23 the jump-host label; item 42 the untyped-scope half of the trust display; item 93 the jump-host, untyped-scope and larger-set modes, each accepted at the act it governs and restated, with their re-entry and reinstall cases; item 104 an invoice decoded from an untyped response, where the vendor invoices; item 105 the untyped hold's every-job, same-origin, successor and permission-lifetime cases. Item 92's multi-tenant case gates sets above one; its independence-bound case gates the first profile that declares a bound. Repeat item 17 against real untyped responses. |
| Application inference keys | 118 | Before the harness offers `place_inference_key` (`ARC-1b`), on the procured path; until it passes, the request is refused, no card offers "Create key", and no key card presents `ARC-36a`'s classification question. Every case, the operator's Revoke and the key card's question included, passes on the integrated harness. |
| A vendor with a prepaid balance and no account | 120 | Before such a vendor is offered (`ARC-30`, `SEC-5` rows 27 and 28), with item 20's cases for the machines bought there. |
| Post-harness handoff | 8, 77 | Before enabling any profile that declares one; none is enabled before the admission group's gates pass (`STG-23`). |
| Scanner and advisory monitoring | 9, 36 | Also complete item 50's scanner case before exposing scanner results. |
| Paid/public relay access | 57–60, 65, 76 | Before enrolment opens beyond the publisher's fixed record, including item 60's signed pass revocation. The LNVPS path uses item 20's manual retirement route and still requires 81 and 87. |

**CNF-17's LNVPS-path evidence uses an injected response fixture** through the common
credential-redaction boundary. This does not enable untyped calls. Repeat it against real
untyped responses before enabling scopes.

**A witness file emitted by the formal companion is a fixture in this sense** (ADR-0032). A
pass against one is evidence about harness knowledge only — never about external state, about
the order of an effect and its append, or about concurrency, which stay with the items that
inject those faults — and the test record names the file, its bound and the implementation
revision. An item may cite a witness file as one input to its test and never as the only
evidence it accepts.

The [confinement fixtures](docs/design/confinement-witnesses-v2.json)
([schema](docs/design/witness-file-v1.md#confinement-schema-2)) are optional inputs for
`SEC-5` exact matching, `SEC-1` and `ARC-4` command admission, and `STA-23` and `ARC-31a`
End and accounting checks. The device edits exercise the separate M12 rule.
Record the observed outcome at each step, including refusal of the marker junction.
The deliberately unguarded side of that pair should differ. Applicability is unchanged.

**Before the first live harness run:** pass the build gates (1–4), the derivation and
envelope gates (82–83), and fixture-based refusal/recording cases for every BLOCKING boundary
in the LNVPS-path rows above; a run on the dedicated test bed also passes the disk-selection gate (85)
first. The test record must identify what used fixtures. Then an operator may authorize a
bounded live run against a disposable machine and a funded, capped inference account.
Live-only checks are completed during that run, not asserted before it. No production data
and no application secret is admitted by a fixture pass.

**Before the LNVPS path delivers a machine to an operator, and before enabling any of: an
untyped scope or untyped vendor scope, the jump-host route, a bound set above one, a second
vendor (`OPN-5`), the in-setup replacement order at LNVPS, or any capability in the admission
group (`STG-23`):** this delivery gate requires that all required rows above pass on the
integrated harness, `STG-14` supplies physical Android evidence, and measurements are recorded. The
ad-hoc profile, the harness's machine-class questions and the signed lockdown checklist
(`OPN-14`) must exist in the signed bundle, and the operator's approved declaration in the
journal (`CNF-49`); a missing one fails the gate rather than being replaced by an essay.
Item 95's cases pass on the integrated harness (`OPN-28`); the key design already permits
construction. T48's minimum secret byte length is set and item 94 refuses a shorter value
before the gate passes under `SEC-5`'s settled bound. The gate also
waits for T44's coordinated implementation of ADR-0042's decided vendor identity and recovery
behavior: Restore and Replace are demonstrated with that identity after its format is available,
never with one supplied ad hoc for the test. The accepted first-contact route is `CHN-R7`; its integrated checks in items 23 and 109 still gate it. The recovery row, the
model-written check reports row and the re-entry row also pass.
No tenant's artifact gates the LNVPS path; lnrent's delivery declaration, briefs 2–3 and the
Robot lockdown checklist gate the admission group (`STG-23`). Rehearsal/prototype results do not automatically check harness items. This is the
distinction between being ready to construct and ready to deliver.

Every BLOCKING addition must name an irreversible family: escaped secret, crossed boundary,
destroyed data or money out. Tier labels and applicability are separate: a federation blocker
can remain deferred while an LNVPS-path PRE-SCALE behavior is required by that path.

[relay-source]: https://github.com/douglaz/paid-tcp-relay/tree/a32fe8de0a9a972d161221ea606fcee1ba0f3c97
