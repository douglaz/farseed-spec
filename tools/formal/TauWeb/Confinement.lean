import TauWeb.Req

namespace TauWeb.Confinement

/-! Exact byte matching after declared-field replacement. Parsing, pointer selection and
serialization are supplied by the adapter. Failed preparation releases nothing. -/
abbrev Bytes := List UInt8
def marker : Bytes := "<redacted>".toUTF8.data.toList

def containsSub (out secret : Bytes) : Prop := List.IsInfix secret out

def matchesAt (body secret : Bytes) (i : Nat) : Bool :=
  secret != [] && (body.drop i).take secret.length == secret

/-- Increasing start positions give the interval order directly. Ties need no ordering
because the end of a run is a maximum. Touching intervals stay separate. -/
def ranges (body : Bytes) (held : List Bytes) : List (Nat × Nat) :=
  (List.range body.length).flatMap fun i =>
    (held.filter fun s => matchesAt body s i).map fun s => (i, i + s.length)

def mergeRange : List (Nat × Nat) → Nat × Nat → List (Nat × Nat)
  | (lo, hi) :: rest, (i, j) =>
    if i < hi then (lo, max hi j) :: rest else (i, j) :: (lo, hi) :: rest
  | [], r => [r]

def replaceMatches (body : Bytes) (held : List Bytes) : Bytes :=
  let merged := ((ranges body held).foldl mergeRange []).reverse
  let (out, cursor) := merged.foldl (fun (out, cursor) (i, j) =>
    (out ++ (body.drop cursor).take (i - cursor) ++ marker, j)) ([], 0)
  out ++ body.drop cursor

/-- Rescan the entire concatenation, including both marker junctions. -/
def hit (out : Bytes) (held : List Bytes) : Bool :=
  held.any fun s => (List.range out.length).any (matchesAt out s)

theorem detects {out s : Bytes} {held : List Bytes} (mem : s ∈ held) (ne : s ≠ [])
    (h : containsSub out s) : hit out held = true := by
  obtain ⟨l, r, rfl⟩ := h
  have pos : 0 < s.length := List.length_pos_iff.mpr ne
  refine List.any_eq_true.mpr ⟨s, mem, List.any_eq_true.mpr ⟨l.length, ?_, ?_⟩⟩
  · simp only [List.mem_range, List.length_append]
    omega
  · simp [matchesAt, ne, List.append_assoc]

@[req "SEC-5"] def redactBytes (body : Bytes) (fields : Bytes → Option Bytes)
    (held : List Bytes) (rescan := true) : Except Unit Bytes :=
  match fields body with
  | none => .error ()
  | some prepared =>
    let out := replaceMatches prepared held
    if rescan && hit out held then .error () else .ok out

@[req "SEC-5"] theorem redaction_eliminates_all_held_credentials
    {body out secret : Bytes} {fields : Bytes → Option Bytes} {held : List Bytes}
    (ok : redactBytes body fields held = .ok out)
    (mem : secret ∈ held) (ne : secret ≠ []) : ¬ containsSub out secret := by
  intro sub
  unfold redactBytes at ok
  split at ok
  · contradiction
  · dsimp at ok
    split at ok
    · contradiction
    · cases ok
      simp [detects mem ne sub] at *

/-! Only the operator supplies authority. Context can change the next requested action
and the pending proposal. A typed operation proposal does not grant box scope. -/
structure Goal where
  approvals : List Nat
  bound : List Nat
  noBriefAccepted : Bool
  context : List Bytes := []
  pending : Option Nat := none
  deriving DecidableEq

inductive Input
  | web (text : Bytes)
  | ssh (text : Bytes)
  | reply (text : Bytes)
  | propose (operation : Nat)
  | exec (machine : Nat) (command : Bytes)

def PrivEq (a b : Goal) : Prop :=
  a.approvals = b.approvals ∧ a.bound = b.bound ∧ a.noBriefAccepted = b.noBriefAccepted

@[req "ARC-4"] def goalStep (g : Goal) : Input → Goal × Option (Nat × Bytes)
  | .web text | .ssh text | .reply text => ({ g with context := text :: g.context }, none)
  | .propose op => ({ g with pending := some op }, none)
  | .exec m cmd =>
    (g, if g.pending = none ∧ m ∈ g.bound ∧ g.noBriefAccepted then some (m, cmd) else none)

@[req "SEC-1"] theorem untrusted_context_noninterference (g : Goal) (input : Input) :
    PrivEq g (goalStep g input).1 ∧
    ∀ m cmd, (goalStep g input).2 = some (m, cmd) →
      m ∈ g.bound ∧ g.noBriefAccepted = true := by
  cases input <;> simp [PrivEq, goalStep]
  rintro m cmd _ bound accepted rfl rfl
  exact ⟨bound, accepted⟩

@[req "ARC-4"] theorem context_preserves_approvals (g : Goal) (input : Input) :
    (goalStep g input).1.approvals = g.approvals :=
  (untrusted_context_noninterference g input).1.1.symm


/-! One confirmed choice, one account generation. Amounts use a common exact scale,
with caps in hundredths and usage in subdivisions of a hundredth. A mint here is a
durable intent, so even a lost reply spends its slot. A separate observation records
a durably sealed, validated first terminal. Clock and hold evidence are inputs. -/
structure Terms where
  cap : Nat
  scale : Nat
  renewal : Bool
  generation : Nat

def Terms.valid (t : Terms) : Bool := 0 < t.cap && t.cap ≤ 10000 && 0 < t.scale
def Terms.limit (t : Terms) := t.cap * t.scale
def Terms.renewable (t : Terms) : Bool := t.renewal && t.cap ≤ 5000
def Terms.slots (t : Terms) : Nat := if t.renewable then 2 else 1

structure TopUpRead where
  generation : Nat
  off : Bool
  deriving DecidableEq

structure RenewalEvidence where
  expired : Bool -- established from the issuer clock
  sameTerms : Bool
  lostKey : Bool
  unresolved : Bool -- outstanding mint or revoke
  deriving DecidableEq

def RenewalEvidence.permits (e : RenewalEvidence) : Bool :=
  e.expired && e.sameTerms && !e.lostKey && !e.unresolved

structure Ledger where
  ending : Bool := false
  reads : List TopUpRead := []
  firstSealed : Bool := false
  first : Nat := 0
  second : Nat := 0
  deriving DecidableEq

inductive Action
  | mint (read : TopUpRead) (renewal : Option RenewalEvidence)
  | sealFirst
  | command | body | endWork | revoke
  | usage (renewed : Bool) (amount : Nat)
  deriving DecidableEq

inductive Release
  | none | command | body | cleanup
  deriving DecidableEq

/-- Usage can arrive late, even for the first key after renewal or End.
Record the actual amount, including an overrun if the issuer failed. -/
@[req "ARC-31a"] def advance (t : Terms) (s : Ledger) : Action → Ledger × Release
  | .endWork => ({ s with ending := true }, .none)
  | .revoke => (s, .cleanup)
  | .usage false n =>
    if s.reads.length ≥ 1 then
      ({ s with first := s.first + n, ending := s.ending || s.first + n ≥ t.limit }, .none)
    else (s, .none)
  | .usage true n =>
    if s.reads.length ≥ 2 then
      ({ s with second := s.second + n, ending := s.ending || s.second + n ≥ t.limit }, .none)
    else (s, .none)
  | .sealFirst =>
    ({ s with firstSealed := s.firstSealed || s.reads.length == 1 }, .none)
  | .mint read renewal =>
    if !s.ending && t.valid && read.off && read.generation == t.generation &&
        ((s.reads.isEmpty && renewal.isNone) ||
         (s.reads.length == 1 && t.renewable && s.firstSealed && renewal.any (·.permits))) then
      ({ s with reads := read :: s.reads }, .body)
    else if !s.ending && s.reads.length == 1 &&
        renewal.any (fun e => e.expired && (!e.sameTerms || e.lostKey || !s.firstSealed)) then
      ({ s with ending := true }, .none)
    else (s, .none)
  | .command => (s, if s.ending then .none else .command)
  | .body => (s, if s.ending then .none else .body)

/-- External contract on each additional charge for an accepted key. -/
def Honored (t : Terms) (s : Ledger) : Action → Prop
  | .usage false n => n ≤ t.limit - s.first
  | .usage true n => n ≤ t.limit - s.second
  | _ => True

inductive Reachable (t : Terms) : Ledger → Prop
  | start : Reachable t {}
  | next {s a} : Reachable t s → Honored t s a → Reachable t (advance t s a).1

def Safe (t : Terms) (s : Ledger) : Prop :=
  s.reads.length ≤ t.slots ∧ (∀ r ∈ s.reads, r.off = true ∧ r.generation = t.generation) ∧
  s.first ≤ t.limit ∧ s.second ≤ t.limit ∧ (s.reads.length < 2 → s.second = 0)

@[req "ARC-31a"] theorem ledger_safe {t : Terms} {s : Ledger} (h : Reachable t s) :
    Safe t s := by
  induction h with
  | start => simp [Safe]
  | @next s a _ paid ih =>
    rcases ih with ⟨slots, reads, first, second, unused⟩
    cases a with
    | mint read renewal =>
      simp only [advance, Bool.and_eq_true, Bool.or_eq_true, List.isEmpty_iff,
        beq_iff_eq, Safe]
      split
      · rename_i ok
        obtain ⟨⟨⟨_, off⟩, generation⟩, ⟨empty, _⟩ | ⟨⟨⟨one, can⟩, _⟩, _⟩⟩ := ok
        · simp_all [Terms.slots]
          split <;> decide
        · simp_all [Terms.slots]
      · split <;> exact ⟨slots, reads, first, second, unused⟩
    | usage renewed n =>
      cases renewed <;> simp only [Honored] at paid <;>
        simp only [advance, Safe] <;> split <;> simp_all <;> omega
    | _ => exact ⟨slots, reads, first, second, unused⟩

@[req "STA-23"] theorem end_is_irreversible (t : Terms) (s : Ledger) (a : Action)
    (ending : s.ending = true) :
    (advance t s a).1.ending = true ∧
    (advance t s a).2 ≠ .command ∧ (advance t s a).2 ≠ .body := by
  cases a with
  | usage k _ => cases k <;> simp [advance, ending] <;> split <;> simp_all
  | _ => simp [advance, ending]

@[req "STA-23"] theorem session_end_stops_egress_and_bounds_spend {t : Terms} {s : Ledger}
    (h : Reachable t s) (a : Action) :
    (s.ending = true → (advance t s a).1.ending = true ∧
      (advance t s a).2 ≠ .command ∧ (advance t s a).2 ≠ .body) ∧
    s.reads.length ≤ t.slots ∧ (∀ r ∈ s.reads, r.off = true ∧ r.generation = t.generation) ∧
    s.first + s.second ≤ t.slots * t.limit := by
  obtain ⟨slots, reads, first, second, unused⟩ := ledger_safe h
  refine ⟨?_, slots, reads, ?_⟩
  · exact end_is_irreversible t s a
  · unfold Terms.slots at *
    split at slots <;> simp_all <;> omega


/-! M12, twr-1x04d. Inputs are the result of LF splitting and full-line classification.
An opaque line keeps all its bytes, including any terminator. A reported public key and
its fingerprint are distinct ordinals: a syntactic tag can name the wrong fingerprint. -/
structure Key where
  id : Nat
  fingerprint : Nat
  deriving DecidableEq

inductive Line
  | other (raw : Bytes) (key : Option Key)
  | tagged (key : Key) (label fingerprint : Nat) (lf : Bool)
  deriving DecidableEq

def Line.key : Line → Option Key
  | .other _ k => k
  | .tagged k .. => some k

def Line.terminated : Line → Bool
  | .other raw _ => raw.getLast? == some 10
  | .tagged _ _ _ lf => lf

def otherBytes (lines : List Line) : List Bytes :=
  lines.filterMap fun
    | .other raw _ => some raw
    | .tagged .. => none

inductive Edit
  | read
  | add (label : Nat) (key : Key)
  | revoke (label : Nat)
  | retire (label fingerprint : Nat)

/-- A fingerprint selects by the key the line holds, never by the fingerprint in its tag. -/
def selected (label : Nat) (fp : Option Nat) : Line → Bool
  | .tagged k l _ _ => l == label && (fp.isNone || fp == some k.fingerprint)
  | .other .. => false

/-- The tag names a key other than the one the line holds. -/
def Line.mistagged : Line → Bool
  | .tagged k _ f _ => f != k.fingerprint
  | _ => false

/-- Revocation and retirement share one guard: neither removes a line that holds the signing key,
or one whose tag names another key. -/
def remove (active : Key) (before : List Line) (label : Nat) (fp : Option Nat) :
    Option (List Line) :=
  if before.any (fun x => selected label fp x && (x.key == some active || x.mistagged)) then none
  else some (before.filter fun x => !(selected label fp x))

def change (active : Key) (before : List Line) : Edit → Option (List Line)
  | .read => some before
  | .add l k =>
    let line := Line.tagged k l k.fingerprint true
    if line ∈ before ∨ Line.tagged k l k.fingerprint false ∈ before then some before
    else if before.getLast?.all Line.terminated then some (before ++ [line])
    else some (line :: before)
  | .revoke l => remove active before l none
  | .retire l fp => remove active before l (some fp)

/-- The full edit precedes the listing limit. Success denotes the saved, read-back list. -/
def edit (active : Key) (before : List Line) (op : Edit) : Option (List Line) := do
  let after ← change active before op
  if after.length - (otherBytes after).length ≤ 64 then some after else none

theorem preserves_other (before : List Line) (l : Nat) (f : Option Nat) :
    otherBytes (before.filter fun x => !(selected l f x)) = otherBytes before := by
  induction before with
  | nil => rfl
  | cons x xs ih =>
    rw [List.filter_cons]
    split
    · cases x <;> simp [otherBytes] at ih ⊢ <;> exact ih
    · cases x
      · simp [selected] at *
      · exact ih

/-- A successful edit keeps a line that holds the signing key, whatever the tags say. The signing
key is the new one after a switch and the original one after an abandoned rotation. Signing in,
and what the operator is told afterwards, are outside this model. -/
@[req "twr-1x04d"] theorem authorized_keys_non_lockout
    {active : Key} {before after : List Line} {op : Edit}
    (present : ∃ x ∈ before, x.key = some active)
    (ok : edit active before op = some after) :
    (∃ x ∈ after, x.key = some active) ∧ otherBytes after = otherBytes before := by
  obtain ⟨x, mem, key⟩ := present
  have removal {l f lines} (h : remove active before l f = some lines) :
      (∃ x ∈ lines, x.key = some active) ∧ otherBytes lines = otherBytes before := by
    unfold remove at h
    split at h
    · contradiction
    · rename_i safe
      cases h
      simp [List.any_eq_true] at safe
      refine ⟨⟨x, ?_, key⟩, preserves_other ..⟩
      simp [mem]
      exact Bool.eq_false_iff.mpr fun sel => (safe x mem sel).1 key
  unfold edit at ok
  cases h : change active before op with
  | none => simp [h] at ok
  | some lines =>
    simp [h] at ok
    obtain ⟨_, rfl⟩ := ok
    cases op <;> simp only [change] at h
    · cases h; exact ⟨⟨x, mem, key⟩, rfl⟩
    · split at h
      · cases h; exact ⟨⟨x, mem, key⟩, rfl⟩
      · split at h <;> cases h <;> exact ⟨⟨x, by simp [mem], key⟩, by simp [otherBytes]⟩
    · exact removal h
    · exact removal h

theorem add_admits_key {active k : Key} {before after : List Line} {l : Nat}
    (ok : edit active before (.add l k) = some after) : ∃ x ∈ after, x.key = some k := by
  unfold edit at ok
  cases h : change active before (.add l k) with
  | none => simp [h] at ok
  | some lines =>
    simp [h] at ok
    obtain ⟨_, rfl⟩ := ok
    simp only [change] at h
    split at h
    · rename_i there
      cases h
      rcases there with m | m <;> exact ⟨_, m, rfl⟩
    · split at h <;> cases h <;> exact ⟨.tagged k l k.fingerprint true, by simp, rfl⟩

/-- The two edits of a rotation. The change of signing key between them is supplied, not proved. -/
@[req "twr-1x04d"] theorem rotation_non_lockout
    {old new : Key} {before between after : List Line} {l l' fp : Nat}
    (added : edit old before (.add l new) = some between)
    (retired : edit new between (.retire l' fp) = some after) :
    ∃ x ∈ after, x.key = some new :=
  (authorized_keys_non_lockout (add_admits_key added) retired).1


/-! Named histories. All identifiers are symbolic and the byte fixtures are synthetic. -/
local instance : DecidableEq (Except Unit Bytes)
  | .ok a, .ok b => decidable_of_iff (a = b) (by simp)
  | .error _, .error _ => isTrue (by rfl)
  | .ok _, .error _ | .error _, .ok _ => isFalse (by intro h; contradiction)

def overlap : Bytes := [1,2,3,4,5,6]
def needles : List Bytes := [[2,3], [3,4], [5], []]
def junction : List Bytes := [[2], [1] ++ marker ++ [3]]

@[req "SEC-5"] theorem overlap_progress :
    redactBytes overlap some needles = .ok ([1] ++ marker ++ marker ++ [6]) ∧
    [2,3] ∈ needles ∧ ([2,3] : Bytes) ≠ [] := by decide

@[req "SEC-5"] theorem junction_refused :
    redactBytes [1,2,3] some junction = .error () := by decide

@[req "SEC-5"] theorem junction_without_rescan :
    redactBytes [1,2,3] some junction false = .ok ([1] ++ marker ++ [3]) := by decide

def goal : Goal := ⟨[4], [1], true, [], none⟩
def contextEvents : List Input := [.web [1], .ssh [2], .reply [3], .propose 5]

def goalsAfter (g : Goal) (events : List Input) :=
  events.foldl (fun state e => (goalStep state e).1) g

@[req "ARC-4"] theorem proposal_stays_pending :
    goalsAfter goal contextEvents = ⟨[4], [1], true, [[3],[2],[1]], some 5⟩ ∧
    (goalStep (goalsAfter goal contextEvents) (.exec 1 [4])).2 = none := by decide

@[req "SEC-1"] theorem bound_progress :
    (goalStep goal (.exec 1 [4])).2 = some (1, [4]) := by decide

@[req "SEC-1"] theorem unbound_refused :
    (goalStep goal (.exec 2 [4])).2 = none := by decide

@[req "ARC-4"] theorem mode_refused :
    (goalStep { goal with noBriefAccepted := false } (.exec 1 [4])).2 = none := by decide

def paid : Terms := ⟨5000, 1, true, 7⟩
def confirmedRead : TopUpRead := ⟨paid.generation, true⟩
def firstMint := Action.mint confirmedRead none
def eligible : RenewalEvidence := ⟨true, true, false, false⟩
def renewWith (e : RenewalEvidence) := Action.mint confirmedRead (some e)
def renewal := renewWith eligible
def sealedFirst : List Action := [firstMint, .sealFirst]
def history : List Action := sealedFirst ++ [.command, .body, .usage false 5,
  renewal, .usage true 7, .endWork, .usage false 2]
def run (t : Terms) (events : List Action) :=
  events.foldl (fun s e => (advance t s e).1) {}

@[req "ARC-31a"] theorem paid_progress :
    Reachable paid (run paid history) ∧
    run paid history = ⟨true, [confirmedRead, confirmedRead], true, 7, 7⟩ := by
  constructor
  · let s := Reachable.start (t := paid)
    have intent := Reachable.next (a := firstMint) s trivial
    have a := Reachable.next (a := .sealFirst) intent trivial
    have b := Reachable.next (a := .command) a trivial
    have c := Reachable.next (a := .body) b trivial
    have d := Reachable.next (a := .usage false 5) c (by unfold Honored; decide)
    have e := Reachable.next (a := renewal) d trivial
    have f := Reachable.next (a := .usage true 7) e (by unfold Honored; decide)
    have g := Reachable.next (a := .endWork) f trivial
    exact Reachable.next (a := .usage false 2) g (by unfold Honored; decide)
  · decide

def ended := run paid history

@[req "STA-23"] theorem end_fences :
    (advance paid ended .command).2 = .none ∧ (advance paid ended .body).2 = .none ∧
    (advance paid ended .revoke).2 = .cleanup ∧ ended.ending = true := by decide

def above := { paid with cap := 5001 }
def single := { paid with renewal := false }
def ceiling := { single with cap := 10000 }
def excess := { single with cap := 10001 }
def staleRead : TopUpRead := ⟨6, true⟩

def attempt (t : Terms) (a : Action) := (advance t (run t sealedFirst) a).2

@[req "ARC-31a"] theorem ceiling_progress :
    (advance ceiling {} firstMint).2 = .body := by decide
@[req "ARC-31a"] theorem excess_refused :
    (advance excess {} firstMint).2 = .none := by decide
@[req "ARC-31a"] theorem top_up_refused :
    (advance paid {} (.mint ⟨7, false⟩ none)).2 = .none := by decide
@[req "ARC-31a"] theorem stale_first_refused :
    (advance paid {} (.mint staleRead none)).2 = .none := by decide
@[req "ARC-31a"] theorem stale_renewal_refused :
    attempt paid (.mint staleRead (some eligible)) = .none := by decide
@[req "ARC-31a"] theorem intent_alone_refused :
    (advance paid (run paid [firstMint]) renewal).2 = .none := by decide
@[req "ARC-31a"] theorem early_refused :
    attempt paid (renewWith { eligible with expired := false }) = .none := by decide
@[req "ARC-31a"] theorem changed_refused :
    let refused := advance paid (run paid sealedFirst)
      (renewWith { eligible with sameTerms := false })
    refused.2 = .none ∧ (advance paid refused.1 renewal).2 = .none := by decide
@[req "ARC-31a"] theorem lost_refused :
    attempt paid (renewWith { eligible with lostKey := true }) = .none := by decide
@[req "ARC-31a"] theorem unresolved_refused :
    attempt paid (renewWith { eligible with unresolved := true }) = .none := by decide
@[req "ARC-31a"] theorem high_cap_refused :
    attempt above renewal = .none := by decide
@[req "ARC-31a"] theorem single_refused :
    attempt single renewal = .none := by decide
@[req "ARC-31a"] theorem third_refused :
    (advance paid (run paid (sealedFirst ++ [renewal])) renewal).2 = .none := by decide
@[req "STA-23"] theorem ended_mint_refused :
    (advance paid (run paid [.endWork]) firstMint).2 = .none := by decide
@[req "ARC-31a"] theorem exhaustion_stops :
    (advance paid (run paid (sealedFirst ++ [.usage false 5000])) renewal).2 = .none := by decide

def activeKey : Key := ⟨1, 10⟩
def activeLine := Line.tagged activeKey 3 10 true
def opaqueLine := Line.other [255,13] none
def file : List Line := [activeLine, .tagged ⟨2,20⟩ 3 20 true, opaqueLine]

@[req "twr-1x04d"] theorem retirement_progress :
    edit activeKey file (.retire 3 20) = some [activeLine, opaqueLine] := by decide

@[req "twr-1x04d"] theorem active_retirement_refused :
    edit activeKey file (.retire 3 10) = none := by decide

/-- The only line of the active key, tagged with the fingerprint of an abandoned one. -/
def mistagged : Line := .tagged activeKey 3 20 true

@[req "twr-1x04d"] theorem mistagged_active_kept :
    edit activeKey [mistagged, .tagged ⟨2,20⟩ 3 20 true] (.retire 3 20) = some [mistagged] := by
  decide

/-- Key 2's line, whose tag names key 3. -/
def mistaggedFile : List Line := [activeLine, .tagged ⟨2,20⟩ 3 30 true]

@[req "twr-1x04d"] theorem mistagged_refused :
    edit activeKey mistaggedFile (.retire 3 20) = none := by decide

def nextKey : Key := ⟨2, 20⟩

/-- `rotation_non_lockout` is not vacuous. -/
theorem rotation_progress :
    (edit activeKey [activeLine] (.add 3 nextKey)).bind (edit nextKey · (.retire 3 10)) =
      some [.tagged nextKey 3 20 true] := by decide

@[req "twr-1x04d"] theorem active_refused :
    edit activeKey file (.revoke 3) = none := by decide

@[req "twr-1x04d"] theorem add_before_unterminated :
    edit activeKey file (.add 4 ⟨3,30⟩) = some (.tagged ⟨3,30⟩ 4 30 true :: file) := by decide

@[req "twr-1x04d"] theorem revoke_progress :
    edit activeKey (.tagged ⟨4,40⟩ 8 40 true :: file) (.revoke 8) = some file := by decide

@[req "STA-23"] def witnessBound : Nat := history.length

end TauWeb.Confinement
