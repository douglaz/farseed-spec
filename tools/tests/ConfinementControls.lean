import TauWeb.Confinement
open TauWeb.Confinement

/-! Concrete specializations where dropping just the premise makes the conclusion false.
The control runner checks this file first, then deletes each marked premise. -/

def released := (redactBytes [1] some []).toOption.getD []
def original := run single [firstMint]
def over := Action.usage false 5001
def keys (xs : List Line) := xs.filterMap Line.key
def removed (xs : List Line) := (edit activeKey xs (.retire 3 10)).getD []
def malformed := [Line.tagged activeKey 3 20 true]

theorem member_required :
    [1] ∈ ([] : List Bytes) →
    released ≠ [1] := by decide

theorem nonempty_required :
    ([] : Bytes) ≠ [] →
    (redactBytes [] some [[]]).toOption ≠ some [] := by decide

theorem success_required :
    (redactBytes [1,2,3] some junction).toOption = some [2] →
    hit [2] junction = false := by decide

theorem issuer_required :
    Honored single original over →
    (advance single original over).1.first ≤ single.slots * single.limit := by
  unfold over
  try unfold Honored
  decide

theorem present_required :
    activeKey ∈ keys [] →
    activeKey ∈ keys ((edit activeKey [] .read).getD []) := by decide

theorem other_required :
    10 ≠ activeKey.fingerprint →
    activeKey ∈ keys (removed file) := by decide

theorem accurate_tag_required :
    20 = activeKey.fingerprint →
    (edit activeKey malformed (.retire 3 20)).all
      (fun after => decide (activeKey ∈ keys after)) = true := by decide
