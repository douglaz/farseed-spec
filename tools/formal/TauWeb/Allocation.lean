import TauWeb.Req
/-! Module 1, allocation (ADR-0032's inventory): `STA-22`, `STA-22a`, `STA-22b` and the index
rules of `credential-format-v1.md`. The trace abstracts allocation identities and counters;
it does not represent typed relay locators, discovery events, the recovery-payload version or
CHN-19's monotone merge. Payload v4 does not change the derivation version or index identity.
The `restore` transition below is an allocation projection, not replacement of the complete
recovery store or a rule for overwriting discovery evidence.

The first clause carried is the credential format's role table (`STA-22a`): role number to
index family, which decides index sharing, and child-secret interpretation. The table is closed
— `row` is `none` outside the five roles — and its totality over those roles is decided.

The rest is the allocator as a trace. A `World` is the journal — harness knowledge: the seed
epoch, the derivation version, next-unused per family, the allocated entries with their
tombstones, the ceremony record, and whether the seed was restored from a sheet or store — beside evidence outside the journal: the last sheet the operator exported, the fresh seeds generated
(entropy), and `issued`, every identity the trace has ever reserved, since a key derived from it
may be on a machine. The theorems are over every trace from `init`; the witnesses are the
inventory's retained traps, decided.

`Params` lists the imported-seed, ceremony and unsent-terminalization guards. Each can be removed independently;
`tools/check-controls.sh` requires exactly its refused witness to turn red.

The unsent-terminalization amendment checks a complete local allocation prefix before any
approved create intent. `createReady` fences both approved intent and transport handoff against
terminalization, earlier possible send, import and an earlier seed epoch. These are serialized writer decisions, assuming
exclusive prefix custody, sole-writer exclusion and actual durable-append-before-handoff ordering;
no witness proves a writer lock, transport race or browser scheduling. A create event assumes
independent ordinary dispatch authorization; this module decides only its local allocation fence. Retained entry/predecessor
and machine mappings are opaque already-admitted inputs, never authority conferred by failure.

What the module omits: Replace's re-entry to remove the old keys from every maintained machine
(`STA-17`); the sheet's import checks — seed identifier, derived public keys, unique indices,
vendor inventory — beyond the counter rule the guard is, since a sheet here is always a copy of
an earlier journal and passes them by construction; derivation-version upgrades, so `version`
is `1` throughout; vendor association admission and session authority (retained mappings are opaque inputs); the ceremony models a completion and its durable append, not word entry, display,
passphrase handling or interruption before that append. A fresh seed is 128 bits of CSPRNG entropy; its freshness is taken as given, as
`nextSeed`, a counter outside the journal, rather than as a hypothesis on each theorem. -/

namespace TauWeb.Allocation

/-- The index families of `STA-22b`: machines, passes, handoffs. Roles in one family share
that family's index. -/
inductive Family
  | machine
  | pass
  | handoff
  deriving DecidableEq, Repr

/-- The credential a role derives. -/
inductive Credential
  | sshClient
  | attestSender
  | attestRecipient
  | relay
  | postHarness
  | attestAuthority
  deriving DecidableEq, Repr

/-- How the 32-byte child secret is read: as an RFC 8032 Ed25519 seed, or as a secp256k1
secret with a BIP-340 x-only public key. -/
inductive Secret
  | ed25519Seed
  | secp256k1
  deriving DecidableEq, Repr

/-- One row of the table: the three columns that decide index sharing, the credential derived,
and secret handling. The public-key encoding stays in the Markdown, as prose in the last
column. -/
structure Row where
  family : Family
  credential : Credential
  secret : Secret
  deriving DecidableEq, Repr

/-- The number of roles the table defines; `total` decides that every number below it has a
row and `closed` proves nothing above it does. -/
def count : Nat := 7

/-- The role table of `credential-format-v1.md`, keyed by role number. -/
@[req "STA-22a"] def row : Nat → Option Row
  | 0 => some ⟨.machine, .sshClient, .ed25519Seed⟩
  | 1 => some ⟨.machine, .attestSender, .secp256k1⟩
  | 2 => some ⟨.machine, .attestRecipient, .secp256k1⟩
  | 3 => some ⟨.pass, .relay, .secp256k1⟩
  | 4 => some ⟨.handoff, .postHarness, .ed25519Seed⟩
  | 6 => some ⟨.machine, .attestAuthority, .ed25519Seed⟩
  | _ => none

/-- Every role number below `count` except the reserved 5 has a row. -/
@[req "STA-22a"] theorem total : ∀ n, n < count → n ≠ 5 → (row n).isSome := by decide

/-- No role number at or above `count` has one: a new algorithm needs a new role, never a
reinterpretation. -/
@[req "STA-22a"] theorem closed : ∀ n, count ≤ n → row n = none := by
  intro n h
  obtain ⟨k, rfl⟩ := Nat.exists_eq_add_of_le' h
  rfl

/-- Machine family iff n ≤ 2 or n = 6: roles 0, 1, 2 and 6 share the machine index; roles 3 and 4 do not. -/
@[req "STA-22a"] theorem machine_index_shared :
    ∀ n, n < count → ((row n).map Row.family = some .machine ↔ (n ≤ 2 ∨ n = 6)) := by decide

/-! ## The allocator -/

/-- "Indices are integers from 0 through 2^31−1" (`credential-format-v1.md`): every index is
below this, and `admits` refuses at it rather than wraps. -/
@[req "STA-22a"] def indexLimit : Nat := 2 ^ 31

/-- The allocation identity: seed epoch, derivation version, role family, index. A structure,
never an alias, so two allocations cannot share one by a type error. The epoch is `STA-22b`'s
"seed identifier", numbered here: Replace is "a **new seed**" (`STA-22`), so a fresh epoch. -/
@[req "STA-22b"] structure Identity where
  epoch   : Nat
  version : Nat
  family  : Family
  index   : Nat
  deriving DecidableEq, Repr

/-- What the journal knows of an allocation: reserved, possibly with an approved create intent; created; or
a tombstone — failed or destroyed — that keeps its index. -/
inductive Status
  | reserved | created | failed | destroyed
  deriving DecidableEq, Repr

structure Entry where
  id     : Identity
  status : Status
  deriving DecidableEq, Repr

/-- Already admitted entry/predecessor and machine associations. Allocation terminalization
retains them; their independent admission and all session authority remain outside this module. -/
structure Mapping where
  allocation : Identity
  entry : Nat
  predecessor : Option Identity
  machine : Option Nat
  deriving DecidableEq, Repr

/-- `STA-22b`'s "next unused index for each role family (machines, passes, handoffs)". -/
structure Next where
  machine : Nat
  pass    : Nat
  handoff : Nat
  deriving DecidableEq, Repr

def Next.get (n : Next) : Family → Nat
  | .machine => n.machine
  | .pass    => n.pass
  | .handoff => n.handoff

def Next.set (n : Next) : Family → Nat → Next
  | .machine, k => { n with machine := k }
  | .pass,    k => { n with pass := k }
  | .handoff, k => { n with handoff := k }

/-- Which completion the operator chose; neither is a verified backup (`SEC-2`). -/
inductive Completion
  | fullReentry
  | skipped
  deriving DecidableEq, Repr

/-- The journal's allocation metadata and ceremony record for its current seed epoch.
`restored` means any imported seed with no Replace since, including a current sheet or
local-store backup; import cannot prove that no other canonical journal exists. -/
@[req "STA-22b"] structure Journal where
  epoch    : Nat
  version  : Nat
  next     : Next
  entries  : List Entry
  restored : Bool
  ceremony : Option Completion
  /-- Complete local approved-create history; absence after import proves nothing. -/
  createIntents : List Identity := []
  mappings : List Mapping := []
  sequence : Nat := 0
  /-- Admitted local terminal proofs, tied to identity and the checked sequence. -/
  failures : List (Identity × Nat) := []
  deriving DecidableEq, Repr

structure World where
  journal  : Journal
  /-- The last sheet exported (`STA-16`), as the operator holds it: the journal as it then was. -/
  sheet    : Option Journal
  /-- The epoch the next Replace mints. Entropy, so a lost journal does not rewind it. -/
  nextSeed : Nat
  /-- Every identity the trace has ever reserved, newest first. A key derived from it may be on
  a machine, so no loss of the journal rewinds this list either. -/
  issued   : List Identity
  pending : List Identity := []
  sent : List Identity := []
  deriving DecidableEq, Repr

/-- The imported-seed bar, widened to every import on 2026-10-16, and the generated-seed
ceremony gate added that day. Each guard has its own refused/admitted pair. -/
@[req "STA-22b"] structure Params where
  restoredAllocatesNone : Bool
  backupRecorded : Bool
  unsentFailure : Bool := true
  failureDurable : Bool := true
  senderFence : Bool := true
  deriving DecidableEq, Repr

/-- The allocator with `Params`’ guards present; one exact line per control mutation. -/
@[req "STA-22b"] def current : Params := {
  restoredAllocatesNone := true
  backupRecorded := true }

/-- No allocation under an imported seed, or under a generated seed without its ceremony
record; the family's counter must also be below `indexLimit` (no wraparound). -/
@[req "STA-22b"] def admits (p : Params) (j : Journal) (f : Family) : Bool :=
  !(p.restoredAllocatesNone && j.restored) &&
    (!p.backupRecorded || j.ceremony.isSome) && j.next.get f < indexLimit

/-- A ceremony completion takes effect only after its durable append. A failed append leaves
no new record, so an interruption before completion is still owed at the next unlock.
The operator-facing actions are “Check all words” and “Skip check”; this transition records
their completion choice, not backup safety. Their explanatory wording and the pre-display
app-switch warning stay in the Markdown; display, passphrase handling and word entry remain
outside this module's behavioral interpretation. -/
@[req "STA-23"] def ceremony (w : World) (c : Completion) (appended : Bool) : World :=
  if appended then { w with journal := { w.journal with ceremony := some c } } else w

/-- The identity a reservation in family `f` would take: this seed, this version, the family's
next-unused index. -/
def Journal.fresh (j : Journal) (f : Family) : Identity :=
  { epoch := j.epoch, version := j.version, family := f, index := j.next.get f }

/-- The reservation, "durably before any external effect" (`STA-22b`): the entry is journaled
reserved at the family's next-unused index and the counter advances, and the identity counts as
issued from this step — `STA-22`: "A machine's index is journaled before the create call and
never reused". Refused, the world is unchanged. -/
@[req "STA-22b"] def allocate (p : Params) (w : World) (f : Family) : World :=
  if admits p w.journal f then
    let id := w.journal.fresh f
    { w with journal := { w.journal with entries := ⟨id, .reserved⟩ :: w.journal.entries,
                                         next := w.journal.next.set f (id.index + 1),
                                         sequence := w.journal.sequence + 1 },
             issued := id :: w.issued }
  else w

/-- An entry's status moved from `from` to `to`, and nothing else: the one shape of every
outcome after the reservation. The counters never move here. -/
def mark (w : World) (i : Identity) (from_ to : Status) : World :=
  { w with journal := { w.journal with entries := w.journal.entries.map fun e =>
      if e.id = i ∧ e.status = from_ then { e with status := to } else e } }

/-- A received create success changes only its reserved entry. -/
@[req "STA-22b"] def settle (w : World) (i : Identity) : World :=
  mark w i .reserved .created

/-- The journal was not imported and the identity is under its seed. Only then does a missing
create intent say anything: an import may have lost one, and Replace clears the import mark but
does not bring it back. -/
def localEpoch (w : World) (i : Identity) : Bool :=
  !w.journal.restored && i.epoch == w.journal.epoch

/-- Local proof checked by the sole writer against the complete current prefix, before any
approved intent. An imported prefix or another epoch cannot establish absence of a later send.
The sequence is an ordinal, not a portable non-execution certificate. -/
@[req "STA-22b"] def unsent (w : World) (i : Identity) (checkedSequence : Nat) : Bool :=
  localEpoch w i && checkedSequence == w.journal.sequence && !w.journal.createIntents.contains i

/-- Full local terminal-proof eligibility, including the existing reserved-state boundary. -/
@[req "STA-22b"] def failureEligible (w : World) (i : Identity) (checkedSequence : Nat) : Bool :=
  w.journal.entries.contains ⟨i, .reserved⟩ && unsent w i checkedSequence

/-- Terminalize a reservation only after checking its local proof and durably appending it.
A waiting sender may exist; its final send check must observe the terminal status. -/
@[req "STA-22b"] def failUnsent (p : Params) (w : World) (i : Identity)
    (checkedSequence : Nat) (appended : Bool) : World :=
  if (!p.unsentFailure || failureEligible w i checkedSequence) && (appended || !p.failureDurable) then
    let next := mark w i .reserved .failed
    { next with journal := { next.journal with
        failures := (i, checkedSequence) :: w.journal.failures
        sequence := w.journal.sequence + 1 } }
  else w

/-- Approved create intent is already possibly sent. A missing later handoff marker changes
nothing. The storage outcome precedes both knowledge and the optional transport handoff. -/
@[req "STA-4"] def createIntent (w : World) (i : Identity) (appended : Bool) : World :=
  if appended then { w with journal := { w.journal with
    createIntents := i :: w.journal.createIntents, sequence := w.journal.sequence + 1 } } else w

/-- Both approval and handoff use the same allocation fence. Once an approved intent exists,
absence of a later marker cannot admit another attempt from this local prefix. A reservation
that was imported, or that is under another epoch, is never created: its create may already be
sent. Ordinary create and retry authorization is assumed independently, not supplied by this
fence. -/
def createReady (p : Params) (w : World) (i : Identity) : Bool :=
  !p.senderFence || (w.journal.entries.contains ⟨i, .reserved⟩ && !w.journal.createIntents.contains i && localEpoch w i)

def approveCreate (p : Params) (w : World) (i : Identity) (ok : Bool) : World :=
  if createReady p w i then createIntent w i ok else w

/-- The pending sender rechecks the allocation under the same writer serialization as failure.
This symbolic step assumes the lock and actual append-before-handoff ordering. -/
@[req "STA-22b"] def sendCreate (p : Params) (w : World) (i : Identity) (appended : Bool) : World :=
  if w.pending.contains i && createReady p w i && appended then
    { createIntent w i true with sent := i :: w.sent, pending := w.pending.erase i }
  else w

/-- A created machine destroyed: its entry becomes a tombstone and keeps its index. -/
@[req "STA-22b"] def destroy (w : World) (i : Identity) : World := mark w i .created .destroyed

/-- The export: "All this metadata is included in `STA-16` exports" (`STA-22b`), so the sheet is
the journal as of now. -/
@[req "STA-22b"] def exportSheet (w : World) : World := { w with sheet := some w.journal }

/-- Every seed import restores only listed identities and the sheet's ceremony record.
No sheet means a bare seed, refused with the world unchanged: seed-only recovery discovers
neither indices nor relay purchases. The sheet also stands for a local-store backup. -/
@[req "STA-22b"] def restore (w : World) : World :=
  match w.sheet with
  | some s => { w with journal := { s with restored := true } }
  | none => w

/-- Replace (`STA-22`, `STA-17`): "a **new seed**", so a fresh epoch with every counter at zero;
"old records are retained until migration is complete" (`STA-22b`), so the entries stay under
their old epoch; and the guard lifts — "To allocate again, use Replace with a freshly generated
seed". -/
@[req "STA-22"] def replace (w : World) : World :=
  { w with journal := { w.journal with epoch := w.nextSeed, next := ⟨0, 0, 0⟩, restored := false, ceremony := none },
           nextSeed := w.nextSeed + 1 }

inductive Event
  | ceremony (completion : Completion) (appended : Bool)
  | allocate (f : Family)
  | created (i : Identity)
  | failed (i : Identity) (checkedSequence : Nat) (appended : Bool)
  | beginCreate (i : Identity)
  | createIntent (i : Identity) (appended : Bool)
  | sendCreate (i : Identity) (appended : Bool)
  /-- Vendor error, loss, empty listing and disposition supply no local proof. -/
  | inconclusive (reason : Nat)
  | replay
  | destroy (i : Identity)
  | exportSheet
  | restore
  | replace
  deriving DecidableEq, Repr

def step (p : Params) (w : World) : Event → World
  | .ceremony c appended => ceremony w c appended
  | .allocate f => allocate p w f
  | .created i  => settle w i
  | .failed i checkedSequence ok => failUnsent p w i checkedSequence ok
  | .beginCreate i => { w with pending := i :: w.pending }
  | .createIntent i ok => approveCreate p w i ok
  | .sendCreate i ok => sendCreate p w i ok
  | .inconclusive _ => w
  | .replay => { w with pending := [] }
  | .destroy i  => destroy w i
  | .exportSheet => exportSheet w
  | .restore    => restore w
  | .replace    => replace w

def run (p : Params) (w : World) : List Event → World
  | [] => w
  | e :: es => run p (step p w e) es

/-- A fresh seed at epoch 0, derivation version 1, nothing issued, no sheet. -/
def init : World :=
  { journal := { epoch := 0, version := 1, next := ⟨0, 0, 0⟩, entries := [], restored := false, ceremony := none },
    sheet := none, nextSeed := 1, issued := [] }

/-! ## Over every trace -/

/-- What one step preserves: no identity issued twice; every issued epoch below the fresh
counter and every issued index below the limit; the journal's and the sheet's epoch below the
fresh counter; and, on a seed that was not restored, every identity issued under the journal's
epoch below its family's counter — which is what the guard protects, since a stale sheet's
counter has no such bound. -/
def Inv (w : World) : Prop :=
  w.issued.Nodup ∧
  (∀ i ∈ w.issued, i.epoch < w.nextSeed ∧ i.index < indexLimit) ∧
  w.journal.epoch < w.nextSeed ∧
  (∀ s, w.sheet = some s → s.epoch < w.nextSeed) ∧
  (w.journal.restored = false →
    ∀ i ∈ w.issued, i.epoch = w.journal.epoch → i.index < w.journal.next.get i.family)

theorem Next.get_set (n : Next) (f g : Family) (k : Nat) :
    (n.set f k).get g = if g = f then k else n.get g := by
  cases f <;> cases g <;> simp [Next.set, Next.get]

theorem allocate_inv (p : Params) (hp : p.restoredAllocatesNone = true) (w : World)
    (f : Family) (hw : Inv w) : Inv (allocate p w f) := by
  obtain ⟨hnd, hiss, hep, hsh, hnext⟩ := hw
  unfold allocate
  split
  · rename_i hadm
    unfold admits at hadm
    simp only [hp, Bool.true_and, Bool.and_eq_true, Bool.not_eq_eq_eq_not, Bool.not_true,
      decide_eq_true_eq] at hadm
    obtain ⟨⟨hres, _⟩, hlim⟩ := hadm
    have hbound := hnext hres
    refine ⟨?_, ?_, hep, hsh, ?_⟩
    · rw [List.nodup_cons]
      refine ⟨fun hmem => ?_, hnd⟩
      have := hbound _ hmem rfl
      simp [Journal.fresh] at this
    · intro i hi
      rw [List.mem_cons] at hi
      rcases hi with rfl | hi
      · exact ⟨hep, hlim⟩
      · exact hiss i hi
    · intro _ i hi hie
      simp only at hie
      rw [List.mem_cons] at hi
      rw [Next.get_set]
      rcases hi with rfl | hi
      · simp [Journal.fresh]
      · have := hbound i hi hie
        split
        · rename_i hf; subst hf; simp [Journal.fresh]; omega
        · exact this
  · exact ⟨hnd, hiss, hep, hsh, hnext⟩

theorem entries_only_inv (w : World) (es : List Entry) (hw : Inv w) :
    Inv { w with journal := { w.journal with entries := es } } := by
  obtain ⟨hnd, hiss, hep, hsh, hnext⟩ := hw
  exact ⟨hnd, hiss, hep, hsh, hnext⟩

theorem inv_step (p : Params) (hp : p.restoredAllocatesNone = true) (w : World) (hw : Inv w)
    (e : Event) : Inv (step p w e) := by
  cases e with
  | ceremony c appended =>
    simp only [step, ceremony]; split <;> exact hw
  | allocate f => exact allocate_inv p hp w f hw
  | created i => exact entries_only_inv w _ hw
  | failed i checkedSequence ok =>
    simp only [step, failUnsent]; split <;> exact hw
  | beginCreate i => exact hw
  | createIntent i ok =>
    simp only [step, approveCreate, createIntent]; split
    · split <;> exact hw
    · exact hw
  | sendCreate i ok => simp only [step, sendCreate, createIntent]; split <;> exact hw
  | inconclusive _ => exact hw
  | replay => exact hw
  | destroy i => exact entries_only_inv w _ hw
  | exportSheet =>
    obtain ⟨hnd, hiss, hep, hsh, hnext⟩ := hw
    refine ⟨hnd, hiss, hep, ?_, hnext⟩
    intro s hs
    simp only [step, exportSheet, Option.some.injEq] at hs
    rw [← hs]; exact hep
  | restore =>
    obtain ⟨hnd, hiss, hep, hsh, hnext⟩ := hw
    simp only [step, restore]
    split
    · rename_i s hs
      exact ⟨hnd, hiss, hsh s hs, hsh, by simp⟩
    · exact ⟨hnd, hiss, hep, hsh, hnext⟩
  | replace =>
    obtain ⟨hnd, hiss, hep, hsh, hnext⟩ := hw
    refine ⟨hnd, ?_, ?_, ?_, ?_⟩
    · intro i hi; exact ⟨Nat.lt_succ_of_lt (hiss i hi).1, (hiss i hi).2⟩
    · simp [step, replace]
    · intro s hs; exact Nat.lt_succ_of_lt (hsh s hs)
    · intro _ i hi hie
      simp only [step, replace] at hie
      have := (hiss i hi).1
      omega

theorem inv_run (p : Params) (hp : p.restoredAllocatesNone = true) (w : World) (hw : Inv w)
    (es : List Event) : Inv (run p w es) := by
  induction es generalizing w with
  | nil => exact hw
  | cons e es ih => exact ih (step p w e) (inv_step p hp w hw e)

theorem inv_init : Inv init := by
  refine ⟨List.nodup_nil, ?_, by decide, ?_, ?_⟩ <;> simp [init]

/-- `STA-22`: "A machine's index is journaled before the create call and never reused. The same
index on two machines is the same client key on two machines". Over every trace from `init`,
under the guard, no two reservations share an identity — whatever was created, failed, destroyed,
exported, restored or replaced in between. -/
@[req "STA-22"] theorem issued_nodup (p : Params) (hp : p.restoredAllocatesNone = true)
    (es : List Event) : (run p init es).issued.Nodup :=
  (inv_run p hp init inv_init es).1

/-- Every index ever issued is below `indexLimit`: "Indices are integers from 0 through 2^31−1"
and "No wraparound is allowed" (`credential-format-v1.md`). Needs no guard. -/
@[req "STA-22a"] theorem issued_index_lt_limit (p : Params) (es : List Event) :
    ∀ i ∈ (run p init es).issued, i.index < indexLimit := by
  suffices h : ∀ w : World, (∀ i ∈ w.issued, i.index < indexLimit) →
      ∀ i ∈ (run p w es).issued, i.index < indexLimit from
    h init (by simp [init])
  induction es with
  | nil => intro w hw; exact hw
  | cons e es ih =>
    intro w hw
    apply ih
    cases e with
    | ceremony c appended =>
      simp only [step, ceremony]; split <;> exact hw
    | allocate f =>
      simp only [step, allocate]
      split
      · rename_i hadm
        intro i hi
        rw [List.mem_cons] at hi
        rcases hi with rfl | hi
        · simp only [admits, Bool.and_eq_true, decide_eq_true_eq] at hadm
          simpa [Journal.fresh] using hadm.2
        · exact hw i hi
      · exact hw
    | created i => exact hw
    | failed i checkedSequence ok => simp only [step, failUnsent]; split <;> exact hw
    | beginCreate i => exact hw
    | createIntent i ok =>
      simp only [step, approveCreate, createIntent]; split
      · split <;> exact hw
      · exact hw
    | sendCreate i ok => simp only [step, sendCreate, createIntent]; split <;> exact hw
    | inconclusive _ => exact hw
    | replay => exact hw
    | destroy i => exact hw
    | exportSheet => exact hw
    | restore => simp only [step, restore]; split <;> exact hw
    | replace => exact hw

/-- On a seed that was not restored, every identity issued under the journal's epoch is below its
family's counter, over every trace: a failed or destroyed allocation keeps its index, and the
counter never comes back down to it. -/
@[req "STA-22b"] theorem issued_below_next (p : Params) (hp : p.restoredAllocatesNone = true)
    (es : List Event) (hres : (run p init es).journal.restored = false) :
    ∀ i ∈ (run p init es).issued, i.epoch = (run p init es).journal.epoch →
      i.index < (run p init es).journal.next.get i.family :=
  (inv_run p hp init inv_init es).2.2.2.2 hres

/-- A tombstone frees nothing — a failed create's index "remains consumed", a destroyed machine's
likewise: the counters and the issued list are what they were, and the entry stays under its
new status. Every outcome after the reservation is a `mark`, so this is every one of them. -/
@[req "STA-22b"] theorem mark_keeps_index (w : World) (i : Identity) (from_ to : Status) :
    (mark w i from_ to).journal.next = w.journal.next ∧ (mark w i from_ to).issued = w.issued ∧
    (⟨i, from_⟩ ∈ w.journal.entries → ⟨i, to⟩ ∈ (mark w i from_ to).journal.entries) := by
  refine ⟨rfl, rfl, fun h => ?_⟩
  simp only [mark, List.mem_map]
  exact ⟨⟨i, from_⟩, h, by simp⟩

/-- Under the guard, a restored seed allocates nothing: the world is unchanged. -/
@[req "STA-22b"] theorem restored_refused (p : Params) (hp : p.restoredAllocatesNone = true)
    (w : World) (hres : w.journal.restored = true) (f : Family) : allocate p w f = w := by
  simp [allocate, admits, hp, hres]

/-- Without the import bar (added 2026-09-09), but retaining the 2026-10-16 ceremony gate,
a restored seed allocates when its counter is not exhausted and that gate admits, at the
sheet's index. This restates the admitted side for the new admission condition. -/
@[req "STA-22b"] theorem restored_admitted (p : Params) (hp : p.restoredAllocatesNone = false)
    (w : World) (f : Family) (hlim : w.journal.next.get f < indexLimit)
    (hbackup : p.backupRecorded = false ∨ w.journal.ceremony.isSome = true) :
    (allocate p w f).issued = w.journal.fresh f :: w.issued := by
  rcases hbackup with h | h <;> simp [allocate, admits, hp, hlim, h]

/-- Exhaustion refuses: at the limit the world is unchanged, and the counter does not wrap. -/
@[req "STA-22a"] theorem exhausted_refused (p : Params) (w : World) (f : Family)
    (h : indexLimit ≤ w.journal.next.get f) : allocate p w f = w := by
  simp [allocate, admits, Nat.not_lt.mpr h]

/-! ## The witnesses, decided -/

/-- A failed ceremony append followed by allocation: still no record. -/
def backupMissingEvents : List Event := [.ceremony .skipped false, .allocate .machine]

@[req "STA-22b"] theorem backup_missing_refused :
    (run current init backupMissingEvents).issued = [] ∧
    (run current init backupMissingEvents).journal.ceremony = none := by decide +kernel

@[req "STA-22b"] theorem backup_missing_admitted :
    (run { current with backupRecorded := false } init backupMissingEvents).issued =
      [⟨0, 1, .machine, 0⟩] := by decide +kernel


def m0 : Identity := ⟨0, 1, .machine, 0⟩
def m1 : Identity := ⟨0, 1, .machine, 1⟩

/-! Each witness's events are one named list, so that the theorem and the emitter
(`Witnesses.lean`) run the same trace: the file's steps come from the list the proof decided. -/

/-- The stale sheet: machine 0 allocated and created, the sheet exported, machine 1 allocated and
created, the phone's journal lost, the sheet restored — its counter says 1 — and an allocation
attempted. -/
def staleSheetEvents : List Event :=
  [.ceremony .fullReentry true, .allocate .machine, .created m0, .exportSheet, .allocate .machine, .created m1,
   .restore, .allocate .machine]

def staleSheetTrace (p : Params) : World := run p init staleSheetEvents

/-- With the guard, the restored seed's allocation is refused: the two identities issued are the
two the machines hold, the journal is marked restored, and it holds the listed identity the
sheet carried — machine 0, created — usable as `STA-22b` says. -/
@[req "STA-22b"] theorem stale_sheet_refused :
    (staleSheetTrace current).issued = [m1, m0] ∧
    (staleSheetTrace current).journal.restored = true ∧
    (staleSheetTrace current).journal.entries = [⟨m0, .created⟩] := by decide +kernel

/-- Without it, the sheet's counter is believed and index 1 is issued again: `STA-22`'s own trap,
"the same client key on two machines", as the duplicate in what was issued. The inventory lists
that trap and the stale sheet separately; in this allocator the stale sheet is the one road to
it, so the two are one trace. -/
@[req "STA-22"] theorem stale_sheet_admitted :
    (staleSheetTrace { current with restoredAllocatesNone := false }).issued = [m1, m1, m0] ∧
    ¬ (staleSheetTrace { current with restoredAllocatesNone := false }).issued.Nodup := by decide +kernel

/-- Replace after the restore lifts the import bar; after the fresh seed's ceremony, the next
allocation is admitted under its epoch at index 0. Stated on what Replace decides and not on
what the import bar did before it, so
that the flipped guard reddens `stale_sheet_refused` alone. -/
def replaceAgainEvents : List Event := staleSheetEvents ++ [.replace, .ceremony .fullReentry true, .allocate .machine]

@[req "STA-22"] theorem replace_allocates_again :
    let w := run current init replaceAgainEvents
    w.issued.head? = some ⟨1, 1, .machine, 0⟩ ∧ w.journal.epoch = 1 ∧
    w.journal.restored = false := by
  decide +kernel

def failedCreateEvents : List Event :=
  [.ceremony .skipped true, .allocate .machine, .failed m0 1 true, .allocate .machine]

/-- A failed create keeps its index: the next allocation takes index 1, and the tombstone stays. -/
@[req "STA-22b"] theorem failed_create_keeps_index :
    let w := run current init failedCreateEvents
    w.journal.entries = [⟨m1, .reserved⟩, ⟨m0, .failed⟩] ∧ w.journal.next.machine = 2 := by
  decide +kernel

def successfulEvents : List Event :=
  [.ceremony .fullReentry true, .allocate .machine, .created m0, .destroy m0, .allocate .machine, .created m1]

/-- The allocator is not safe by refusing everything: allocate, create, destroy, allocate again,
create again — two machines, two identities, one tombstone, the counter at 2. -/
@[req "STA-22b"] theorem successful_trace :
    let w := run current init successfulEvents
    w.journal.entries = [⟨m1, .created⟩, ⟨m0, .destroyed⟩] ∧ w.issued = [m1, m0] ∧
    w.journal.next.machine = 2 ∧ w.journal.next.pass = 0 := by
  decide +kernel

/-- The fresh seed with the machine counter one below the limit. -/
def exhaustionStart : World :=
  { init with journal := { init.journal with next := ⟨indexLimit - 1, 0, 0⟩, ceremony := some .fullReentry } }

def exhaustionEvents : List Event := [.allocate .machine, .allocate .machine]

/-- Exhaustion, at the limit: the last index 2^31−1 is issued, and the allocation after it is
refused with the counter at the limit and not wrapped. -/
@[req "STA-22a"] theorem exhaustion_refuses :
    let w := run current exhaustionStart exhaustionEvents
    w.issued = [⟨0, 1, .machine, 2147483647⟩] ∧ w.journal.next.machine = indexLimit := by
  decide +kernel

/-! ## Local unsent terminalization witnesses -/

def reservedEvents : List Event := [.ceremony .skipped true, .allocate .machine]
def failureEvents : List Event := reservedEvents ++ [.failed m0 1 true, .replay]

@[req "STA-22b"] theorem unsent_failure_durable :
  let w := run current init failureEvents
  w.journal.entries = [⟨m0, .failed⟩] ∧ w.journal.next.machine = 1 ∧
  w.issued = [m0] ∧ w.journal.failures = [(m0, 1)] ∧ w.sent = [] := by decide +kernel

def possiblySentEvents (reason : Nat) : List Event := reservedEvents ++
  [.createIntent m0 true, .inconclusive reason, .failed m0 2 true]

@[req "STA-22b"] theorem possibly_sent_failure_refused :
  (run current init (possiblySentEvents 0)).journal.entries = [⟨m0, .reserved⟩] := by decide +kernel
@[req "STA-22b"] theorem possibly_sent_failure_admitted :
  (run { current with unsentFailure := false } init (possiblySentEvents 0)).journal.entries =
    [⟨m0, .failed⟩] := by decide +kernel

/-- The four reasons are error, lost response, empty listing and disposition respectively.
No later send marker is present; the approved intent is enough to preserve uncertainty. -/
@[req "STA-22b"] theorem inconclusive_never_proves_unsent :
  ([0, 1, 2, 3].map fun reason =>
    (run { current with unsentFailure := true } init (possiblySentEvents reason)).journal.entries) =
      List.replicate 4 [⟨m0, .reserved⟩] := by decide +kernel

def failedAppendEvents : List Event := reservedEvents ++ [.failed m0 1 false]
@[req "STA-3"] theorem failure_append_refused :
  (run current init failedAppendEvents).journal.entries = [⟨m0, .reserved⟩] := by decide +kernel
@[req "STA-3"] theorem failure_append_admitted :
  (run { current with failureDurable := false } init failedAppendEvents).journal.entries =
    [⟨m0, .failed⟩] := by decide +kernel

def fencedSenderEvents : List Event := reservedEvents ++
  [.beginCreate m0, .failed m0 1 true, .sendCreate m0 true]
@[req "STA-22b"] theorem terminal_sender_refused :
  (run current init fencedSenderEvents).sent = [] := by decide +kernel
@[req "STA-22b"] theorem terminal_sender_admitted :
  (run { current with senderFence := false } init fencedSenderEvents).sent = [m0] := by decide +kernel

def terminalIntentEvents : List Event := reservedEvents ++ [.failed m0 1 true, .createIntent m0 true]
@[req "STA-22b"] theorem terminal_intent_refused :
  (run current init terminalIntentEvents).journal.createIntents = [] := by decide +kernel
@[req "STA-22b"] theorem terminal_intent_admitted :
  (run { current with senderFence := false } init terminalIntentEvents).journal.createIntents = [m0] := by decide +kernel

def replaySenderEvents : List Event := reservedEvents ++
  [.beginCreate m0, .sendCreate m0 true, .replay, .beginCreate m0, .sendCreate m0 true]
@[req "STA-22b"] theorem replay_sender_no_resend :
  (run { current with senderFence := true } init replaySenderEvents).sent = [m0] := by decide +kernel

def failedAppendSenderEvents : List Event := reservedEvents ++
  [.beginCreate m0, .failed m0 1 false, .sendCreate m0 true]
@[req "STA-22b"] theorem failed_append_sender_progress :
  let w := run { current with failureDurable := true } init failedAppendSenderEvents
  w.sent = [m0] ∧ w.journal.entries = [⟨m0, .reserved⟩] ∧ w.journal.failures = [] := by decide +kernel

def heldReservationEvents : List Event := reservedEvents ++ [.beginCreate m0, .sendCreate m0 false]
@[req "STA-22b"] theorem held_reservation_stays :
  let w := run current init heldReservationEvents
  w.journal.entries = [⟨m0, .reserved⟩] ∧ w.journal.next.machine = 1 ∧
  w.pending = [m0] ∧ w.sent = [] := by decide +kernel

def staleProofEvents : List Event := reservedEvents ++ [.exportSheet, .createIntent m0 true,
  .restore, .failed m0 1 true]
@[req "STA-22b"] theorem imported_failure_refused :
  (run { current with unsentFailure := true } init staleProofEvents).journal.entries =
    [⟨m0, .reserved⟩] := by decide +kernel

@[req "STA-22b"] theorem imported_failure_admitted :
  (run { current with unsentFailure := false } init staleProofEvents).journal.entries =
    [⟨m0, .failed⟩] := by decide +kernel

def staleSequenceEvents : List Event := reservedEvents ++ [.allocate .pass, .failed m0 1 true]
@[req "STA-22b"] theorem stale_sequence_refused :
  (run { current with unsentFailure := true } init staleSequenceEvents).journal.failures = [] := by decide +kernel
@[req "STA-22b"] theorem stale_sequence_admitted :
  (run { current with unsentFailure := false } init staleSequenceEvents).journal.failures = [(m0, 1)] := by decide +kernel

/-- A stale import loses the possibly-sent intent; Replace clears only the import bar.
It cannot turn the retained old-epoch reservation into a current local unsent proof. -/
def oldEpochFailureEvents : List Event := reservedEvents ++
  [.exportSheet, .createIntent m0 true, .restore, .replace, .failed m0 1 true]
@[req "STA-22b"] theorem old_epoch_failure_refused :
  (run { current with unsentFailure := true } init oldEpochFailureEvents).journal.failures = [] := by decide +kernel
@[req "STA-22b"] theorem old_epoch_failure_admitted :
  (run { current with unsentFailure := false } init oldEpochFailureEvents).journal.failures = [(m0, 1)] := by decide +kernel

/-- The sheet holds the reservation, the create is sent after it, and the restored journal is
asked to create again. -/
def restoredCreateEvents : List Event := reservedEvents ++
  [.exportSheet, .beginCreate m0, .sendCreate m0 true, .restore, .beginCreate m0, .sendCreate m0 true]
@[req "STA-22b"] theorem restored_create_refused :
  (run { current with senderFence := true } init restoredCreateEvents).sent = [m0] := by decide +kernel
@[req "STA-22b"] theorem restored_create_admitted :
  (run { current with senderFence := false } init restoredCreateEvents).sent = [m0, m0] := by decide +kernel

/-- The same after Replace, which clears the import mark and keeps the old reservation. -/
def oldEpochCreateEvents : List Event := reservedEvents ++
  [.exportSheet, .beginCreate m0, .sendCreate m0 true, .restore, .replace, .beginCreate m0, .sendCreate m0 true]
@[req "STA-22b"] theorem old_epoch_create_refused :
  (run { current with senderFence := true } init oldEpochCreateEvents).sent = [m0] := by decide +kernel
@[req "STA-22b"] theorem old_epoch_create_admitted :
  (run { current with senderFence := false } init oldEpochCreateEvents).sent = [m0, m0] := by decide +kernel

/-- The same two journals refuse the approval itself, before any handoff. -/
def restoredIntentEvents : List Event := reservedEvents ++
  [.exportSheet, .createIntent m0 true, .restore, .createIntent m0 true]
@[req "STA-22b"] theorem restored_intent_refused :
  (run { current with senderFence := true } init restoredIntentEvents).journal.createIntents = [] := by decide +kernel
@[req "STA-22b"] theorem restored_intent_admitted :
  (run { current with senderFence := false } init restoredIntentEvents).journal.createIntents = [m0] := by decide +kernel

def oldEpochIntentEvents : List Event := reservedEvents ++
  [.exportSheet, .createIntent m0 true, .restore, .replace, .createIntent m0 true]
@[req "STA-22b"] theorem old_epoch_intent_refused :
  (run { current with senderFence := true } init oldEpochIntentEvents).journal.createIntents = [] := by decide +kernel
@[req "STA-22b"] theorem old_epoch_intent_admitted :
  (run { current with senderFence := false } init oldEpochIntentEvents).journal.createIntents = [m0] := by decide +kernel

def nonreservedFailureEvents : List Event := reservedEvents ++ [.created m0, .failed m0 1 true]
@[req "STA-22b"] theorem nonreserved_failure_refused :
  let w := run { current with unsentFailure := true } init nonreservedFailureEvents
  w.journal.entries = [⟨m0, .created⟩] ∧ w.journal.failures = [] := by decide +kernel
@[req "STA-22b"] theorem nonreserved_failure_admitted :
  (run { current with unsentFailure := false } init nonreservedFailureEvents).journal.failures = [(m0, 1)] := by decide +kernel

def lineageStart : World :=
  let w := run current init [.ceremony .skipped true, .allocate .machine, .created m0, .allocate .machine]
  { w with journal := { w.journal with mappings :=
    [⟨m0, 10, none, some 301⟩, ⟨m1, 10, some m0, none⟩] } }
def lineageEvents : List Event := [.failed m1 2 true, .replay]
@[req "STA-22b"] theorem failure_retains_lineage :
  let w := run current lineageStart lineageEvents
  w.journal.mappings = lineageStart.journal.mappings ∧
  w.journal.entries = [⟨m1, .failed⟩, ⟨m0, .created⟩] ∧ w.issued = [m1, m0] := by decide +kernel

@[req "STA-22b"] theorem terminalization_keeps_metadata (p : Params) (w : World)
    (i : Identity) (n : Nat) (ok : Bool) :
    (failUnsent p w i n ok).journal.mappings = w.journal.mappings ∧
    (failUnsent p w i n ok).journal.next = w.journal.next ∧
    (failUnsent p w i n ok).issued = w.issued := by
  simp only [failUnsent]; split <;> exact ⟨rfl, rfl, rfl⟩

/-! ## The bound -/

/-- The bound (`CONTEXT.md`): every trace of at most this many events over `alphabet`, from
`init`, is what `bounded_nodup` decides and what the witness file enumerates. Stated once, here,
for both; beyond it is `issued_nodup`'s statement, not the file's. At bound 4 the enumeration
includes three consecutive allocations after a ceremony, and reallocation after created,
failed or exportSheet. It allocates under epoch 0, 1 or 2 separately, but never under two
epochs in one trace: ceremony, allocate, replace, ceremony, allocate requires 5 events.
A destroy between allocations is a no-op without a preceding created; reallocation after
an actual destruction also needs 5 events and is carried by `successful_trace`. -/
@[req "STA-22"] def bound : Nat := 4

/-- The events the bounded enumeration draws from: the machine family, the first machine's
three outcomes, journal-level acts and a durably appended full-reentry ceremony.
`tracesUpTo bound` holds the enumeration; failed append and skip are named witnesses. -/
def alphabet : List Event :=
  [.allocate .machine, .created m0, .failed m0 1 true, .destroy m0, .exportSheet, .restore, .replace,
   .ceremony .fullReentry true]

/-- Every trace of exactly `n` events over `alphabet`. -/
def tracesOf : Nat → List (List Event)
  | 0 => [[]]
  | n + 1 => (tracesOf n).flatMap fun es => alphabet.map (es ++ [·])

/-- Every trace of at most `n` events over `alphabet`, shortest first. -/
def tracesUpTo (n : Nat) : List (List Event) := (List.range (n + 1)).flatMap tracesOf

/-- `issued_nodup`, decided within the bound: the enumeration the witness file carries is one
the companion itself closed over. -/
@[req "STA-22"] theorem bounded_nodup :
    (tracesUpTo bound).all (fun es => decide (run current init es).issued.Nodup) = true := by
  decide +kernel

end TauWeb.Allocation
