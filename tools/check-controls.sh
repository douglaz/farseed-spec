#!/usr/bin/env bash
# Controls: prove each specification gate can fail, for the reason it exists
# (CNF-3's rule, applied to this repository's own gates) -- and, where a gate
# could pass by refusing everything, that it still accepts what it must.
#
# Each control copies the tree to a scratch directory, breaks one thing, and
# requires the gate to go red with exactly one finding, naming that thing. A red
# for another reason -- a mutation that did not apply, a second finding the
# mutation caused by accident -- is not evidence the check works, and fails the
# control. `.github/workflows/ci.yml` runs this after check-all.sh on every
# pull request and every push to main.
#
# Controls run in parallel, CONTROL_JOBS at a time (default: one per CPU, at most four):
# each runs in its own scratch copy, its stdout and stderr are held in files, and both are
# printed in the order the controls appear here, once every earlier control has finished.
# Stdout, stderr and the exit status are each the ones a one-at-a-time run gives
# (CONTROL_JOBS=1 is that run). Sent to one place, the two streams interleave per control
# instead: a control's stderr follows its stdout. A passing run writes nothing to stderr.
#
# Exit status 0 = every control passed.

set -uo pipefail

cd "$(dirname "$0")/.." || exit 2

fail=0
passed=0
expected=0

# Keep one copy at a time inside this repository. Exclude private run material and the
# scratch root itself; the source tree may contain other runs' scratch too.
scratch_root="$(mktemp -d "$PWD/.control-scratch.XXXXXXXX")" || exit 2
readonly scratch_root
trap 'rm -rf -- "$scratch_root"' EXIT

copy_tree() {
  local destination="$1" entry
  mkdir "$destination/repo" || exit 2
  while IFS= read -r -d '' entry; do
    # Copy only top-level entries that hold tracked files: the gates read the tree git
    # tracks (plus build caches inside it), never local records, scratch or .git itself.
    [ -n "$(git ls-files -- "${entry#./}" | head -n 1)" ] || continue
    cp -a --reflink=auto -- "$entry" "$destination/repo/" || exit 2
  done < <(find . -mindepth 1 -maxdepth 1 -print0)
}

# The scheduler. `schedule BODY ARGS...` runs one control in a background subshell whose
# counters start at zero; it leaves the control's stdout, stderr and its own fail, passed and
# expected counts in the jobs directory. `flush` prints finished controls strictly in
# schedule order and adds their counts here, so the summary below reads the same totals a
# one-at-a-time run accumulates. A control with no counts aborted (copy_tree's `exit 2`):
# its output is printed, every control already started is waited for, and the run exits 2
# with nothing after it printed -- what the one-at-a-time run does at that control.
if [ -z "${CONTROL_JOBS+set}" ]; then
  CONTROL_JOBS="$(nproc 2>/dev/null)" || CONTROL_JOBS=1
  [ "$CONTROL_JOBS" -le 4 ] 2>/dev/null || CONTROL_JOBS=4
fi
if ! [[ "$CONTROL_JOBS" =~ ^[1-9][0-9]{0,2}$ ]]; then
  echo "::error::CONTROL_JOBS must be a whole number from 1 to 999, not '$CONTROL_JOBS'"
  exit 2
fi
jobs_dir="$scratch_root/jobs"
mkdir "$jobs_dir" || exit 2
scheduled=0
flushed=0
running=0

flush() {
  local id f p e
  while [ "$flushed" -lt "$scheduled" ]; do
    id="$jobs_dir/$flushed"
    [ -e "$id.done" ] || return 0
    cat -- "$id.out"
    cat -- "$id.err" >&2
    if ! read -r f p e < "$id.tally" 2>/dev/null; then
      wait
      exit 2
    fi
    [ "$f" -eq 0 ] || fail=1
    passed=$((passed + p))
    expected=$((expected + e))
    rm -f -- "$id.out" "$id.err" "$id.tally" "$id.done"
    flushed=$((flushed + 1))
  done
}

schedule() {
  local id="$jobs_dir/$scheduled"
  while [ "$running" -ge "$CONTROL_JOBS" ]; do
    wait -n
    running=$((running - 1))
    flush
  done
  (
    (
      fail=0 passed=0 expected=0
      "$@"
      echo "$fail $passed $expected" > "$id.tally"
    ) > "$id.out" 2> "$id.err" < /dev/null
    : > "$id.done"
  ) &
  scheduled=$((scheduled + 1))
  running=$((running + 1))
  flush
}

# control NAME GATE MUTATION LABEL TOKEN
#   MUTATION is evaluated inside the scratch copy; it must exit 0 or the control
#   fails as "did not apply". LABEL is the gate's finding line that must carry
#   TOKEN; every other finding line must read "none".
control() { schedule control_body "$@"; }
control_body() {
  local name="$1" gate="$2" mutate="$3" label="$4" token="$5"
  local location="${6:-docs/design/}"
  expected=$((expected + 1))
  local tmp
  tmp="$(mktemp -d -p "$scratch_root")"
  copy_tree "$tmp"
  if ! (cd "$tmp/repo" && eval "$mutate"); then
    echo "::error::$name: the mutation did not apply"; fail=1; rm -rf "$tmp"; return
  fi
  local out rc
  out="$(cd "$tmp/repo" && python3 "$gate" 2>&1)"
  rc=$?
  rm -rf "$tmp"
  local findings
  findings="$(grep -E '^[A-Z ]+:' <<<"$out" | grep -vc ': none$')"
  if [ "$rc" -eq 0 ]; then
    echo "::error::$name: $gate passed"; echo "$out"; fail=1
  elif ! grep -qE "^$label: .*$token" <<<"$out"; then
    echo "::error::$name: the red is not under '$label' naming $token"; echo "$out"; fail=1
  elif [ "$findings" -ne 1 ]; then
    echo "::error::$name: $findings findings, expected exactly one"; echo "$out"; fail=1
  elif [ "$label" = 'WITNESS PAIRS' ] && ! python3 tools/tests/witness_pair_cases.py verify "$token" "$location" <<<"$out"; then
    echo "::error::$name: expected exactly one pair finding item and no unrelated output"; echo "$out"; fail=1
  else
    echo "ok: $name -> $label names $token"
    passed=$((passed + 1))
  fi
}

# passes NAME GATE MUTATION
#   The other direction: a gate that reddens on everything is not a check. The
#   mutation must apply and the gate must stay green.
passes() { schedule passes_body "$@"; }
passes_body() {
  local name="$1" gate="$2" mutate="$3"
  expected=$((expected + 1))
  local tmp
  tmp="$(mktemp -d -p "$scratch_root")"
  copy_tree "$tmp"
  if ! (cd "$tmp/repo" && eval "$mutate"); then
    echo "::error::$name: the mutation did not apply"; fail=1; rm -rf "$tmp"; return
  fi
  local out rc
  out="$(cd "$tmp/repo" && python3 "$gate" 2>&1)"
  rc=$?
  rm -rf "$tmp"
  if [ "$rc" -ne 0 ]; then
    echo "::error::$name: $gate went red"; echo "$out"; fail=1
  else
    echo "ok: $name -> stays green"
    passed=$((passed + 1))
  fi
}

# formal_control NAME MUTATION TOKEN [ABSENT]
#   The formal gate's shape differs: no labelled finding lines, one FAIL. The gate must go
#   red naming TOKEN, and must not name ABSENT (the neighbour the mutation leaves within
#   policy). Runs on the scratch copy's own .lake, so the rebuild is incremental.
FORMAL=tools/check_formal.sh

formal_control() { schedule formal_control_body "$@"; }
formal_control_body() {
  local name="$1" mutate="$2" token="$3" absent="${4:-}"
  expected=$((expected + 1))
  local tmp
  tmp="$(mktemp -d -p "$scratch_root")"
  copy_tree "$tmp"
  if ! (cd "$tmp/repo" && eval "$mutate"); then
    echo "::error::$name: the mutation did not apply"; fail=1; rm -rf "$tmp"; return
  fi
  local out rc
  out="$(cd "$tmp/repo" && bash "$FORMAL" 2>&1)"
  rc=$?
  rm -rf "$tmp"
  if [ "$rc" -eq 0 ]; then
    echo "::error::$name: the formal gate passed"; echo "$out"; fail=1
  elif ! grep -qF "$token" <<<"$out"; then
    echo "::error::$name: the red does not name $token"; echo "$out"; fail=1
  elif [ -n "$absent" ] && grep -qF "$absent" <<<"$out"; then
    echo "::error::$name: the red also names $absent, which is within policy"; echo "$out"; fail=1
  else
    echo "ok: $name -> $token"
    passed=$((passed + 1))
  fi
}

# Feed isolated source mutations directly to the elaborator. No writes to the shared cache.
confinement_controls() {
  expected=$((expected + 1))
  if (cd tools/formal && lake env python3 ../check_confinement.py); then
    passed=$((passed + 1))
  else
    echo "::error::formal: confinement controls failed"
    fail=1
  fi
}
schedule confinement_controls

ALLOC=tools/formal/TauWeb/Allocation.lean

# `lake build` accepts a sorry with a warning; only the gate's axiom walk sees sorryAx.
formal_control "formal: a sorry the build accepts" \
  "sed -i 's/^@\[req \"STA-22a\"\] theorem total : ∀ n, n < count → n ≠ 5 → (row n).isSome := by decide$/@[req \"STA-22a\"] theorem total : ∀ n, n < count → n ≠ 5 → (row n).isSome := by sorry/' $ALLOC && grep -q ':= by sorry' $ALLOC" \
  "TauWeb.Allocation.total (STA-22a) depends on [sorryAx]"

# The same proof inside and outside Explore: only the outside one is refused.
formal_control "formal: native_decide outside Explore" \
  "printf '\nnamespace TauWeb.Explore\ntheorem in_explore : TauWeb.Allocation.count = 7 := by native_decide\nend TauWeb.Explore\ntheorem TauWeb.Allocation.outside_explore : TauWeb.Allocation.count = 7 := by native_decide\n' >> $ALLOC" \
  "TauWeb.Allocation.outside_explore uses native_decide outside TauWeb.Explore" \
  "in_explore"

# Reachability is read through Lean: a commented-out import does not count.
formal_control "formal: a module file the umbrella does not import" \
  "printf 'import TauWeb.Req\nnamespace TauWeb.Orphan\ndef unread : Nat := 1\nend TauWeb.Orphan\n' > tools/formal/TauWeb/Orphan.lean && printf '\n-- import TauWeb.Orphan\n' >> tools/formal/TauWeb.lean" \
  "nothing imports TauWeb.Orphan"

formal_control "formal: a CNF identifier in the formal tree" \
  "printf '\n-- exercised by CNF-83\n' >> $ALLOC" \
  "a CNF identifier in tools/formal/"

# The restored-seed guard (STA-22b, 2026-09-09) is one field of TauWeb.Allocation.current.
# Flipped, `lake build` must go red with exactly one error, in the allocation module, and it
# must be `decide` refuting stale_sheet_refused's own proposition -- a second error would
# mean a neighbouring witness asserts what this guard decides, and a red elsewhere would
# mean the mutation broke something other than the property it targets.
# Rehearsed at bound 4: bounded_nodup stays green; reuse through a restored sheet needs
# ceremony, exportSheet, allocate, restore, allocate, which is 5 events.
restored_seed_flip() {
  local tmp out rc
  expected=$((expected + 1))
  tmp="$(mktemp -d -p "$scratch_root")"
  copy_tree "$tmp"
  if ! (cd "$tmp/repo" && sed -i 's/^  restoredAllocatesNone := true$/  restoredAllocatesNone := false/' $ALLOC && grep -q '^  restoredAllocatesNone := false$' $ALLOC); then
    echo "::error::formal: the guard flip did not apply"; fail=1
  else
    out="$(cd "$tmp/repo" && bash "$FORMAL" 2>&1)"
    rc=$?
    if [ "$rc" -eq 0 ]; then
      echo "::error::formal: the formal gate passed with the restored-seed guard removed"; echo "$out"; fail=1
    elif [ "$(grep -c '^error: TauWeb/' <<<"$out")" -ne 1 ]; then
      echo "::error::formal: the guard flip did not produce exactly one error"; echo "$out"; fail=1
    elif ! grep -qE "^error: TauWeb/Allocation.lean:[0-9]+:[0-9]+: Tactic .decide. proved that the proposition" <<<"$out" \
         || ! grep -A1 'proved that the proposition' <<<"$out" | grep -q '(staleSheetTrace current).issued = \[m1, m0\]'; then
      echo "::error::formal: the red is not decide refuting stale_sheet_refused in the allocation module"; echo "$out"; fail=1
    else
      echo "ok: formal: the restored-seed guard flipped -> stale_sheet_refused"; passed=$((passed + 1))
    fi
  fi
  rm -rf "$tmp"
}
schedule restored_seed_flip

# A decided witness no trace in the emitter names (Witnesses.lean) is red, naming it, before
# any file is written.
formal_control "formal: a tagged witness the emitter does not reach" \
  "printf '\n@[req \"STA-22b\"] theorem TauWeb.Allocation.unreached : TauWeb.Allocation.init.journal.epoch = 0 := by decide\n' >> $ALLOC" \
  "witness TauWeb.Allocation.unreached is tagged but no trace in the emitter reaches it (module allocation)"

DECL=tools/formal/TauWeb/Declaration.lean

# The field table (ARC-39) is a function over TauWeb.Declaration.Field with no wildcard: a
# field added without its row is a missing case, red at the table before anything else.
formal_control "formal: a declaration field added without its row" \
  "sed -i 's/^  | defaultCredentials$/  | defaultCredentials\n  | added/' $DECL && grep -q '^  | added$' $DECL" \
  "Field.added"

# The 2026-09-16 rule -- what an empty list means is the field's own -- is one field of
# TauWeb.Declaration.current. Flipped, the build must go red with decide refuting
# empty_inbound_refused's own proposition: the empty inbound list with a socket answering
# is a finding.
formal_control "formal: the empty-list rule flipped" \
  "sed -i 's/^@\[req \"ARC-39\"\] def current : Params := { emptyMeansPerField := true }$/@[req \"ARC-39\"] def current : Params := { emptyMeansPerField := false }/' $DECL && grep -q 'def current : Params := { emptyMeansPerField := false }$' $DECL" \
  "r.verdict Field.listenersInbound = some Verdict.finding ∧ r.delivered = false
is false"

RELAY=tools/formal/TauWeb/Relay.lean

# The 2026-09-16 fix -- two orderings where the shorthand named one -- is one field of
# TauWeb.Relay.current. Flipped, the relay's only order is against OK, which collapses
# authAccepted and okSent into one gate. `lake build` must go red with exactly two errors, both
# the first ordering: `decide` refuting dial_before_auth_refused, whose dial before the AUTH now
# reaches the dialer, and `decide` refuting `bounded`, which closes over that same property
# within the bound. A third error, or a red naming the second ordering -- which the shorthand
# keeps, and which needs no guard -- would mean the flip broke something other than the property
# it targets.
relay_ordering_flip() {
  local tmp out rc
  expected=$((expected + 1))
  tmp="$(mktemp -d -p "$scratch_root")"
  copy_tree "$tmp"
  if ! (cd "$tmp/repo" && sed -i 's/^@\[req "CHN-15"\] def current : Params := { dialRequiresAuthAccepted := true }$/@[req "CHN-15"] def current : Params := { dialRequiresAuthAccepted := false }/' $RELAY && grep -q 'def current : Params := { dialRequiresAuthAccepted := false }$' $RELAY); then
    echo "::error::formal: the ordering flip did not apply"; fail=1
  else
    out="$(cd "$tmp/repo" && bash "$FORMAL" 2>&1)"
    rc=$?
    if [ "$rc" -eq 0 ]; then
      echo "::error::formal: the formal gate passed with the two orderings collapsed"; echo "$out"; fail=1
    elif [ "$(grep -c '^error: TauWeb/' <<<"$out")" -ne 2 ]; then
      echo "::error::formal: the ordering flip did not produce exactly two errors"; echo "$out"; fail=1
    elif ! grep -qF 's.dialed = [] ∧ s.okSent = false ∧ s.phase = Phase.authAccepted ∧ s.accepted = true' <<<"$out" \
         || ! grep -qF '(s.dialed.isEmpty || s.accepted)' <<<"$out"; then
      echo "::error::formal: the reds are not dial_before_auth_refused and bounded"; echo "$out"; fail=1
    elif grep -qF 's.forwarded = 0 ∧ s.okSent = false ∧ s.phase = Phase.closed' <<<"$out"; then
      echo "::error::formal: a red also names the second ordering, which the shorthand keeps"; echo "$out"; fail=1
    else
      echo "ok: formal: the two orderings collapsed -> dial_before_auth_refused and bounded"; passed=$((passed + 1))
    fi
  fi
  rm -rf "$tmp"
}
schedule relay_ordering_flip

# The dialer takes the classified address and nothing else: a hostname passed to it is a type
# error, so "without a second resolution inside the dialer" is checked by the elaborator rather
# than asserted in prose.
formal_control "formal: a hostname passed to the dialer" \
  "printf '\ndef TauWeb.Relay.dialsAName : TauWeb.Relay.Addr := TauWeb.Relay.dial (TauWeb.Relay.Host.dns 1)\n' >> $RELAY" \
  "Host.dns 1"

DISP=tools/formal/TauWeb/Dispatch.lean

# The planes are functions over TauWeb.Dispatch.Kind with no wildcard: an operation added without
# one is a missing case, red at the plane before anything else.
formal_control "formal: a dispatch operation added without a plane" \
  "sed -i 's/^  | create$/  | added\n  | create/' $DISP && grep -q '^  | added$' $DISP" \
  "Kind.added"

PINS=tools/formal/TauWeb/Pins.lean

# The admission source is a type, and a source added without the scopes it may pin is a missing
# case in TauWeb.Pins.admits before anything else -- so a new way for a value to reach the
# harness admits nothing until someone decides what it may pin.
formal_control "formal: a pin source added without what it may pin" \
  "sed -i 's/^  | modelText\$/  | modelText\n  | vendorNotify/' $PINS && grep -q '^  | vendorNotify\$' $PINS" \
  "Source.vendorNotify"

# A mutation must fail in exactly the named property declarations of one module, once each.
# Checking the source locations also rejects syntax/type errors, stale anchors and unrelated
# failed proofs. decl_control FILE NAME MUTATION DECLARATION...
decl_control() { schedule decl_control_body "$@"; }
decl_control_body() {
  local source="$1" name="$2" mutate="$3"
  shift 3
  expected=$((expected + 1))
  local tmp rc
  tmp="$(mktemp -d -p "$scratch_root")"
  copy_tree "$tmp"
  if ! (cd "$tmp/repo" && eval "$mutate"); then
    echo "::error::$name: the mutation did not apply"; fail=1; rm -rf "$tmp"; return
  fi
  (cd "$tmp/repo" && bash "$FORMAL") > "$tmp/output" 2>&1
  rc=$?
  if [ "$rc" -eq 0 ]; then
    echo "::error::$name: the formal gate passed"; fail=1
  elif python3 - "$tmp/repo/$source" "$tmp/output" "$@" <<'PYCONTROL'
import re
import sys
from pathlib import Path
source = Path(sys.argv[1]).read_text().splitlines()
lines = Path(sys.argv[2]).read_text().splitlines()
actual = []
for i, line in enumerate(lines):
    if not line.startswith("error: "):
        continue
    if line in ("error: Lean exited with code 1", "error: build failed"):
        continue
    match = re.fullmatch(r"error: TauWeb/%s:(\d+):\d+: (.*)" % re.escape(Path(sys.argv[1]).name),
                         line)
    if not match:
        print("Unexpected failure:", line)
        sys.exit(1)
    preceding = "\n".join(source[:int(match[1])])
    declarations = re.findall(r"(?:^|\] )(?:theorem|def) (\w+)", preceding, re.MULTILINE)
    decl = declarations[-1] if declarations else "<none>"
    tail = lines[i + 1:]
    # A warning or Lake progress line is outside this error's diagnostic. Keep the
    # proposition or residual goal complete; only recognized diagnostic boundaries end it.
    boundaries = ("error: ", "warning: ", "info: ", "trace: ", "✔ ", "✖ ",
                  "⚠ ", "ℹ ",
                  "Build completed", "Some required targets logged failures:",
                  "- TauWeb.", "LEAN_PATH=")
    end = next((n for n, text in enumerate(tail) if text.startswith(boundaries)), len(tail))
    body = tail[:end]
    if match[2] == "Tactic `decide` proved that the proposition":
        if len(body) < 2 or not any(text.strip() for text in body[:-1]) or body[-1] != "is false":
            print("The decision did not report a false proposition:", line)
            sys.exit(1)
    elif match[2] == "unsolved goals":
        # These exact residual goals are the counterexamples to universal source,
        # durability and binding theorems. Generic open goals, resource failures and printer errors
        # remain unacceptable.
        open_goals = {
            ("no_rescue_session_before_fill", "case boot.attest",
             "⊢ Source.attest author = Source.rescueLast"),
            ("no_rescue_session_before_fill", "case boot.published",
             "⊢ Source.published = Source.rescueLast"),
            ("attest_acceptance_consumes", "case isTrue", "⊢ m ∈ k.consumed"),
            ("consumed_step", "case restart", "⊢ m ∈ []"),
            # Exact branch after the contact guards; the required session equality stays fixed.
            ("admit_dispatched", "case h_2.isFalse.isFalse.isFalse.isFalse", "⊢ rq.session = ap.session"),
        }
        if (not body or (decl, body[0], body[-1]) not in open_goals or
                sum(text.lstrip().startswith("case ") for text in body) != 1 or
                sum(text.lstrip().startswith("⊢ ") for text in body) != 1):
            print("Unexpected open goal:", line, body[:2], body[-2:])
            sys.exit(1)
        if decl == "no_rescue_session_before_fill" and "hadm : True" not in body:
            print("The source branch did not reach its forbidden admission:", line)
            sys.exit(1)
    else:
        print("Unexpected failure:", line)
        sys.exit(1)
    actual.append(decl)
if sorted(actual) != sorted(sys.argv[3:]):
    print("Expected property failures:", sys.argv[3:])
    print("Actual property failures:", actual)
    sys.exit(1)
PYCONTROL
  then
    echo "ok: $name -> exactly $*"
    passed=$((passed + 1))
  else
    echo "::error::$name: wrong property failures"; cat "$tmp/output"; fail=1
  fi
  rm -rf "$tmp"
}

# Rehearsed at bound 4: removing this guard fails backup_missing_refused alone.
# The other allocation witnesses carry a durable ceremony; the no-reuse theorem does not
# need this guard, so bounded_nodup stays green too.
decl_control "$ALLOC" "formal: the generated-seed ceremony gate dropped" \
  "sed -i 's/^  backupRecorded := true }\$/  backupRecorded := false }/' $ALLOC && grep -q '^  backupRecorded := false }\$' $ALLOC" \
  backup_missing_refused

pins_control() { decl_control "$PINS" "$@"; }
dispatch_control() { decl_control "$DISP" "$@"; }

# Local unsent proof, durable terminalization and pending sender fence. Each mutation has
# its isolated refusal; legitimate progress is independently checked below.
decl_control "$ALLOC" "formal: possibly-sent create treated as unsent" \
  "sed -i 's/unsentFailure : Bool := true/unsentFailure : Bool := false/' $ALLOC" \
  possibly_sent_failure_refused

decl_control "$ALLOC" "formal: failed terminal append applied" \
  "sed -i 's/failureDurable : Bool := true/failureDurable : Bool := false/' $ALLOC" \
  failure_append_refused

decl_control "$ALLOC" "formal: pending sender ignores terminalization" \
  "sed -i 's/senderFence : Bool := true/senderFence : Bool := false/' $ALLOC" \
  terminal_sender_refused terminal_intent_refused

# Refusing at the shared readiness boundary must fail actual send progress and the
# guard-removal admissions, while every terminalization refusal remains intact.
decl_control "$ALLOC" "formal: create readiness refuses every sender" \
  "sed -i '/^def createReady /{n;s/.*/  false/;}' $ALLOC && grep -A1 '^def createReady ' $ALLOC | grep -qx '  false'" \
  terminal_sender_admitted terminal_intent_admitted replay_sender_no_resend failed_append_sender_progress \
  restored_create_refused restored_create_admitted old_epoch_create_refused old_epoch_create_admitted \
  restored_intent_admitted old_epoch_intent_admitted

decl_control "$ALLOC" "formal: create readiness ignores import and epoch" \
  "sed -i 's/ \&\& localEpoch w i)\$/)/' $ALLOC && ! grep -q 'localEpoch w i)\$' $ALLOC" \
  restored_create_refused old_epoch_create_refused restored_intent_refused old_epoch_intent_refused

decl_control "$ALLOC" "formal: create approval ignores import and epoch" \
  "sed -i '/^def approveCreate /{n;s/createReady p w i/!p.senderFence || w.journal.entries.contains ⟨i, .reserved⟩/;}' $ALLOC && grep -A1 '^def approveCreate ' $ALLOC | grep -q 'if !p.senderFence'" \
  restored_intent_refused old_epoch_intent_refused

decl_control "$ALLOC" "formal: imported prefix claims no later sends" \
  "sed -i 's/!w.journal.restored/true/' $ALLOC" \
  imported_failure_refused restored_create_refused restored_intent_refused

decl_control "$ALLOC" "formal: stale failure proof sequence accepted" \
  "sed -i 's/checkedSequence == w.journal.sequence/true/' $ALLOC" \
  stale_sequence_refused

decl_control "$ALLOC" "formal: old epoch supplies current unsent proof" \
  "sed -i 's/i.epoch == w.journal.epoch/true/' $ALLOC" \
  old_epoch_failure_refused old_epoch_create_refused old_epoch_intent_refused

decl_control "$ALLOC" "formal: non-reserved allocation gains failure proof" \
  "sed -i 's/w.journal.entries.contains ⟨i, .reserved⟩ \&\& unsent w i checkedSequence/unsent w i checkedSequence/' $ALLOC" \
  nonreserved_failure_refused

decl_control "$ALLOC" "formal: all local terminalization refused" \
  "sed -i 's/(!p.unsentFailure || failureEligible w i checkedSequence)/false/' $ALLOC" \
  failed_create_keeps_index unsent_failure_durable possibly_sent_failure_admitted \
  failure_append_admitted imported_failure_admitted \
  stale_sequence_admitted failure_retains_lineage terminal_intent_refused terminal_sender_refused old_epoch_failure_admitted nonreserved_failure_admitted

dispatch_control "formal: deleted machine traffic allowed" \
  "sed -i 's/deletionContact : Bool := true/deletionContact : Bool := false/' $DISP" \
  deleted_command_refused deleted_reboot_refused deleted_collection_refused reused_connection_refused \
  opening_command_refused opening_collection_refused deleted_index_refused missing_contact_refused deletion_append_admitted

# Remove only the missing exact mapping branch: deletion and read classification stay
# checked, and all mapped-traffic progress and deleted-machine refusals must still prove.
dispatch_control "formal: missing exact contact mapping accepted" \
  "sed -i 's/(contactMachine j rq.target).isNone/false/' $DISP && grep -qF 'else if p.deletionContact && machineTraffic rq && false then' $DISP" \
  missing_contact_refused

dispatch_control "formal: collection confused with vendor evidence" \
  "sed -i 's/(rq.kind == .read \&\& rq.readRoute == .machine)/false/' $DISP" \
  deleted_collection_refused reused_connection_refused opening_collection_refused deleted_index_refused missing_contact_refused same_entry_contact_preserved deletion_append_admitted

dispatch_control "formal: deletion blocks independently authorized vendor read" \
  "sed -i 's/rq.kind == .read \&\& rq.readRoute == .machine/rq.kind == .read/' $DISP" \
  deleted_vendor_read_authority

dispatch_control "formal: connection readiness refuses every request" \
  "sed -i '/| some (rq, ap) => sendRequest/s/rq ap ok/rq { ap with facts := ap.facts + 1 } ok/' $DISP" \
  opening_command_refused opening_command_admitted opening_collection_refused \
  opening_collection_admitted connection_progress replayed_connection_admitted closed_connection_admitted sibling_connection_progress

dispatch_control "formal: pending connection survives replay or closure" \
  "sed -i 's/pendingCleared : Bool := true/pendingCleared : Bool := false/' $DISP" \
  replayed_connection_refused closed_connection_refused

dispatch_control "formal: local closure drops sibling connection" \
  "sed -i 's/pair.1.connection != some c/false/' $DISP" \
  sibling_connection_progress

dispatch_control "formal: deletion compared by shared entry" \
  "sed -i 's/(contactMachine j t).any fun v => j.contains (.deleted v)/j.any fun rec => match rec with | .deleted v => resolve j t == resolve j (.vendor v) | _ => false/' $DISP" \
  same_entry_contact_preserved

dispatch_control "formal: unsuccessful deletion append treated as durable" \
  "sed -i 's/append p w (.deleted v) ok/append p w (.deleted v) true/' $DISP" \
  failed_deletion_append_progress deletion_append_refused

dispatch_control "formal: deleted harness reboot omitted from machine traffic" \
  "sed -i 's/rq.kind == .deliveryReboot || //' $DISP" \
  deleted_reboot_refused

# Processed authority: exact semantic failures, including progress properties.
AUTH=tools/formal/TauWeb/Authority.lean
authority_control() { decl_control "$AUTH" "$@"; }

# Delete each concrete predicate at its own boundary; flipping a broader parameter is
# insufficient to show that the source check itself remains covered.
authority_control "formal: authority actor request session check removed" \
  "sed -i 's/(!p.requestSession || work.request.session == a.who.session)/true/' $AUTH" \
  borrowed_session_refused

authority_control "formal: authority machine membership check removed" \
  "sed -i 's/!p.machineMembership || a.bound.contains e/true/' $AUTH" \
  unbound_entry_refused live_entry_growth_refused paused_growth_refused unlocked_paused_growth_refused fenced_binding_growth_refused

authority_control "formal: authority growth exclusivity check removed" \
  "sed -i 's/(!p.exclusiveBinding || !p.growthExclusive || bindingFree p w who \[entry\])/true/' $AUTH" \
  live_entry_growth_refused fenced_binding_growth_refused

authority_control "formal: authority request original limits check removed" \
  "sed -i 's/(!p.requestOriginal || k.original == currentLimits a original)/true/' $AUTH" \
  request_original_limits_refused superseded_key_refused

authority_control "formal: authority unsentContinuation" \
  "sed -i 's/  unsentContinuation : Bool := true/  unsentContinuation : Bool := false/' $AUTH" \
  issued_continuation_refused

authority_control "formal: authority validationTerminal" \
  "sed -i 's/  validationTerminal : Bool := true/  validationTerminal : Bool := false/' $AUTH" \
  validation_terminal_ends

authority_control "formal: authority publicationDispatch" \
  "sed -i 's/  publicationDispatch : Bool := true/  publicationDispatch : Bool := false/' $AUTH" \
  publication_barrier_refused publication_after_durable_confirmation

authority_control "formal: authority endFence" \
  "sed -i 's/  endFence : Bool := true/  endFence : Bool := false/' $AUTH" \
  ended_refused late_publication_refused validation_and_readmission_cannot_revive session_end_paths_fence end_cannot_resume historical_record_without_revival cap_end_cannot_repair validation_terminal_ends fresh_identity_end_refused fresh_actor_end_authority_refused self_resume_fences_without_check renewing_cap_end_cannot_repair superseded_cap_exhaustion_ends

authority_control "formal: authority workerIdentity" \
  "sed -i 's/  workerIdentity : Bool := true/  workerIdentity : Bool := false/' $AUTH" \
  stale_worker_refused incarnation_fence_after_resume end_cannot_resume execution_collision_refused retired_execution_refused unauthorized_resume_refused

authority_control "formal: authority hidePreserves" \
  "sed -i 's/  hidePreserves : Bool := true/  hidePreserves : Bool := false/' $AUTH" \
  hidden_progress

authority_control "formal: authority ceremonyHideLocks" \
  "sed -i 's/  ceremonyHideLocks : Bool := true/  ceremonyHideLocks : Bool := false/' $AUTH" \
  ceremony_hide_locks inactive_ceremony_completion_refused interrupted_ceremony_without_guard

authority_control "formal: authority validationRequired" \
  "sed -i 's/  validationRequired : Bool := true/  validationRequired : Bool := false/' $AUTH" \
  suspension_refused wrong_continuation_refused invalidation_requires_new_validation unsafe_validation_refused changed_dispatch_requires_current_validation unsafe_boundary_refused resume_validation_refused fresh_resume_validation_progress

authority_control "formal: authority validationMatches" \
  "sed -i 's/  validationMatches : Bool := true/  validationMatches : Bool := false/' $AUTH" \
  wrong_continuation_refused changed_dispatch_requires_current_validation fresh_resume_validation_progress

authority_control "formal: authority publicationOrigin" \
  "sed -i 's/  publicationOrigin : Bool := true/  publicationOrigin : Bool := false/' $AUTH" \
  stale_origin_refused

authority_control "formal: authority individualOnly" \
  "sed -i 's/  individualOnly : Bool := true/  individualOnly : Bool := false/' $AUTH" \
  ended_admitted_without_fence late_publication_without_fence stale_origin_transferred_without_guard individual_end_keeps_sibling end_resumes_without_fence scoped_end_keeps_nonholders fresh_identity_without_session_end fresh_actor_without_session_end

authority_control "formal: authority exclusiveBinding" \
  "sed -i 's/  exclusiveBinding : Bool := true/  exclusiveBinding : Bool := false/' $AUTH" \
  live_predecessor_refuses_successor live_entry_growth_refused fenced_binding_admission_refused fenced_binding_growth_refused incarnation_retirement_keeps_binding

authority_control "formal: authority procuredEligibility" \
  "sed -i 's/  procuredEligibility : Bool := true/  procuredEligibility : Bool := false/' $AUTH" \
  expired_session_ssh_refused expiry_spreads_without_scope uncertain_clock_then_unchanged_repair repair_cannot_renew both_clock_discrepancies_required cap_end_cannot_repair incompatible_acceptance_withheld validation_terminal_ends request_original_limits_refused resume_without_sealed_terminal_withholds lost_terminal_stays_withheld_until_end initial_without_terminal_refused no_terminal_resume_stays_held session_end_paths_fence lost_key_second_resume_refused locked_seal_refused \
  renewal_at_expiry_progress superseded_key_refused successor_requires_seal third_key_refused early_renewal_refused cap_exhaustion_never_renews failed_renewal_ends changed_terms_renewal_ends barred_renewal_withholds held_key_expiry_ends renewing_repair_cannot_renew renewing_cap_end_cannot_repair superseded_cap_exhaustion_ends expired_key_cannot_repair

authority_control "formal: authority renewalOnce" \
  "sed -i 's/  renewalOnce : Bool := true/  renewalOnce : Bool := false/' $AUTH" \
  third_key_refused

authority_control "formal: authority renewalAtExpiry" \
  "sed -i 's/  renewalAtExpiry : Bool := true/  renewalAtExpiry : Bool := false/' $AUTH" \
  early_renewal_refused

authority_control "formal: authority renewalTerms" \
  "sed -i 's/  renewalTerms : Bool := true/  renewalTerms : Bool := false/' $AUTH" \
  changed_terms_renewal_ends

authority_control "formal: authority renewalFailureEnds" \
  "sed -i 's/  renewalFailureEnds : Bool := true/  renewalFailureEnds : Bool := false/' $AUTH" \
  failed_renewal_ends changed_terms_renewal_ends

# Delete each renewal predicate at its own boundary.
authority_control "formal: renewal at cap exhaustion" \
  "sed -i 's/k.state == .expired \&\& renewalLeft p a/renewalLeft p a/' $AUTH" \
  validation_terminal_ends cap_exhaustion_never_renews renewing_cap_end_cannot_repair
authority_control "formal: superseded key's cap exhaustion does not end" \
  "sed -i 's/(k.original == original \&\& k.state == .exhausted)/false/' $AUTH" \
  superseded_cap_exhaustion_ends
authority_control "formal: assessment repairs an expired key" \
  "sed -i 's/a.renewalDue || !(k.original/!(k.original/' $AUTH" \
  expired_key_cannot_repair
authority_control "formal: renewal without a sealed predecessor" \
  "sed -i 's/ \&\& a.sealedTerminal \&\& !a.lostKey/ \&\& !a.lostKey/' $AUTH" \
  held_key_expiry_ends
authority_control "formal: renewal despite a lost-key hold" \
  "sed -i 's/a.sealedTerminal \&\& !a.lostKey/a.sealedTerminal/' $AUTH" \
  held_key_expiry_ends
authority_control "formal: renewal before its intent is established" \
  "sed -i 's/ \&\& ev.clockValid \&\& ev.resolved \&\& ev.appended//' $AUTH" \
  barred_renewal_withholds
authority_control "formal: failed renewal installs a successor" \
  "sed -i 's/else if ev.minted \&\& /else if /' $AUTH" \
  failed_renewal_ends
authority_control "formal: renewal after End" \
  "sed -i 's/if w.fenced.contains a.who || w.ended.contains a.who.session || !available p w || a.paused then w else/if false then w else/' $AUTH" \
  ended_session_cannot_renew

authority_control "formal: authority scopedExpiry" \
  "sed -i 's/  scopedExpiry : Bool := true/  scopedExpiry : Bool := false/' $AUTH" \
  procured_expiry_keeps_independent_session independent_has_no_procured_deadline scoped_end_keeps_nonholders

authority_control "formal: authority preserveKnowledge" \
  "sed -i 's/  preserveKnowledge : Bool := true/  preserveKnowledge : Bool := false/' $AUTH" \
  successor_barrier_refused failed_confirmation_keeps_barrier validation_preserves_uncertainty changed_dispatch_requires_current_validation publication_barrier_refused publication_after_durable_confirmation

authority_control "formal: authority anchor" \
  "sed -i 's/&& e.anchorCheck//' $AUTH" \
  both_clock_discrepancies_required

authority_control "formal: authority pair" \
  "sed -i 's/&& e.pairCheck//' $AUTH" \
  both_clock_discrepancies_required

authority_control "formal: authority custody" \
  "sed -i 's/&& custody.writerOwnsStore//' $AUTH" \
  historical_record_requires_custody

authority_control "formal: authority connection" \
  "sed -i 's/ev.connected &&//' $AUTH" \
  current_connection_and_scan_required

authority_control "formal: authority scan" \
  "sed -i 's/ev.scanReady &&//' $AUTH" \
  current_connection_and_scan_required

authority_control "formal: authority unsent_validation" \
  "sed -i 's/&& ev.safeUnsent then/then/' $AUTH" \
  unsafe_validation_refused

authority_control "formal: authority unsent_boundary" \
  "sed -i 's/ev.safeUnsent && match a.validation with/match a.validation with/' $AUTH" \
  unsafe_boundary_refused

authority_control "formal: authority record_authorized" \
  "sed -i 's/custody.authorized &&//' $AUTH" \
  historical_record_requires_authorization

authority_control "formal: authority store_access" \
  "sed -i 's/&& custody.storeAccess//' $AUTH" \
  historical_record_requires_store_access

authority_control "formal: authority ceremony_owed" \
  "sed -i 's/if p.ceremonyHideLocks then pauseAll w else w/if p.ceremonyHideLocks then { pauseAll w with ceremonyOwed := false } else w/' $AUTH" \
  ceremony_hide_locks interrupted_ceremony_refused inactive_ceremony_completion_refused

authority_control "formal: authority pauseRequired" \
  "sed -i 's/  pauseRequired : Bool := true/  pauseRequired : Bool := false/' $AUTH" \
  pause_requires_resume incarnation_fence_after_resume

authority_control "formal: authority sealedTerminalRequired" \
  "sed -i 's/  sealedTerminalRequired : Bool := true/  sealedTerminalRequired : Bool := false/' $AUTH" \
  initial_without_terminal_refused successor_requires_seal

authority_control "formal: authority resumeTerminal" \
  "sed -i 's/  resumeTerminal : Bool := true/  resumeTerminal : Bool := false/' $AUTH" \
  resume_without_sealed_terminal_withholds lost_terminal_stays_withheld_until_end lost_key_second_resume_refused

authority_control "formal: ceremony must pause rather than End" \
  "sed -i 's/else { pauseAll w with locked := false, ceremony := true/else { endAll w with locked := false, ceremony := true/' $AUTH" \
  ceremony_pause_preserves_session completed_ceremony_progress paid_ceremony_preserves_key_and_approval interrupted_ceremony_without_guard failed_ceremony_append_without_guard mismatched_ceremony_without_guard inactive_ceremony_without_guard locked_ceremony_entry_without_check unlocked_ceremony_entry_progress

authority_control "formal: authority execution freshness" \
  "sed -i 's/  executionFresh : Bool := true/  executionFresh : Bool := false/' $AUTH" \
  self_resume_refused execution_collision_refused retired_execution_refused retired_admission_refused
authority_control "formal: admission omits execution freshness" \
  "sed -i 's/available p w \&\& freshExecution p w c.who/available p w/' $AUTH" \
  retired_admission_refused
authority_control "formal: resume omits execution freshness" \
  "sed -i 's/ceremonyFree p w \&\& freshExecution p w next/ceremonyFree p w/' $AUTH" \
  self_resume_refused execution_collision_refused retired_execution_refused
authority_control "formal: current incarnation collision" \
  "sed -i 's/a.who.incarnation == next.incarnation/false/' $AUTH" \
  execution_collision_refused self_resume_refused
authority_control "formal: retired incarnation reuse" \
  "sed -i 's/i.incarnation == next.incarnation/false/' $AUTH" \
  retired_execution_refused retired_admission_refused
authority_control "formal: session binding released by incarnation fence" \
  "sed -i 's/  bindingSessionLifetime : Bool := true/  bindingSessionLifetime : Bool := false/' $AUTH" \
  fenced_binding_admission_refused fenced_binding_growth_refused
authority_control "formal: resume forgets validation requirement" \
  "sed -i 's/interrupted := p.resumeValidation/interrupted := false/' $AUTH" \
  resume_validation_refused fresh_resume_validation_progress
authority_control "formal: resume forgets latched key loss" \
  "sed -i 's/(p.lostKeySticky \&\& b.lostKey)/false/' $AUTH" \
  lost_key_second_resume_refused
authority_control "formal: admission forgets durable session End" \
  "sed -i 's/!w.ended.contains c.who.session/true/' $AUTH" \
  fresh_identity_end_refused
authority_control "formal: resume forgets durable session End" \
  "sed -i 's/!w.ended.contains next.session/true/' $AUTH" \
  end_cannot_resume
authority_control "formal: authority forgets durable session End" \
  "sed -i 's/!w.ended.contains a.who.session/true/' $AUTH" \
  fresh_actor_end_authority_refused
authority_control "formal: unauthorized resume" \
  "sed -i 's/(!p.resumeAuthorized || ok)/true/' $AUTH" \
  unauthorized_resume_refused
authority_control "formal: resume while locked" \
  "sed -i 's/(!p.resumeUnlocked || !w.locked)/true/' $AUTH" \
  locked_resume_refused
authority_control "formal: growth while paused or locked" \
  "sed -i 's/(!p.growthAvailable || (available p w && !(w.actors.any fun a => a.who == who && a.paused)))/true/' $AUTH" \
  paused_growth_refused unlocked_paused_growth_refused
authority_control "formal: growth while unlocked but still paused" \
  "sed -i 's/(available p w \&\& !(w.actors.any fun a => a.who == who \&\& a.paused))/(available p w)/' $AUTH" \
  unlocked_paused_growth_refused

authority_control "formal: ceremony entry while locked" \
  "sed -i 's/(p.ceremonyUnlocked && w.locked)/false/' $AUTH" \
  locked_ceremony_entry_refused
authority_control "formal: terminal seal while locked" \
  "sed -i 's/!(p.sealUnlocked \&\& w.locked)/true/' $AUTH" \
  locked_seal_refused

authority_control "formal: unfinished ceremony bypasses authority" \
  "sed -i 's/(!p.ceremonyPending || !w.ceremonyOwed)/true/' $AUTH" \
  interrupted_ceremony_refused ceremony_pause_paths_refused inactive_ceremony_completion_refused completed_ceremony_without_release failed_ceremony_append_refused mismatched_ceremony_refused
authority_control "formal: replay forgets unfinished ceremony" \
  "sed -i 's/replay => { pauseAll w with dispatch/replay => { pauseAll w with ceremonyOwed := false, dispatch/' $AUTH" \
  interrupted_ceremony_refused completed_ceremony_without_release failed_ceremony_append_refused mismatched_ceremony_refused
authority_control "formal: ceremony completion without valid reentry" \
  "sed -i 's/(!p.ceremonyCompletion || choice.valid)/true/' $AUTH" \
  mismatched_ceremony_refused
authority_control "formal: ceremony completion before durable append" \
  "sed -i 's/(!p.ceremonyAppend || ok)/true/' $AUTH" \
  failed_ceremony_append_refused
authority_control "formal: inactive ceremony completion" \
  "sed -i 's/(!p.ceremonyActive || w.ceremony)/true/' $AUTH" \
  inactive_ceremony_completion_refused
authority_control "formal: completed ceremony remains owed" \
  "sed -i 's/ceremonyOwed := !p.ceremonyRelease/ceremonyOwed := true/' $AUTH" \
  ceremony_pause_preserves_session completed_ceremony_progress paid_ceremony_preserves_key_and_approval failed_ceremony_append_without_guard mismatched_ceremony_without_guard inactive_ceremony_without_guard locked_ceremony_entry_without_check unlocked_ceremony_entry_progress

# A valid continuation remains accepted after harmless ordinary hide/return insertion.
authority_positive_continuation() {
  local authority_positive
  expected=$((expected + 1))
  authority_positive="$(mktemp -d -p "$scratch_root")"
  copy_tree "$authority_positive"
  if (cd "$authority_positive/repo" &&
      sed -i 's/\.lifecycle (.admit candidateB true), \.lifecycle (.suspend bob)/.lifecycle (.admit candidateB true), .lifecycle .hide, .lifecycle .visible, .lifecycle (.suspend bob)/' "$AUTH" &&
      grep -qxF '  .lifecycle (.admit candidateB true), .lifecycle .hide, .lifecycle .visible, .lifecycle (.suspend bob), .lifecycle (.validate execB ready)]' "$AUTH" &&
      bash "$FORMAL") > "$authority_positive/output" 2>&1; then
    echo "ok: formal: authority valid hidden successor continuation -> stays green"
    passed=$((passed + 1))
  else
    echo "::error::formal: authority valid hidden successor continuation went red"
    cat "$authority_positive/output"
    fail=1
  fi
  rm -rf -- "$authority_positive"
}
schedule authority_positive_continuation

pin_diagnostic_parser() {
  expected=$((expected + 1))
  if python3 tools/test_pins_control_diagnostics.py "$scratch_root"; then
    echo "ok: formal: pin diagnostic parser regressions"
    passed=$((passed + 1))
  else
    echo "::error::formal: pin diagnostic parser regressions"; fail=1
  fi
}
schedule pin_diagnostic_parser

# The order-exclusion guard is separate from association admission. Its removal sends the
# excluded order, while both canonical receipt and association risks remain in evidence.
dispatch_control "formal: unavailable-identity order exclusion dropped" \
  "sed -i 's/identityExclusion : Bool := true/identityExclusion : Bool := false/' $DISP && grep -q 'identityExclusion : Bool := false' $DISP" \
  excluded_order_refused withheld_association_excludes

# Collapsing source admission permits model text and bypasses author matching as well.
# The dedicated ceremony and valid attest traces must remain green; only these refusals and
# the independent bounded property turn red. The rescue-source witness fixes its own guard.
pins_control "formal: the admission source collapsed" \
  "sed -i 's/^@\[req \"ARC-43\"\] def current : Params := { sourceAdmitsPin := true }$/@[req \"ARC-43\"] def current : Params := { sourceAdmitsPin := false }/' $PINS && grep -q 'def current : Params := { sourceAdmitsPin := false }' $PINS" \
  installed_pin_from_model_text_refused published_rescue_refused wrong_author_refused wrong_author_then_valid bounded

pins_control "formal: attest admits a forbidden rescue pin" \
  "sed -i 's/| .attest _, .boot _ => false/| .attest _, .boot _ => true/' $PINS && grep -q '| .attest _, .boot _ => true' $PINS" \
  no_rescue_session_before_fill attest_rescue_refused

pins_control "formal: recorded-empty rescue baseline refused" \
  "sed -i 's/old.getD \[\]/old.getD fresh/' $PINS && grep -q 'old.getD fresh' $PINS" \
  recorded_empty_rescue_admitted

pins_control "formal: rescue confirmation weakened to inequality" \
  "sed -i 's/!fresh.isEmpty \&\& fresh.all (fun key => !(old.getD \[\]).contains key)/!fresh.isEmpty \&\& fresh != old.getD []/' $PINS && grep -qF 'fresh != old.getD []' $PINS" \
  reordered_rescue_refused overlapping_rescue_refused

pins_control "formal: unread rescue baseline treated as recorded empty" \
  "sed -i 's/(k.snapshot.lookup m).any (fun old =>/(some ((k.snapshot.lookup m).getD none)).any (fun old =>/' $PINS && grep -qF '(some ((k.snapshot.lookup m).getD none)).any (fun old =>' $PINS" \
  unread_rescue_baseline_refused

# An always-refusing attest source is not safe admission. Its positive traces, including each
# guard-removed acceptance, must fail while the universal refusal properties remain provable.
# The earlier-attest-pin refusal also changes because its initial pin is no longer admitted.
pins_control "formal: valid attest admission disabled" \
  "sed -i 's/| .attest author, .machine => !p.attestAuthorMatches || author == plantedSender m/| .attest author, .machine => false/' $PINS && grep -q '| .attest author, .machine => false' $PINS" \
  attest_admits_and_connects wrong_author_admitted wrong_author_then_valid repeat_attest_refused \
  repeat_attest_admitted attest_per_machine failed_attest_admitted failed_append_then_valid \
  attest_after_job_pin_admitted unused_attest_after_reinstall_admitted \
  consumed_attest_after_reinstall_refused earlier_attest_overlap_refused bounded_lifecycle_reachable

pins_control "formal: attest author matching disabled" \
  "sed -i 's/attestAuthorMatches : Bool := true/attestAuthorMatches : Bool := false/' $PINS && grep -q 'attestAuthorMatches : Bool := false' $PINS" \
  wrong_author_refused wrong_author_then_valid bounded

pins_control "formal: attest single use disabled" \
  "sed -i 's/attestSingleUse : Bool := true/attestSingleUse : Bool := false/' $PINS && grep -q 'attestSingleUse : Bool := false' $PINS" \
  repeat_attest_refused consumed_attest_after_reinstall_refused

pins_control "formal: attest admits before a durable append" \
  "sed -i 's/attestDurable : Bool := true/attestDurable : Bool := false/' $PINS && grep -q 'attestDurable : Bool := false' $PINS" \
  failed_attest_refused

# Disable one Restore guard at its refusal's run, leaving the proposition and the
# independent guards unchanged. Each mutation must refute exactly that declaration;
# the separate admitted witness and the other production traces must still build.
pins_control "formal: restored pin used before revalidation" \
  "sed -i 's/(run (current) init restoreWaitingEvents)/(run ({ current with restoreBeforeContact := false }) init restoreWaitingEvents)/' $PINS && grep -qF '(run ({ current with restoreBeforeContact := false }) init restoreWaitingEvents).sessions.map (·.keys) = []' $PINS" \
  restore_waiting_refused

pins_control "formal: Restore verification without read authority" \
  "sed -i 's/(run (current) init restoreUnauthorizedEvents)/(run ({ current with restoreReadAuthorized := false }) init restoreUnauthorizedEvents)/' $PINS && grep -qF '(run ({ current with restoreReadAuthorized := false }) init restoreUnauthorizedEvents).sessions.map (·.keys) = []' $PINS" \
  restore_unauthorized_read_refused

pins_control "formal: Restore verification accepts a different saved set" \
  "sed -i 's/(run ({ current with publishedWithin := false }) init restoreDifferentEvents)/(run ({ current with publishedWithin := false, restoreSavedPin := false }) init restoreDifferentEvents)/' $PINS && grep -qF '(run ({ current with publishedWithin := false, restoreSavedPin := false }) init restoreDifferentEvents).sessions.map (·.keys) = []' $PINS" \
  restore_different_set_refused

pins_control "formal: Restore verification releases before a durable append" \
  "sed -i 's/(run (current) init restoreFailedAppendEvents)/(run ({ current with restoreEvidenceDurable := false }) init restoreFailedAppendEvents)/' $PINS && grep -qF '(run ({ current with restoreEvidenceDurable := false }) init restoreFailedAppendEvents).sessions.map (·.keys) = []' $PINS" \
  restore_failed_append_refused

# The same form for the retry offer: disable the within-installation guard at the retry check
# inside its own theorem, leaving the trace's run under current. Only that declaration turns red.
pins_control "formal: Restore retry offered after a recorded contradiction" \
  "sed -i 's/retryAvailable (current) k entryA = false/retryAvailable ({ current with publishedWithin := false }) k entryA = false/' $PINS && grep -qF 'retryAvailable ({ current with publishedWithin := false }) k entryA = false' $PINS" \
  restore_contradiction_withdraws_retry

# Attest is a first contact only (CHN-5): with the guard removed an introduction replaces a job
# pin, which its refused witness sees and bounded sees through its firstContactOnly clause -- the
# one control that makes that clause false.
pins_control "formal: attest after an installed pin" \
  "sed -i 's/attestFirstContact : Bool := true/attestFirstContact : Bool := false/' $PINS && grep -q 'attestFirstContact : Bool := false' $PINS" \
  attest_after_job_pin_refused bounded

# A pin journaled without its consumption recorded: bounded reds through its consumed-introduction
# clause -- an attest pin has a consumed introduction -- on the first attest pin, beside the
# witnesses that assert consumption. It exercises that clause alone: under current the first-contact
# guard refuses a second attest whatever consumed holds, so this never reaches firstContactOnly.
pins_control "formal: attest pin without a consumed introduction" \
  "sed -i 's/consumed := if pin.source.isAttest then pin.entry :: k.consumed else k.consumed/consumed := if pin.source.isAttest \&\& false then pin.entry :: k.consumed else k.consumed/' $PINS && grep -q 'isAttest && false then' $PINS" \
  attest_acceptance_consumes attest_admits_and_connects wrong_author_admitted wrong_author_then_valid \
  repeat_attest_refused attest_per_machine failed_attest_admitted failed_append_then_valid \
  attest_after_job_pin_admitted unused_attest_after_reinstall_admitted \
  consumed_attest_after_reinstall_refused bounded

pins_control "formal: restart forgets consumed introductions" \
  "sed -i 's/| .restart => { k with sessions := \[\], halts := \[\] }/| .restart => { k with consumed := [], sessions := [], halts := [] }/' $PINS && grep -q '| .restart => { k with consumed := \[\]' $PINS" \
  consumed_step consumed_attest_after_reinstall_refused repeat_attest_refused bounded

# Both directions of the new source branch: admitting a rescue pin violates source scope,
# while an always-refusing installed branch fails successful publication evidence. The new
# older-job trace needs its intermediate publication, and the machine-isolation and disjoint
# traces need their positive publication contacts.
pins_control "formal: LNVPS publication admits a rescue pin" \
  "sed -i 's/| .published, .boot _ => false/| .published, .boot _ => true/' $PINS && grep -q '| .published, .boot _ => true' $PINS" \
  no_rescue_session_before_fill published_rescue_refused bounded

pins_control "formal: valid LNVPS publication disabled" \
  "sed -i 's/| .published, .machine => true/| .published, .machine => false/' $PINS && grep -q '| .published, .machine => false' $PINS" \
  published_source_admitted partial_then_complete_admitted \
  complete_contradiction_admitted_without_guard incomplete_publication_admitted_without_guard \
  overlapping_publication_admitted_without_guard old_pin_admitted_without_reinstall_guard \
  old_pin_admitted_after_restart_without_reinstall_guard pending_restart_then_fresh_admitted \
  pending_restart_per_machine fresh_reinstall_admitted publication_history_per_machine \
  replacement_without_reinstall_refused replacement_without_reinstall_admitted_without_guard \
  cross_source_replacement_refused cross_source_replacement_admitted_without_guard \
  cross_source_after_reinstall_admitted compact_history_keeps_boundary \
  split_partial_completion_admitted \
  partial_polls_complete_after_restart refused_observation_blocks_later_installation \
  duplicate_observation_does_not_restore_pin historic_session_survives_reinstall \
  older_job_after_restart_refused other_machine_job_history_admitted disjoint_after_job_admitted \
  restore_retry_after_failure_admits restore_partial_retry_admits restore_failed_append_retry_admits restore_prior_contradiction_refused restore_complete_mismatch_refused restore_failed_conflict_stays_withheld restore_waiting_admitted_without_guard restore_contradiction_admitted_without_guard restore_unauthorized_read_admitted_without_guard restore_failed_append_admitted_without_guard restore_different_set_admitted_without_guard \
  restore_contradiction_withdraws_retry restore_contradiction_retry_offered_without_guard

# The new observation witness now retains a predecessor pin when an incomplete publication is admitted.
pins_control "formal: incomplete LNVPS publication admitted" \
  "sed -i 's/publishedComplete : Bool := true/publishedComplete : Bool := false/' $PINS && grep -q 'publishedComplete : Bool := false' $PINS" \
  incomplete_publication_refused empty_publication_refused partial_then_complete_admitted \
  complete_contradiction_after_incomplete_refused complete_contradiction_admitted_without_guard \
  incomplete_history_refuses_after_reinstall_restart older_incomplete_history_refuses \
  compact_history_keeps_boundary split_partial_completion_admitted bounded \
  observed_keys_after_reinstall_refused

# Removing the whole freshness guard also admits the new earlier job/attest overlaps.
pins_control "formal: overlapping LNVPS publication admitted" \
  "sed -i 's/publishedFresh : Bool := true/publishedFresh : Bool := false/' $PINS && grep -q 'publishedFresh : Bool := false' $PINS" \
  incomplete_history_refuses_after_reinstall_restart \
  older_incomplete_history_refuses overlapping_publication_refused \
  older_publication_still_refused_after_restart \
  refused_complete_publication_remains_history \
  refused_observation_blocks_later_installation duplicate_observation_does_not_restore_pin bounded \
  earlier_job_exact_refused earlier_job_overlap_refused earlier_attest_overlap_refused \
  older_job_after_restart_refused

# This removes only the earlier installed-pin comparison. Earlier publication groups stay
# checked, so the job/attest refusals and the independent bounded property isolate the gap.
# The shared earlier-pin comparison also protects the new kept-root ready-to-reset witness.
pins_control "formal: earlier installed pins omitted from publication freshness" \
  "sed -i 's/^  freshAgainstPriorPins k m keys$/  true/' $PINS && grep -q '^  true$' $PINS" \
  earlier_job_exact_refused earlier_job_overlap_refused earlier_attest_overlap_refused \
  older_job_after_restart_refused bounded \
  kept_root_keys_after_reinstall_refused

pins_control "formal: current installation contradicts an observation" \
  "sed -i 's/publishedWithin : Bool := true/publishedWithin : Bool := false/' $PINS && grep -q 'publishedWithin : Bool := false' $PINS" \
  complete_contradiction_after_incomplete_refused older_incomplete_history_refuses \
  refused_complete_publication_remains_history bounded \
  restore_prior_contradiction_refused restore_complete_mismatch_refused restore_contradiction_refused \
  restore_contradiction_withdraws_retry

# The new ready-to-reset observation witness also needs its incomplete predecessor history.
pins_control "formal: incomplete LNVPS publications lost from history" \
  "sed -i 's/if pr == .machine then/if pr == .machine \&\& complete keys then/' $PINS && grep -q 'if pr == .machine && complete keys then' $PINS" \
  partial_then_complete_admitted complete_contradiction_after_incomplete_refused \
  incomplete_history_refuses_after_reinstall_restart older_incomplete_history_refuses \
  compact_history_keeps_boundary partial_polls_complete_after_restart \
  split_partial_completion_admitted \
  observed_keys_after_reinstall_refused \
  restore_prior_contradiction_refused

# The dedicated second ceremony and all new cross-installation traces need a boundary;
# without it, their installation ordinals, pin admissions or contacts change.
# Both new freshness refusals also need reinstall to advance the installation and retire its pin.
pins_control "formal: reinstall keeps old installed pin active" \
  "sed -i 's/reinstallRetiresPin : Bool := true/reinstallRetiresPin : Bool := false/' $PINS && grep -q 'reinstallRetiresPin : Bool := false' $PINS" \
  incomplete_history_refuses_after_reinstall_restart \
  overlapping_publication_refused overlapping_publication_admitted_without_guard \
  older_publication_still_refused_after_restart refused_complete_publication_remains_history \
  old_pin_refused_pending_reinstall old_pin_refused_after_pending_restart \
  pending_restart_then_fresh_admitted pending_restart_per_machine \
  fresh_reinstall_admitted publication_history_per_machine bounded \
  job_pin_after_reinstall_admitted unused_attest_after_reinstall_admitted \
  consumed_attest_after_reinstall_refused cross_source_after_reinstall_admitted \
  compact_history_keeps_boundary refused_observation_blocks_later_installation \
  duplicate_observation_does_not_restore_pin historic_session_survives_reinstall \
  dedicated_reinstall_admitted earlier_job_exact_refused earlier_job_overlap_refused \
  earlier_attest_overlap_refused older_job_after_restart_refused disjoint_after_job_admitted \
  kept_root_keys_after_reinstall_refused observed_keys_after_reinstall_refused \
  restore_retired_pin_refused

# The older job-read pin remains earlier only if restart keeps the ordinal.
# Both new freshness refusals also need restart to retain the installation ordinal.
pins_control "formal: restart loses installed generation" \
  "sed -i 's/| .restart => { k with sessions := \[\], halts := \[\] }/| .restart => { k with installedGeneration := [], sessions := [], halts := [] }/' $PINS && grep -q '| .restart => { k with installedGeneration := \[\]' $PINS" \
  job_pin_after_reinstall_admitted unused_attest_after_reinstall_admitted \
  consumed_attest_after_reinstall_refused older_publication_still_refused_after_restart \
  old_pin_refused_after_pending_restart pending_restart_then_fresh_admitted pending_restart_per_machine \
  older_job_after_restart_refused \
  kept_root_keys_after_reinstall_refused observed_keys_after_reinstall_refused

# The new observation freshness refusal also needs restart to retain earlier observations.
pins_control "formal: restart loses publication history" \
  "sed -i 's/| .restart => { k with sessions := \[\], halts := \[\] }/| .restart => { k with publicationGroups := [], sessions := [], halts := [] }/' $PINS && grep -q '| .restart => { k with publicationGroups := \[\]' $PINS" \
  partial_polls_complete_after_restart incomplete_history_refuses_after_reinstall_restart \
  older_publication_still_refused_after_restart \
  observed_keys_after_reinstall_refused \
  restore_complete_mismatch_refused restore_failed_conflict_stays_withheld restore_failed_append_retry_admits restore_contradiction_refused

# The second dedicated job read without a reinstall is an additional same-installation trap.
pins_control "formal: installed pin replaces another source without reinstall" \
  "sed -i 's/installedFirstContact : Bool := true/installedFirstContact : Bool := false/' $PINS && grep -q 'installedFirstContact : Bool := false' $PINS" \
  cross_source_replacement_refused second_job_without_reinstall_refused bounded

# The barrier's carve-out is what is dispatched, not what is outstanding: an unresolved box-plane
# command still bars a cloud-plane operation (STA-24's general rule and STA-20b's planned-reset
# prerequisites). Narrowed to cloud-plane callers, the bounded property -- which is
# stated without `bars`, so it decides what `bars` reads -- must go red, beside the two traces in
# which a command's barrier is what refuses a cloud-plane operation: the reinstall a stray command
# pre-empts, and the rescue activation that waits for the command still running. A disposed
# command's reach is read through `bars` too, so the reset it must keep refused goes out: the one
# after an activation confirmed before the disposition. The resource key's own witnesses, which
# this mutation does not touch, stay green.
# The new partial-abandonment witness needs the undisposed command to bar the flow destroy too.
# Rehearsed 2026-10-19: the activation/reset bars theorem also depends on commands barring cloud-plane work.
dispatch_control "formal: an unresolved box-plane command barring nothing" \
  "sed -i \"s/^  else if cloudPlane k' then true\$/  else if cloudPlane k' then cloudPlane k/\" $DISP && grep -q \"else if cloudPlane k' then cloudPlane k\" $DISP" \
  command_preempts_reinstall_without_guard reset_waits_for_other_commands \
  activation_before_disposition_not_counted bounded \
  undisposed_command_bars_flow_destroy \
  command_bars_activation_and_reset

# Rehearsed 2026-10-18: the hold refuses a second command under a fresh call id;
# bounded also reaches that case with its second command in the alphabet.
# Rehearsed 2026-10-18: the new refusal, isolation and reboot traces need the hold; the
# counterfactual stop trace now expects it too.
# Rehearsed 2026-10-19: the reboot behind an unresolved command needs the hold too.
dispatch_control "formal: the machine command hold dropped" \
  "sed -i 's/commandHold : Bool := true/commandHold : Bool := false/' $DISP && grep -q 'commandHold : Bool := false' $DISP" \
  command_preempts_reinstall_without_guard second_command_held hold_reads_and_other_machines \
  command_holds_delivery_reboot \
  delivery_reboot_same_boot_refused delivery_reboot_failed_append_holds delivery_reboot_collection_identity \
  bounded

# Rehearsed 2026-10-19: a hold that covers only a following command lets the harness's reboot
# start beside the command still running.
dispatch_control "formal: the command hold leaves the reboot out" \
  "sed -i \"s/^    (k' == .exec || k' == .deliveryReboot)\$/    (k' == .exec)/\" $DISP && grep -q \"^    (k' == .exec)\$\" $DISP" \
  command_holds_delivery_reboot

# Matching reboot approvals follow factsReboot, so aliasing only the canonical facts
# preserves accepted histories and isolates the same-session exec-approval refusal.
dispatch_control "formal: delivery reboot facts aliased to exec facts" \
  "sed -i 's/^def factsReboot : Facts := 11$/def factsReboot : Facts := factsExec/' $DISP && grep -q '^def factsReboot : Facts := factsExec$' $DISP" \
  delivery_reboot_exec_approval_refused

# Rehearsed 2026-10-18: treating the record's own boot as a result releases the command.
dispatch_control "formal: same-boot delivery reboot settled" \
  "sed -i 's/rebootBootChange : Bool := true/rebootBootChange : Bool := false/' $DISP && grep -q 'rebootBootChange : Bool := false' $DISP" \
  delivery_reboot_same_boot_refused

# STA-24's resource key is one field of TauWeb.Dispatch.current. Switched to the call id -- STA-8
# alone, which "speaks of a call", and every request carries a fresh one -- the barrier refuses
# nothing across call ids. Exactly these go red: the two witnesses the key is for; the two other
# refusals it holds up; the disposition's admitted side, which the key changes too; `bounded`,
# which closes over the barrier; and every trace that states a refusal by the barrier of a call
# under another id -- the reinstall's and the reset's own barrier after a disposition ends, the
# command that pre-empts a reinstall, the reset behind a disposition that was refused or is read
# as never recorded, the activation behind a disposition refused for naming a settled call beside
# it, and the activation behind a command still running. The newest-read pair's without-guard
# side also sees it: the reset's barrier must refuse the later requests in that trace.
# The reset offer's witness, which is the durability rule's and not the key's, stays green.
# The new partial-abandonment witness also needs the barrier to hold across call ids.
# Rehearsed 2026-10-17: the approved reset still waits for its new activation's confirmation.
# The unresolved activation is also shown before a withdrawn approval's reset.
# Rehearsed 2026-10-18: the new hold and reboot refusal traces also need the resource key to
# survive a fresh call id.
# Rehearsed 2026-10-19: the activation/reset trace also needs the command to bar fresh call ids,
# and so does the reboot behind a command.
dispatch_control "formal: the barrier keyed on the call id" \
  "sed -i 's/{ resourceKey := .entry,/{ resourceKey := .call,/' $DISP && grep -q '{ resourceKey := .call,' $DISP" \
  same_action_new_call_id_refused second_index_same_entry_refused boot_id_change_not_success_refused \
  resolution_append_failed_refused disposition_unrestricted_admitted destructive_choice_stops_commands \
  command_preempts_reinstall_without_guard disposition_names_own_unresolved_calls disposition_names_every_call_unresolved \
  replayed_invalid_disposition_means_nothing spent_activation_counted_without_guard return_to_rescue_trace \
  reset_waits_for_other_commands undisposed_command_bars_flow_destroy approved_reinstall_keeps_disposition_activation_boundary \
  unresolved_activation_before_withdrawal_shown second_command_held hold_reads_and_other_machines \
  command_holds_delivery_reboot \
  delivery_reboot_same_boot_refused delivery_reboot_failed_append_holds delivery_reboot_collection_identity \
  command_bars_activation_and_reset bounded

# A disposition's reach, its end and what it may name (STA-24, 2026-10-13) are fields of
# TauWeb.Dispatch.Params, each control one bad edit of one field's rule value. A red set also
# holds another guard's without-guard side where the edit changes what that trace was built to
# show; each comment names the trace the edit is for.

# The reach taken from the resource instead of from the disposed calls: a command after a
# disposed activation that continues must dispatch, and is refused. Two more see it: the
# inference request under a disposition on its own resource, and the command the stop's
# without-guard side expected to go out.
# The omitted-call witness also needs a continuing replacement to permit commands outside its disposed calls' reach.
# Rehearsed 2026-10-18: the rebuilt rescue and partial-abandonment traces need the continuing
# choice to admit B.
# Rehearsed 2026-10-19: the guard-off reboot must stay outside the disposed command's reach.
dispatch_control "formal: a disposition's reach taken from the resource" \
  "sed -i 's/reach : Reach := .disposed/reach : Reach := .resource/' $DISP && grep -q 'reach : Reach := .resource' $DISP" \
  continuing_permits_what_was_barred command_preempts_reinstall_without_guard read_and_inference_never_restricted \
  reset_waits_for_other_commands undisposed_command_bars_flow_destroy omitted_call_stays_settled \
  delivery_reboot_dispatched_without_destructive_stop

# The reach applied to every dispatch, the read exemption dropped: a read under a standing
# destructive disposition must dispatch, and is refused -- in the trace that is for it and in the
# abandonment trace, on both of that one's sides.
# The omitted-call witness also needs its continuing replacement to leave commands unrestricted.
# Rehearsed 2026-10-18: the rebuilt rescue and partial-abandonment traces need the continuing
# choice to admit B.
# Rehearsed 2026-10-19: the guard-off reboot must stay outside the disposed command's reach.
dispatch_control "formal: a disposition's reach applied to every dispatch" \
  "sed -i 's/reach : Reach := .disposed/reach : Reach := .everyDispatch/' $DISP && grep -q 'reach : Reach := .everyDispatch' $DISP" \
  read_does_not_lift_abandonment read_lifts_abandonment_without_guard continuing_permits_what_was_barred \
  command_preempts_reinstall_without_guard read_and_inference_never_restricted reset_waits_for_other_commands \
  undisposed_command_bars_flow_destroy omitted_call_stays_settled \
  delivery_reboot_dispatched_without_destructive_stop

# The reach computed from the calls still unresolved instead of the disposed ones: it collapses
# to no restriction but the destructive stop, so every cloud-plane operation a disposition
# refused by its reach goes out -- the replaced continuation, the destroy under a reinstall, and
# the reset with no rescue activation, or with none that counts: one confirmed before the
# disposition, dispatched under a disposition since replaced, or no longer confirmed by the
# newest activation read.
# The new session-destroy refusal and the restated operation-kinds theorem both need the disposed calls' reach.
# Rehearsed 2026-10-17: an approval does not bypass the later reinstall disposition's reach.
# Rehearsed 2026-10-17: the new withdrawal-disposition trace also needs this boundary.
dispatch_control "formal: a disposition's reach computed from calls still unresolved" \
  "sed -i 's/reach : Reach := .disposed/reach : Reach := .stillUnresolved/' $DISP && grep -q 'reach : Reach := .stillUnresolved' $DISP" \
  disposition_one_continuation_refused replacement_in_force reset_without_rescue_refused \
  activation_before_disposition_not_counted activation_under_replaced_disposition_not_counted \
  return_to_rescue_trace \
  spent_activation_not_counted \
  abandonment_ends_at_its_destroy_alone session_destroy_under_abandonment_refused \
  approved_reinstall_keeps_disposition_activation_boundary \
  withdrawn_reset_under_reinstall_refused

# The lapse taken at any later intent: reset, disposition, read, command must end refused, and
# the read's own intent ends the restriction. Every trace that states a disposition still
# standing after a later intent sees it, a key registration's included, and so does the trace
# that replaces a disposition after its rescue activation: nothing stands to be replaced. The
# operation-kinds theorem loses the restriction at a non-destroy intent; the newest-read trace
# loses it at the activation intent, so its later reset goes out.
# The new dedicated reset-offer boundary also needs the reinstall disposition to survive activation.
# Rehearsed 2026-10-17: the disposition after approval also stands through its new activation.
# Rehearsed 2026-10-17: the new withdrawal-disposition trace also needs this boundary.
# Rehearsed 2026-10-18: admitting B must not lapse the continuing choice before its replacement
# names A again.
dispatch_control "formal: a disposition's restriction ended at any later intent" \
  "sed -i 's/lapse : Lapse := .continuation/lapse : Lapse := .anyIntent/' $DISP && grep -q 'lapse : Lapse := .anyIntent' $DISP" \
  read_does_not_lift_abandonment abandonment_ends_at_its_destroy_alone continuing_permits_what_was_barred \
  disposed_activation_bars_commands_without_guard read_and_inference_never_restricted spent_activation_not_counted \
  preparation_keeps_restriction reinstall_does_not_refuse_key_registration activation_under_replaced_disposition_not_counted \
  return_to_rescue_trace omitted_call_stays_settled dedicated_reset_retires_prerequisites \
  approved_reinstall_keeps_disposition_activation_boundary withdrawn_reset_under_reinstall_refused

# The destructive stop dropped: a command after a disposed command with a destructive
# continuation must be refused, and so must one after a disposed activation. Neither disposed
# call bars a command, so the stop is all that refuses either.
# Rehearsed 2026-10-18: a late reboot result must leave the destructive disposition stopping
# commands.
# Rehearsed 2026-10-19: the harness reboot is refused by the destructive stop under reinstall
# and abandonment alike.
dispatch_control "formal: the destructive stop dropped" \
  "sed -i 's/destructiveStops : Bool := true/destructiveStops : Bool := false/' $DISP && grep -q 'destructiveStops : Bool := false' $DISP" \
  destructive_choice_stops_commands_after_activation destructive_choice_stops_commands delivery_reboot_late_result_keeps_disposition \
  destructive_choice_stops_delivery_reboot abandonment_stops_delivery_reboot

# The resource check on a disposition's named calls dropped: one recorded against the sibling
# entry is accepted and ends this entry's call, at recording and on replay alike.
dispatch_control "formal: a disposition matched to a call by call id alone" \
  "sed -i 's/dispositionOwnResource : Bool := true/dispositionOwnResource : Bool := false/' $DISP && grep -q 'dispositionOwnResource : Bool := false' $DISP" \
  disposition_names_own_unresolved_calls replayed_invalid_disposition_means_nothing

# The lapse taken at the reinstall's first operation: a command after the rescue activation must
# be refused, and the activation ends the restriction instead. A key registration's intent ends
# it too, and after the activation nothing stands for the operator to replace. The newest-read
# trace loses the restriction there too, so the reset after a non-confirming read goes out.
# The new dedicated reset-offer boundary also needs the reinstall disposition to survive activation.
# Rehearsed 2026-10-17: the disposition after approval also survives its first operation.
# Rehearsed 2026-10-17: the new withdrawal-disposition trace also needs this boundary.
dispatch_control "formal: a disposition's restriction ended at the reinstall's first operation" \
  "sed -i 's/lapse : Lapse := .continuation/lapse : Lapse := .firstOperation/' $DISP && grep -q 'lapse : Lapse := .firstOperation' $DISP" \
  preparation_keeps_restriction reinstall_does_not_refuse_key_registration \
  activation_under_replaced_disposition_not_counted return_to_rescue_trace \
  spent_activation_not_counted \
  dedicated_reset_retires_prerequisites \
  approved_reinstall_keeps_disposition_activation_boundary \
  withdrawn_reset_under_reinstall_refused

# Any reset ending the restriction: a reset with no rescue activation dispatched since the
# disposition must be refused by the disposition itself. The reset the return-to-rescue trace
# requests before the activation is confirmed is refused by the activation's barrier with or
# without this edit; what that trace loses is its first reset, the one with no activation at all.
# The resets behind an activation that does not count -- confirmed before the disposition, or
# dispatched under one since replaced, or no longer confirmed by its newest read -- go out
# the same way.
# Rehearsed 2026-10-17: the old activation cannot dispatch the disposition after approval.
# Rehearsed 2026-10-17: the new withdrawal-disposition trace also needs this boundary.
dispatch_control "formal: any reset taken for the reinstall" \
  "sed -i 's/resetIntoRescueOnly : Bool := true/resetIntoRescueOnly : Bool := false/' $DISP && grep -q 'resetIntoRescueOnly : Bool := false' $DISP" \
  reset_without_rescue_refused activation_before_disposition_not_counted \
  activation_under_replaced_disposition_not_counted return_to_rescue_trace \
  spent_activation_not_counted \
  approved_reinstall_keeps_disposition_activation_boundary \
  withdrawn_reset_under_reinstall_refused

# The abandonment case removed: the destroy intent must end the restriction, and does not.
# kinds_total still exhausts every kind.
# The new guard-removed session-destroy witness also relies on destroy ending the restriction.
dispatch_control "formal: abandonment never ends at destroy" \
  "sed -i 's/| .abandon, k => k == .destroy$/| .abandon, _ => false/' $DISP && grep -q '| .abandon, _ => false' $DISP" \
  abandonment_ends_at_its_destroy_alone \
  session_destroy_lifts_abandonment_without_guard

# The abandonment case widened: a reset intent must leave abandonment standing, and ends it.
# Exactly the operation-kinds theorem fails; kinds_total stays green.
dispatch_control "formal: abandonment also ends at reset" \
  "sed -i 's/| .abandon, k => k == .destroy$/| .abandon, k => k == .destroy || k == .reset/' $DISP && grep -q '| .abandon, k => k == .destroy || k == .reset' $DISP" \
  abandonment_ends_at_its_destroy_alone

# A confirmed activation counted despite its newest read no longer confirming it: the reset
# must be refused under the reinstall disposition, and instead goes out as its continuation.
# Rehearsed 2026-10-17: a separately approved reset must not open an installation under
# that same stale read; approved_spent_activation_opens_nothing fails too.
dispatch_control "formal: spent activation still counts for the reset" \
  "sed -i 's/newestActivationRead : Bool := true/newestActivationRead : Bool := false/' $DISP && grep -q 'newestActivationRead : Bool := false' $DISP" \
  spent_activation_not_counted approved_spent_activation_opens_nothing

# A session's destroy cannot be the abandonment flow. Removing the guard admits that
# request and falsifies both its refused witness and the operation-kinds theorem's refusal.
dispatch_control "formal: session destroy lifts abandonment" \
  "sed -i 's/sessionDestroyRefused : Bool := true/sessionDestroyRefused : Bool := false/' $DISP && grep -q 'sessionDestroyRefused : Bool := false' $DISP" \
  session_destroy_under_abandonment_refused abandonment_ends_at_its_destroy_alone

# The old machine-wide offer accepts predecessor prerequisites and changed current keys;
# the dedicated boundary witness also sees the predecessor's offer survive its rescue reset.
# Rehearsed 2026-10-17: both sides of the no-disposition boundary pair also compare offers:
# the refused side loses retirement, and the admitted side loses changed-key withholding.
# Rehearsed 2026-10-17: all three intervening-disposition traces also retire the old offer.
# Rehearsed 2026-10-17: the new approval and offer traces also detect this broken guard.
dispatch_control "formal: reset offer reads another installation or changed keys" \
  "sed -i 's/resetOfferCurrentInstallation : Bool := true/resetOfferCurrentInstallation : Bool := false/' $DISP && grep -q 'resetOfferCurrentInstallation : Bool := false' $DISP" \
  predecessor_reset_offer_refused changed_keys_reset_offer_refused dedicated_reset_retires_prerequisites \
  approved_reinstall_boundary_refused approved_reinstall_boundary_admitted_without_guard \
  approved_reinstall_after_done_disposition approved_reinstall_after_not_done_disposition \
  approved_reinstall_keeps_disposition_activation_boundary \
  kept_keys_reset_offer_refused stale_first_prerequisite_keeps_offer_withheld replaced_reinstall_keeps_approval

# Rehearsed 2026-10-17: without the separately approved boundary the first reset leaves the
# predecessor current, and the later rescue reset trace never reaches installation 1.
# Rehearsed 2026-10-17: both continuing dispositions preserve the separately approved boundary.
# Rehearsed 2026-10-17: the new approval and offer traces also detect this broken guard.
# Rehearsed 2026-10-17: the successor's re-approval opens the boundary; the ended-session
# refusal replaces the retired replay-survival witness and does not depend on this guard.
dispatch_control "formal: separately approved reinstall boundary dropped" \
  "sed -i 's/approvedReinstallBoundary : Bool := true/approvedReinstallBoundary : Bool := false/' $DISP && grep -q 'approvedReinstallBoundary : Bool := false' $DISP" \
  approved_reinstall_boundary_refused second_rescue_reset_opens_nothing_more \
  approved_reinstall_after_done_disposition approved_reinstall_after_not_done_disposition \
  replaced_reinstall_keeps_approval withdrawn_approval_reset_admitted_without_guard withdrawal_after_dispatch_refused successor_reapproval_opens_installation reapproval_requires_new_activation withdrawal_identity_and_failed_append

# Rehearsed 2026-10-17: dropping binding leaves admit_dispatched's session equality unproved
# and falsifies ended_session_approval_refused. dispatched_only_if uses admit_dispatched and
# produces no separate failure. The diagnostic contract accepts only that exact residual goal.
# Rehearsed 2026-10-18: the reboot approval refusal also depends on the intent approval binding
# its calling session.
dispatch_control "formal: approval session binding dropped" \
  "sed -i 's/if ap.session != rq.session then .refused .binding/if false then .refused .binding/' $DISP && grep -q 'if false then .refused .binding' $DISP" \
  admit_dispatched ended_session_approval_refused delivery_reboot_requires_approval

# Rehearsed 2026-10-17: ignoring an incomplete collection offers the reset after both
# changed-key and unchanged-key failures, in the main refusal and the entry-isolation trace.
dispatch_control "formal: failed prerequisite collection keeps the reset offered" \
  "sed -i 's/failedPrerequisiteWithdraws : Bool := true/failedPrerequisiteWithdraws : Bool := false/' $DISP && grep -q 'failedPrerequisiteWithdraws : Bool := false' $DISP" \
  failed_prerequisite_withdrawal_refused failed_collection_per_entry_and_installation

# Rehearsed 2026-10-17: the approval-bound reset without a qualifying activation is refused;
# the no-activation and spent-read witnesses also require this dispatch condition.
dispatch_control "formal: approval-bound reset bypasses rescue confirmation" \
  "sed -i 's/approvalResetRequiresRescue : Bool := true/approvalResetRequiresRescue : Bool := false/' $DISP && grep -q 'approvalResetRequiresRescue : Bool := false' $DISP" \
  approval_reset_requires_rescue_refused approved_reset_without_activation_opens_nothing \
  approved_spent_activation_opens_nothing reapproval_requires_new_activation

# Rehearsed 2026-10-17: an earlier installation's keys cannot make the successor's offer.
dispatch_control "formal: reset offer accepts earlier installation keys" \
  "sed -i 's/resetOfferFreshKeys : Bool := true/resetOfferFreshKeys : Bool := false/' $DISP && grep -q 'resetOfferFreshKeys : Bool := false' $DISP" \
  kept_keys_reset_offer_refused stale_first_prerequisite_keeps_offer_withheld

# Rehearsed 2026-10-17: recording a withdrawal must refuse its reset, also under a disposition.
dispatch_control "formal: reinstall withdrawal records but withdraws nothing" \
  "sed -i 's/reinstallWithdrawalEffective : Bool := true/reinstallWithdrawalEffective : Bool := false/' $DISP && grep -q 'reinstallWithdrawalEffective : Bool := false' $DISP" \
  withdrawn_approval_reset_refused replaced_reinstall_withdraws_approval \
  withdrawn_reset_under_reinstall_refused withdrawal_before_activation_named

# Both retained root keys and an earlier incomplete observation defeat the new pin. Bounded
# independently checks admission against earlier pins and observations at the transition.
pins_control "formal: ready-to-reset carries predecessor keys" \
  "sed -i 's/readyAfterReinstallFresh : Bool := true/readyAfterReinstallFresh : Bool := false/' $PINS && grep -q 'readyAfterReinstallFresh : Bool := false' $PINS" \
  kept_root_keys_after_reinstall_refused observed_keys_after_reinstall_refused bounded

# Reused request ids are unreachable. The positional state projection would still be right
# without the filter; bounded's independent freshRequests clause is what must turn red.
dispatch_control "formal: enumeration reuses a request call id" \
  "sed -i 's/).filter freshRequests$/)/' $DISP && ! grep -q ').filter freshRequests$' $DISP" \
  bounded

# A missing toolchain is a red gate, not a skip.
missing_toolchain() {
  local out
  expected=$((expected + 1))
  if out="$(env PATH=/nonexistent "$(command -v bash)" "$FORMAL" 2>&1)"; then
    echo "::error::formal: the gate passed with no toolchain on PATH"; echo "$out"; fail=1
  elif ! grep -q 'lake not on PATH' <<<"$out"; then
    echo "::error::formal: the red is not the missing toolchain"; echo "$out"; fail=1
  else
    echo "ok: formal: a missing toolchain -> lake not on PATH"; passed=$((passed + 1))
  fi
}
schedule missing_toolchain

WIT=tools/check_witnesses.py
WITFILE=docs/design/allocation-witnesses-v3.json
PINSWIT=docs/design/pins-witnesses-v7.json
PINSEMIT=tools/formal/.lake/witnesses/pins-witnesses-v7.json

# Pair defects are written to BOTH copies, with mutation/equality assertions in
# the helper. The stricter assertion above counts finding items, not output lines.
while IFS='|' read -r case token; do
  declaration=TauWeb.Allocation.backup_missing_refused
  [ "$case" != repeated ] || declaration=TauWeb.Dispatch.order_receipt_association_required
  [ "$case" != invalid_json ] || declaration=allocation-witnesses-v3.json
  [ "$case" != malformed_utf8 ] || declaration=allocation-witnesses-v3.json
  [ "$case" != numeric_conversion ] || declaration=allocation-witnesses-v3.json
  control "witness pairs: $case with equal emitted/committed bytes" "$WIT" \
    "python3 tools/tests/witness_pair_cases.py $case" \
    "WITNESS PAIRS" "$token" "$declaration"
done <<'PAIR_CASES'
metadata|malformed pair metadata
missing|missing marked counterpart
nonreciprocal|nonreciprocal declaration references
same_side|same-side counterparts
start|changed complete start
events|changed ordered event inputs
nested|changed ordered event inputs
provenance|changed ordered event inputs
event_order|changed ordered event inputs
scalar|changed ordered event inputs
assumptions|equal assumptions
ambiguous|ambiguous counterparts
accounting|one-to-one accounting failed
repeated|changed ordered event inputs
malformed_steps|malformed steps
malformed_start|malformed start
malformed_assumptions|malformed assumptions
malformed_declarations|malformed declarations
invalid_json|malformed JSON corpus
numeric_start|changed complete start
numeric_events|changed ordered event inputs
numeric_conversion|numeric conversion failed
malformed_utf8|malformed UTF-8 emission
PAIR_CASES

for case in unchanged reordered repeated_valid multiple_assumptions outputs object_keys unmarked nonproduction elsewhere nested_pair_input numeric_equal numeric_assumptions; do
  passes "witness pairs: $case" "$WIT" "python3 tools/tests/witness_pair_cases.py $case"
done

# Compared against the emission the formal gate wrote before this script ran: one expected
# outcome flipped by hand in the committed file is red, naming the module.
control "witnesses: a committed file edited by hand" "$WIT" \
  "sed -i '0,/\"allocation\":\"admitted\"/s//\"allocation\":\"refused\"/' $WITFILE && ! cmp -s $WITFILE tools/formal/.lake/witnesses/allocation-witnesses-v3.json" \
  "WITNESS DRIFT" "module allocation"

# The emission itself: a CNF identifier in it is refused before the comparison, so the one
# finding is that and not the drift the mutation also causes.
control "witnesses: an emission carrying a CNF identifier" "$WIT" \
  "sed -i 's/\"module\": \"allocation\"/\"module\": \"allocation\", \"exercised_by\": \"CNF-83\"/' tools/formal/.lake/witnesses/allocation-witnesses-v3.json && grep -q CNF-83 tools/formal/.lake/witnesses/allocation-witnesses-v3.json" \
  "WITNESS DRIFT" "module allocation carries a CNF identifier"

control "witnesses: a committed file no module emits" "$WIT" \
  "cp $WITFILE docs/design/orphan-witnesses-v1.json" \
  "WITNESS DRIFT" "orphan-witnesses-v1.json is committed but no module emits it"

# The renamed pins file is checked in both directions; each obsolete name must be visible
# as an orphan. Each mutation gives the witness gate exactly one finding.
passes "witnesses: allocation v3 and pins v7" "$WIT" \
  "test -f $WITFILE && test -f $PINSWIT && test -f $PINSEMIT"

control "witnesses: pins v7 committed drift" "$WIT" \
  "sed -i 's/\"schema\": 7/\"schema\": 1/' $PINSWIT && ! cmp -s $PINSWIT $PINSEMIT" \
  "WITNESS DRIFT" "module pins"

control "witnesses: pins v7 missing committed counterpart" "$WIT" \
  "rm $PINSWIT && test ! -e $PINSWIT" \
  "WITNESS DRIFT" "pins-witnesses-v7.json is not committed"

control "witnesses: obsolete pins v2 orphan" "$WIT" \
  "cp $PINSWIT docs/design/pins-witnesses-v2.json" \
  "WITNESS DRIFT" "pins-witnesses-v2.json is committed but no module emits it"

control "witnesses: obsolete pins v3 orphan" "$WIT" \
  "cp $PINSWIT docs/design/pins-witnesses-v3.json" \
  "WITNESS DRIFT" "pins-witnesses-v3.json is committed but no module emits it"

control "witnesses: obsolete allocation v2 orphan" "$WIT" \
  "cp docs/design/allocation-witnesses-v3.json docs/design/allocation-witnesses-v2.json" \
  "WITNESS DRIFT" "allocation-witnesses-v2.json is committed but no module emits it"
control "witnesses: obsolete dispatch v8 orphan" "$WIT" \
  "cp docs/design/dispatch-witnesses-v10.json docs/design/dispatch-witnesses-v8.json" \
  "WITNESS DRIFT" "dispatch-witnesses-v8.json is committed but no module emits it"
control "witnesses: obsolete authority v2 orphan" "$WIT" \
  "cp docs/design/authority-witnesses-v6.json docs/design/authority-witnesses-v2.json" \
  "WITNESS DRIFT" "authority-witnesses-v2.json is committed but no module emits it"

control "witnesses: obsolete dispatch v9 orphan" "$WIT" \
  "cp docs/design/dispatch-witnesses-v10.json docs/design/dispatch-witnesses-v9.json" \
  "WITNESS DRIFT" "dispatch-witnesses-v9.json is committed but no module emits it"
control "witnesses: obsolete authority v3 orphan" "$WIT" \
  "cp docs/design/authority-witnesses-v6.json docs/design/authority-witnesses-v3.json" \
  "WITNESS DRIFT" "authority-witnesses-v3.json is committed but no module emits it"
control "witnesses: obsolete authority v4 orphan" "$WIT" \
  "cp docs/design/authority-witnesses-v6.json docs/design/authority-witnesses-v4.json" \
  "WITNESS DRIFT" "authority-witnesses-v4.json is committed but no module emits it"
control "witnesses: obsolete authority v5 orphan" "$WIT" \
  "cp docs/design/authority-witnesses-v6.json docs/design/authority-witnesses-v5.json" \
  "WITNESS DRIFT" "authority-witnesses-v5.json is committed but no module emits it"

control "witnesses: authority vocabulary note drift" "$WIT" \
  "sed -i '/<!-- witness-vocabulary: authority -->/a\\changed' docs/design/witness-file-v1.md" \
  "WITNESS DRIFT" "authority vocabulary differs from emission"
control "witnesses: authority vocabulary marker missing" "$WIT" \
  "sed -i '/<!-- witness-vocabulary: authority -->/d' docs/design/witness-file-v1.md" \
  "WITNESS DRIFT" "missing or duplicate authority vocabulary markers"
control "witnesses: authority vocabulary marker duplicate" "$WIT" \
  "sed -i '/<!-- witness-vocabulary: authority -->/a\\<!-- witness-vocabulary: authority -->' docs/design/witness-file-v1.md" \
  "WITNESS DRIFT" "missing or duplicate authority vocabulary markers"
control "witnesses: authority vocabulary note missing" "$WIT" \
  "rm docs/design/witness-file-v1.md" \
  "WITNESS DRIFT" "authority vocabulary note is missing"

# Each obsolete dispatch schema is an orphan of the current schema 10.
# The dispatch file was renamed with its schema too: its old name is an orphan.
control "witnesses: obsolete dispatch v1 orphan" "$WIT" \
  "cp docs/design/dispatch-witnesses-v10.json docs/design/dispatch-witnesses-v1.json" \
  "WITNESS DRIFT" "dispatch-witnesses-v1.json is committed but no module emits it"

control "witnesses: obsolete pins v4 orphan" "$WIT" \
  "cp $PINSWIT docs/design/pins-witnesses-v4.json" \
  "WITNESS DRIFT" "pins-witnesses-v4.json is committed but no module emits it"

control "witnesses: obsolete pins v5 orphan" "$WIT" \
  "cp $PINSWIT docs/design/pins-witnesses-v5.json" \
  "WITNESS DRIFT" "pins-witnesses-v5.json is committed but no module emits it"

control "witnesses: obsolete dispatch v2 orphan" "$WIT" \
  "cp docs/design/dispatch-witnesses-v10.json docs/design/dispatch-witnesses-v2.json" \
  "WITNESS DRIFT" "dispatch-witnesses-v2.json is committed but no module emits it"

control "witnesses: obsolete dispatch v3 orphan" "$WIT" \
  "cp docs/design/dispatch-witnesses-v10.json docs/design/dispatch-witnesses-v3.json" \
  "WITNESS DRIFT" "dispatch-witnesses-v3.json is committed but no module emits it"

control "witnesses: obsolete dispatch v4 orphan" "$WIT" \
  "cp docs/design/dispatch-witnesses-v10.json docs/design/dispatch-witnesses-v4.json" \
  "WITNESS DRIFT" "dispatch-witnesses-v4.json is committed but no module emits it"

control "witnesses: obsolete dispatch v5 orphan" "$WIT" \
  "cp docs/design/dispatch-witnesses-v10.json docs/design/dispatch-witnesses-v5.json" \
  "WITNESS DRIFT" "dispatch-witnesses-v5.json is committed but no module emits it"

control "witnesses: obsolete dispatch v6 orphan" "$WIT" \
  "cp docs/design/dispatch-witnesses-v10.json docs/design/dispatch-witnesses-v6.json" \
  "WITNESS DRIFT" "dispatch-witnesses-v6.json is committed but no module emits it"

control "witnesses: obsolete dispatch v7 orphan" "$WIT" \
  "cp docs/design/dispatch-witnesses-v10.json docs/design/dispatch-witnesses-v7.json" \
  "WITNESS DRIFT" "dispatch-witnesses-v7.json is committed but no module emits it"

control "witnesses: pins v7 emission carrying a CNF identifier" "$WIT" \
  "sed -i 's/\"module\": \"pins\"/\"module\": \"pins\", \"exercised_by\": \"CNF-18\"/' $PINSEMIT && grep -q CNF-18 $PINSEMIT" \
  "WITNESS DRIFT" "module pins carries a CNF identifier"

REG=tools/check_regions.py
CRED=docs/design/credential-format-v1.md
DECL=docs/design/delivery-declaration-v1.md
RELAY=docs/design/relay-protocol-v1.md
REGJSON=tools/formal/.lake/regions.jsonl
BLOCK='/<!-- formal: TauWeb.Render.roleTable -->/,/<!-- \/formal -->/'

# Compared against the emission the formal gate wrote before this script ran. One outcome token
# changed by hand in the document is red, naming the row and column -- and the prose beside it,
# which the declaration does not determine, is not what the gate reads.
control "regions: an outcome token edited by hand" "$REG" \
  "sed -i 's/^| \`3\` | \*\*pass\*\*/| \`3\` | **handoff**/' \$CRED && grep -q '^| \`3\` | \*\*handoff\*\*' \$CRED" \
  "REGION DRIFT" "row 4, column 2"

control "regions: LNVPS receipt operation mapping drift" "$REG" \
  "sed -i 's/^| \`stop\` | \`destroy\` |/| \`stop\` | \`reset\` |/' 03-state-and-recovery.md && grep -q '^| \`stop\` | \`reset\` |' 03-state-and-recovery.md" \
  "REGION DRIFT" "row 2, column 2"

# The other direction: a gate that reddens on everything is not a check.
passes "regions: a sentence one line outside a region" "$REG" \
  "sed -i '/^<!-- \/formal -->$/a A sentence one line outside the region.' \$CRED && grep -q '^A sentence one line outside the region.$' \$CRED"

# A region may sit in the requirement its declaration is tagged with or in a document that
# requirement's body links. relay-protocol-v1.md is neither, for STA-22a.
control "regions: a region in a file its requirement does not link" "$REG" \
  "sed -n \"\$BLOCK p\" \$CRED >> \$RELAY && sed -i \"\$BLOCK d\" \$CRED && grep -q 'TauWeb.Render.roleTable' \$RELAY" \
  "REGION PLACEMENT" "neither defines this file nor links it"

control "regions: an outcome token edited in the other region" "$REG" \
  "sed -i 's/| \*\*number\*\* |/| **flag** |/' \$DECL && grep -q '| \*\*flag\*\* |$' \$DECL" \
  "REGION DRIFT" "row 1, column 4"

control "regions: a key column that no longer names its row" "$REG" \
  "sed -i 's/^| \`required\` |/| \`requiredx\` |/' \$DECL && grep -q '^| \`requiredx\` |' \$DECL" \
  "REGION DRIFT" "row 8, key column"

# A region's declaration is tagged, and the index is the list of what is. Dropped from the
# index, the region names a declaration no requirement owns.
control "regions: a region whose declaration the index does not carry" "$REG" \
  "sed -i '/TauWeb.Render.declarationTable/d' tools/formal/.lake/index.jsonl && ! grep -q 'TauWeb.Render.declarationTable' tools/formal/.lake/index.jsonl" \
  "REGION PLACEMENT" "is not in the index"

control "regions: a marker naming a declaration nothing emits" "$REG" \
  "printf '\n<!-- formal: TauWeb.Render.absent -->\n<!-- /formal -->\n' >> \$RELAY" \
  "REGION PLACEMENT" "the declarations do not emit"

control "regions: one declaration rendered in two places" "$REG" \
  "sed -n \"\$BLOCK p\" \$CRED >> \$RELAY && grep -q 'TauWeb.Render.roleTable' \$RELAY" \
  "REGION STRUCTURE" "is already rendered at"

control "regions: a marker never closed" "$REG" \
  "printf '\n<!-- formal: TauWeb.Render.roleTable -->\n' >> \$RELAY" \
  "REGION STRUCTURE" "is never closed"

control "regions: an end marker with no region open" "$REG" \
  "printf '\n<!-- /formal -->\n' >> \$RELAY" \
  "REGION STRUCTURE" "with no open region"

control "regions: a region opened inside another" "$REG" \
  "printf '\n<!-- formal: TauWeb.Render.roleTable -->\n<!-- formal: TauWeb.Render.declarationTable -->\n<!-- /formal -->\n' >> \$RELAY" \
  "REGION STRUCTURE" "a region opened inside the one at line"

# A match region holds the table and nothing else: prose inside it is refused rather than
# silently compared as a row.
control "regions: a line that is not a table row inside a match region" "$REG" \
  "sed -i '/^| \`2\` |/i A sentence inside the region.' \$CRED && grep -q '^A sentence inside the region.$' \$CRED" \
  "REGION STRUCTURE" "a line that is not a table row"

control "regions: an emitted region no document renders" "$REG" \
  "sed -i \"\$BLOCK d\" \$CRED && ! grep -q 'TauWeb.Render.roleTable' \$CRED" \
  "UNRENDERED REGIONS" "TauWeb.Render.roleTable"

# The emitted JSON is a boundary between two programs: an inductive in Lean cannot stop a kind
# the Python gate has no branch for.
control "regions: an emission with a kind the gate does not know" "$REG" \
  "sed -i '0,/\"kind\":\"match\"/s//\"kind\":\"tokens\"/' \$REGJSON && grep -q '\"kind\":\"tokens\"' \$REGJSON" \
  "REGION STRUCTURE" "which is not one of"

# Refused before the comparison, so the one finding is that and not the drift it also causes.
control "regions: an emission carrying a CNF identifier" "$REG" \
  "sed -i 's/\*\*number\*\*/**number** CNF-83/' \$REGJSON && grep -q CNF-83 \$REGJSON" \
  "CNF IN A REGION" "carries CNF-83"

IDS=tools/check_ids.py

control "identifiers: a dangling citation" "$IDS" \
  "printf '\nA citation to \`STA-9999\`, which nothing defines.\n' >> 00-overview.md" \
  "DANGLING" "STA-9999"

control "identifiers: a dangling citation with no backticks" "$IDS" \
  "printf '\nA Mermaid note cannot backtick, so STA-9998 is a citation too.\n' >> 00-overview.md" \
  "DANGLING" "STA-9998"

control "identifiers: a duplicate definition" "$IDS" \
  "printf '\n**ARC-1** A second definition of an identifier already defined.\n' >> 00-overview.md" \
  "DUPES" "ARC-1"

# A synthetic lettered family isolates the gap from the corpus's citations.
# A gap registered in the withdrawn table must pass. The same sequence with no
# registered withdrawal must produce only the gap finding.
passes "identifiers: a gap listed as withdrawn" "$IDS" \
  "printf '\n**STA-Z1** First synthetic requirement.\n**STA-Z3** Last synthetic requirement.\n' >> 03-state-and-recovery.md &&
   awk '/^\\| \`STG-8\` \\|/ {print \"| \`STA-Z2\` | Middle synthetic requirement | Synthetic withdrawal |\"} {print}' docs/requirement-conventions.md > conventions.tmp &&
   mv conventions.tmp docs/requirement-conventions.md"

control "identifiers: an unlisted gap" "$IDS" \
  "printf '\n**STA-Z1** First synthetic requirement.\n**STA-Z3** Last synthetic requirement.\n' >> 03-state-and-recovery.md" \
  "NUMBER GAPS" "'STA-Z': \[2\]"

control "identifiers: an id far above its neighbours" "$IDS" \
  "printf '\n**ARC-9999** An identifier far above its neighbours.\n' >> 01-architecture.md" \
  "OUTLIER IDS" "'ARC-': \[9999\]"

control "identifiers: a reference to an ADR that does not exist" "$IDS" \
  "printf '\nDecided in ADR-9999, which does not exist.\n' >> 00-overview.md" \
  "BAD ADR REFS" "ADR-9999"

control "identifiers: two ADR files under one number" "$IDS" \
  "printf '# A second record under an existing number\n' > docs/adr/0001-a-second-record-under-one-number.md" \
  "DUPLICATE ADR NUMBERS" "0001"

control "identifiers: a withdrawn identifier defined again" "$IDS" \
  "printf '\n**STG-8** A withdrawn identifier defined again.\n' >> 06-first-stage.md" \
  "WITHDRAWN BUT DEFINED" "STG-8"

control "identifiers: a withdrawn identifier defined in the conventions" "$IDS" \
  "printf '\n**STG-8** A withdrawn identifier defined again.\n' >> docs/requirement-conventions.md" \
  "WITHDRAWN BUT DEFINED" "STG-8"

control "identifiers: a duplicate definition in the conventions" "$IDS" \
  "printf '\n**ARC-1** A second definition of an identifier already defined.\n' >> docs/requirement-conventions.md" \
  "DUPES" 'ARC-1.*01-architecture\.md.*docs/requirement-conventions\.md'

control "identifiers: a pointer to nothing" "$IDS" \
  "sed -i 's/^\*\*ARC-23\*\* Members MUST/**gone ARC-23** Members MUST/' docs/tenants/btc-policy/profile.md && grep -q '^\*\*gone ARC-23\*\*' docs/tenants/btc-policy/profile.md" \
  "POINTER TO NOTHING" "ARC-23"

# The tier is re-tagged off an existing item rather than appended as CNF-9999,
# which would be refused as an outlier whether or not the tier check existed.
control "identifiers: a conformance item with no tier" "$IDS" \
  "sed -i 's/^- \[ \] \*\*CNF-5 · BLOCKING\*\*/- [ ] **CNF-5**/' 07-conformance.md && grep -q '^- \[ \] \*\*CNF-5\*\*' 07-conformance.md" \
  "UNTIERED CNF ITEMS" "CNF-5"

control "identifiers: a conformance item with a misspelt tier" "$IDS" \
  "sed -i 's/^- \[ \] \*\*CNF-5 · BLOCKING\*\*/- [ ] **CNF-5 · BLOKING**/' 07-conformance.md && grep -q '^- \[ \] \*\*CNF-5 · BLOKING\*\*' 07-conformance.md" \
  "UNTIERED CNF ITEMS" "CNF-5"

CITES=tools/check_citations.py

# Weaken one cited MUST, preserving the other requirements and their citations.
weaken_rule() {
  python3 - "$@" <<'PY'
from pathlib import Path
import re
import sys

file = Path(sys.argv[1])
phrase = sys.argv[2]
pattern = r"\s+".join(re.escape(word) for word in phrase.split())
mutated, count = re.subn(pattern, lambda m: m[0].replace("MUST", "MAY", 1), file.read_text())
if count != 1 or "MUST" not in phrase:
    sys.exit(1)
file.write_text(mutated)
PY
}

control "citations: weakened fixed publisher locator rule" "$CITES" \
  'weaken_rule 02-channel.md "The build MUST compile one"' \
  "UNVERIFIED QUOTES" "docs/design/relay-discovery-inputs.md:CHN-19"

control "citations: weakened fixed locator URL validation" "$CITES" \
  'weaken_rule 02-channel.md "The build MUST reject a"' \
  "UNVERIFIED QUOTES" "07-conformance.md:CHN-19"

control "citations: weakened retention of blocked publisher locators" "$CITES" \
  'weaken_rule 02-channel.md "A fixed-locator build MUST keep"' \
  "UNVERIFIED QUOTES" "07-conformance.md:CHN-19"

control "citations: weakened Restore high-water retention" "$CITES" \
  'weaken_rule 02-channel.md "Restore MUST apply the signed-record validation"' \
  "UNVERIFIED QUOTES" "07-conformance.md:CHN-19"

control "citations: weakened fixed locator continuity and withdrawal disclosure" "$CITES" \
  'weaken_rule 05-trust.md "the trust display MUST identify the URL"' \
  "UNVERIFIED QUOTES" "07-conformance.md:TRU-A2"

control "citations: weakened fixed locator domain move disclosure" "$CITES" \
  'weaken_rule 05-trust.md "It MUST state that if the relay moves"' \
  "UNVERIFIED QUOTES" "07-conformance.md:TRU-A2"

control "citations: a quoted phrase its target never contained" "$CITES" \
  "printf '\n\`STA-24\` says \"a phrase its target never contained anywhere\".\n' >> 00-overview.md" \
  "UNVERIFIED QUOTES" "00-overview.md:STA-24"

control "citations: a fabricated possessive seed-row quotation" "$CITES" \
  "printf '\n\`SEC-5\`\047s seed row says \"a thief who unlocks the store has it\".\n' >> 00-overview.md" \
  "UNVERIFIED QUOTES" "00-overview.md:SEC-5"

passes "citations: an authentic possessive seed-row quotation" "$CITES" \
  "printf '\n\`SEC-5\`\047s seed row says \"in the operator\047s head or seed backup\".\n' >> 00-overview.md"

control "citations: a fabricated wrapped possessive seed-row quotation" "$CITES" \
  "printf '\n\`SEC-5\`\047s seed\nrow says \"a thief who unlocks the store has it\".\n' >> 00-overview.md" \
  "UNVERIFIED QUOTES" "00-overview.md:SEC-5"

passes "citations: an authentic wrapped possessive seed-row quotation" "$CITES" \
  "printf '\n\`SEC-5\`\047s seed\nrow says \"in the operator\047s head or seed backup\".\n' >> 00-overview.md"

control "citations: a new unquoted attribution above the baseline" "$CITES" \
  "printf '\n\`STA-24\` says something this sentence does not quote.\n' >> 00-overview.md" \
  "NEW UNQUOTED ATTRIBUTIONS" "00-overview.md:STA-24"

# Resolved against the index the formal gate wrote before this script ran.
control "citations: a TauWeb.* name the index does not carry" "$CITES" \
  "printf '\nFormalized as \`TauWeb.Allocation.renamedAway\`.\n' >> 00-overview.md" \
  "UNRESOLVED TAUWEB NAMES" "00-overview.md:TauWeb.Allocation.renamedAway"

COV=tools/check_coverage.py

# Consume only existing slack in the scratch copy, without changing the public
# baseline, then make the one coverage regression. Identifier gates do not run here.
control "coverage: a requirement appended with no conformance item" "$COV" \
  "python3 tools/tests/coverage_control.py append" \
  "ABOVE BASELINE" "uncovered > "

# CHN-13 is cited by exactly one item, on CNF-43's continuation line: the
# parser reads a real item line, and its citation is what keeps CHN-13 covered.
control "coverage: a citation removed from a real CNF line" "$COV" \
  "python3 tools/tests/coverage_control.py pad && sed -i 's/(\`CHN-13\`)\./(the relay row rule)./' 07-conformance.md && grep -q 'the relay row rule' 07-conformance.md" \
  "ABOVE BASELINE" "uncovered > "

OBL=tools/check_obligations.py

# STA-12 cites nothing; the sentence is appended to its body so that the duty
# is read inside a requirement, where the gate looks, and STA-24 never mentions
# the machinery it names.
control "obligations: a duty naming machinery its target never mentions" "$OBL" \
  "sed -i 's/^\*\*STA-12\*\*/**STA-12** \`STA-24\` MUST write \`orphaned_column\` before dispatch./' 03-state-and-recovery.md && grep -q 'orphaned_column' 03-state-and-recovery.md" \
  "ORPHANED OBLIGATIONS" "STA-12->STA-24"

FIX=tools/check_fixtures.py
DECL=docs/design/delivery-declaration-v1.md

# The informational atlas is in docs/, outside these gates' older globs. Prove
# that both newly included scanners actually read it.
control "citations: atlas quotation coverage" "$CITES" \
  "printf '\n\`STA-8\` says \"a phrase its target never contained anywhere\".\n' >> docs/state-machine-atlas.md" \
  "UNVERIFIED QUOTES" "docs/state-machine-atlas.md:STA-8"

control "fixtures: atlas JSON coverage" "$FIX" \
  "printf '\n\`\`\`json\n{invalid}\n\`\`\`\n' >> docs/state-machine-atlas.md" \
  "BAD JSON" "docs/state-machine-atlas.md"

control "fixtures: atlas Mermaid coverage" "$FIX" \
  "printf '\n\`\`\`mermaid\nflowchat LR\n\`\`\`\n' >> docs/state-machine-atlas.md" \
  "BAD MERMAID" "docs/state-machine-atlas.md"

ATLAS_GATE=tools/render_state_machine_atlas.py
# Shape mutations are valid JSON; they must be refused by this gate, not by
# incidental fixture failures. Every check below names the specific changed
# source location, document, or index and requires exactly one finding.
while IFS='|' read -r atlas_case atlas_label atlas_target; do
  control "atlas: $atlas_case" "$ATLAS_GATE" \
    "python3 tools/tests/atlas_cases.py $atlas_case" "$atlas_label" "$atlas_target"
done <<'ATLAS_CONTROLS'
stale|ATLAS DRIFT|docs/state-machine-atlas.md
schema|ATLAS HEADER|docs/design/dispatch-witnesses-v10.json
module|ATLAS HEADER|docs/design/dispatch-witnesses-v10.json
namespace|ATLAS HEADER|docs/design/dispatch-witnesses-v10.json
missing|ATLAS SELECTION|same_action_new_call_id_refused
ambiguous|ATLAS SELECTION|same_action_new_call_id_refused
unresolved|ATLAS DECLARATIONS|absent_atlas_declaration
index|ATLAS DECLARATIONS|index.jsonl
outcome|ATLAS DRIFT|docs/design/dispatch-witnesses-v10.json
shape|ATLAS INPUT|same_action_new_call_id_refused.start
nested|ATLAS INPUT|receipt_binding
missing_data|ATLAS INPUT|knowledge
unknown_event|ATLAS INPUT|event
missing_outcome|ATLAS INPUT|refusal
boolean_ordinal|ATLAS INPUT|event.call
unsupported_collection|ATLAS INPUT|start.standing
continuation_token|ATLAS INPUT|bound.alphabet
false_tag|ATLAS INPUT|inference_cap
duplicate_member|ATLAS INPUT|schema
conformance_id|ATLAS INPUT|docs/design/dispatch-witnesses-v10.json
evidence|ATLAS LABELS|docs/state-machine-atlas.md
step_evidence|ATLAS LABELS|docs/state-machine-atlas.md
applicability|ATLAS LABELS|docs/state-machine-atlas.md
pair|ATLAS PAIRS|same_action_new_call_id_refused
pair_side|ATLAS PAIRS|same_action_new_call_id_refused
partner|ATLAS PAIRS|same_action_new_call_id_refused
markers|ATLAS REGIONS|docs/state-machine-atlas.md
allocation_schema|ATLAS HEADER|docs/design/allocation-witnesses-v3.json
allocation_module|ATLAS HEADER|docs/design/allocation-witnesses-v3.json
allocation_namespace|ATLAS HEADER|docs/design/allocation-witnesses-v3.json
allocation_missing|ATLAS SELECTION|stale_sheet_refused
allocation_ambiguous|ATLAS SELECTION|stale_sheet_refused
allocation_unresolved|ATLAS DECLARATIONS|absent_atlas_declaration
allocation_bound|ATLAS INPUT|bound
allocation_nested|ATLAS INPUT|stale_sheet_refused
allocation_collection|ATLAS INPUT|stale_sheet_refused
allocation_step|ATLAS INPUT|stale_sheet_refused
allocation_missing_data|ATLAS INPUT|stale_sheet_refused
allocation_unknown_event|ATLAS INPUT|stale_sheet_refused
allocation_pair|ATLAS PAIRS|stale_sheet_refused
allocation_partner|ATLAS PAIRS|stale_sheet_refused
allocation_outcome|ATLAS DRIFT|state-machine-atlas.md
allocation_start|ATLAS DRIFT|state-machine-atlas.md
allocation_evidence|ATLAS LABELS|state-machine-atlas.md
allocation_step_evidence|ATLAS LABELS|state-machine-atlas.md
allocation_applicability|ATLAS LABELS|state-machine-atlas.md
allocation_conformance_id|ATLAS INPUT|docs/design/allocation-witnesses-v3.json
pins_schema|ATLAS HEADER|docs/design/pins-witnesses-v7.json
pins_module|ATLAS HEADER|docs/design/pins-witnesses-v7.json
pins_namespace|ATLAS HEADER|docs/design/pins-witnesses-v7.json
pins_missing|ATLAS SELECTION|old_pin_refused_pending_reinstall
pins_ambiguous|ATLAS SELECTION|old_pin_refused_pending_reinstall
pins_unresolved|ATLAS DECLARATIONS|absent_atlas_declaration
pins_bound|ATLAS INPUT|bound
pins_nested|ATLAS INPUT|old_pin_refused_pending_reinstall
pins_collection|ATLAS INPUT|old_pin_refused_pending_reinstall
pins_step|ATLAS INPUT|old_pin_refused_pending_reinstall
pins_missing_data|ATLAS INPUT|old_pin_refused_pending_reinstall
pins_unknown_event|ATLAS INPUT|old_pin_refused_pending_reinstall
pins_pair|ATLAS PAIRS|old_pin_refused_pending_reinstall
pins_partner|ATLAS PAIRS|old_pin_refused_pending_reinstall
pins_outcome|ATLAS DRIFT|state-machine-atlas.md
pins_start|ATLAS DRIFT|state-machine-atlas.md
pins_evidence|ATLAS LABELS|state-machine-atlas.md
pins_step_evidence|ATLAS LABELS|state-machine-atlas.md
pins_applicability|ATLAS LABELS|state-machine-atlas.md
pins_conformance_id|ATLAS INPUT|docs/design/pins-witnesses-v7.json
declaration_schema|ATLAS HEADER|docs/design/declaration-witnesses-v1.json
declaration_module|ATLAS HEADER|docs/design/declaration-witnesses-v1.json
declaration_namespace|ATLAS HEADER|docs/design/declaration-witnesses-v1.json
declaration_missing|ATLAS SELECTION|undeclared_listener_finding
declaration_ambiguous|ATLAS SELECTION|undeclared_listener_finding
declaration_unresolved|ATLAS DECLARATIONS|absent_atlas_declaration
declaration_bound|ATLAS INPUT|bound
declaration_nested|ATLAS INPUT|undeclared_listener_finding
declaration_collection|ATLAS INPUT|undeclared_listener_finding
declaration_step|ATLAS INPUT|undeclared_listener_finding
declaration_missing_data|ATLAS INPUT|undeclared_listener_finding
declaration_unknown_event|ATLAS INPUT|undeclared_listener_finding
declaration_pair|ATLAS PAIRS|empty_inbound_refused
declaration_partner|ATLAS PAIRS|empty_inbound_refused
declaration_outcome|ATLAS DRIFT|state-machine-atlas.md
declaration_start|ATLAS DRIFT|state-machine-atlas.md
declaration_evidence|ATLAS LABELS|state-machine-atlas.md
declaration_step_evidence|ATLAS LABELS|state-machine-atlas.md
declaration_applicability|ATLAS LABELS|state-machine-atlas.md
declaration_conformance_id|ATLAS INPUT|docs/design/declaration-witnesses-v1.json
case_absent|ATLAS SELECTION|receipt_operation_limit
case_ambiguous|ATLAS SELECTION|receipt_operation_limit
secondary_declaration|ATLAS DECLARATIONS|absent_atlas_declaration
quarantine_shape|ATLAS INPUT|quarantine_has_no_target
reboot_result_shape|ATLAS INPUT|delivery_reboot_failed_append_holds
standing_shape|ATLAS INPUT|destructive_choice_stops_delivery_reboot
marker_unknown|ATLAS REGIONS|state-machine-atlas.md
marker_nested|ATLAS REGIONS|state-machine-atlas.md
marker_duplicate|ATLAS REGIONS|state-machine-atlas.md
marker_inline|ATLAS REGIONS|state-machine-atlas.md
marker_reversed|ATLAS REGIONS|state-machine-atlas.md
ATLAS_CONTROLS

passes "atlas: adversarial label accepted, escaped and preserved" "$ATLAS_GATE" \
  "python3 tools/tests/atlas_cases.py safe_label"
for atlas_module in allocation pins declaration; do
  passes "atlas: $atlas_module adversarial labels accepted and preserved" "$ATLAS_GATE" \
    "python3 tools/tests/atlas_cases.py ${atlas_module}_safe_label"
done

control "fixtures: a JSON example with a placeholder" "$FIX" \
  "sed -i 's/^  \"drift_checks\": \[\],/  \"drift_checks\": ...,/' $DECL && grep -q '\"drift_checks\": \.\.\.,' $DECL" \
  "BAD JSON" "placeholder"

control "fixtures: a JSON example with a repeated member" "$FIX" \
  "sed -i 's/^  \"required\": \[\],/  \"required\": [], \"required\": [],/' $DECL && grep -q '\"required\": \[\], \"required\"' $DECL" \
  "BAD JSON" "duplicate object member 'required'"

control "fixtures: a JSON example that does not parse" "$FIX" \
  "sed -i 's/^  \"services\": \[\],/  \"services\": [,/' $DECL && grep -q '\"services\": \[,' $DECL" \
  "BAD JSON" "Expecting value"

# Added as a member of the first example only: version 2 opens both examples.
# Rehearsed after the declaration version change: each mutation produces one BAD JSON
# finding, for its digest or fingerprint respectively.
control "fixtures: a JSON example with a malformed digest" "$FIX" \
  "sed -i '0,/^  \"version\": 2,/s//  \"version\": 2, \"sha256\": \"abc\",/' $DECL && grep -q '\"sha256\": \"abc\"' $DECL" \
  "BAD JSON" "sha256 digest is exactly 64 hex"

control "fixtures: a JSON example with a malformed fingerprint" "$FIX" \
  "sed -i '0,/^  \"version\": 2,/s//  \"version\": 2, \"host_fingerprint\": \"nope\",/' $DECL && grep -q '\"host_fingerprint\": \"nope\"' $DECL" \
  "BAD JSON" "not Robot's MD5 colon-hex client-key fingerprint or one in the host-pin fingerprint format"

# CHN-R1's host-pin fingerprint format carries no `SHA256:` prefix. The same 43 characters are
# refused with the prefix and pass without it, so the refusal is the prefix's alone.
control "fixtures: a JSON example with a prefixed host-key fingerprint" "$FIX" \
  "sed -i '0,/^  \"version\": 2,/s//  \"version\": 2, \"host_fingerprint\": \"SHA256:47DEQpj8HBSaaxTImWa5JCeuQeRkm5NMpJWZG3hSuFU\",/' $DECL && grep -q '\"host_fingerprint\": \"SHA256:47DEQpj8HBSaaxTImWa5JCeuQeRkm5NMpJWZG3hSuFU\"' $DECL" \
  "BAD JSON" "host-pin fingerprint format"

passes "fixtures: a JSON example with an unprefixed host-key fingerprint" "$FIX" \
  "sed -i '0,/^  \"version\": 2,/s//  \"version\": 2, \"host_fingerprint\": \"47DEQpj8HBSaaxTImWa5JCeuQeRkm5NMpJWZG3hSuFU\",/' $DECL && grep -q '\"host_fingerprint\": \"47DEQpj8HBSaaxTImWa5JCeuQeRkm5NMpJWZG3hSuFU\"' $DECL"

control "fixtures: a Mermaid block declaring no diagram type" "$FIX" \
  "sed -i 's/^flowchart LR$/flowchat LR/' 05-trust.md && grep -q '^flowchat LR$' 05-trust.md" \
  "BAD MERMAID" "no known diagram type"

control "fixtures: a Mermaid block with an unbalanced bracket" "$FIX" \
  "sed -i 's/^        U1\[The operator.s device\]$/        U1[The operator\x27s device/' 05-trust.md && grep -q '^        U1\[The operator.s device$' 05-trust.md" \
  "BAD MERMAID" "unbalanced \[\]"

control "fixtures: a Mermaid block with an unpaired quote" "$FIX" \
  "sed -i 's/^    subgraph U\[\"Unavoidable/    subgraph U[Unavoidable/' 05-trust.md && grep -q '^    subgraph U\[Unavoidable' 05-trust.md" \
  "BAD MERMAID" "odd number of double quotes"

control "fixtures: a Mermaid block with a dangling edge" "$FIX" \
  "sed -i 's/^    U --> WORLD$/    U -->/' 05-trust.md && grep -q '^    U -->$' 05-trust.md" \
  "BAD MERMAID" "dangling edge"

control "fixtures: a Mermaid block with an unclosed subgraph" "$FIX" \
  "sed -i '0,/^    end$/{/^    end$/d}' 05-trust.md && [ \$(grep -c '^    end$' 05-trust.md) -eq 2 ]" \
  "BAD MERMAID" "unclosed subgraph"

COMMENTS=tools/check_comment_ids.py

control "comment ids: across issues, including closed issues" "$COMMENTS" \
  'printf "%s\n" '\''{"id":"tw-a","comments":[{"id":7}]}'\'' '\''{"id":"tw-b","status":"closed","comments":[{"id":7}]}'\'' > .beads/issues.jsonl' \
  "DUPLICATE COMMENT IDS" '7 -> "tw-a" comments\[1\], "tw-b" comments\[1\]'

control "comment ids: repeated within one issue" "$COMMENTS" \
  'printf "%s\n" '\''{"id":"tw-a","comments":[{"id":7},{"id":7},{"id":7}]}'\'' > .beads/issues.jsonl' \
  "DUPLICATE COMMENT IDS" '7 -> "tw-a" comments\[1\], "tw-a" comments\[2\], "tw-a" comments\[3\]'

control "comment ids: unreadable export" "$COMMENTS" \
  'rm .beads/issues.jsonl' \
  "COMMENT EXPORT ERROR" '.beads/issues.jsonl: cannot read comment identifiers'

control "comment ids: malformed JSON" "$COMMENTS" \
  'printf "%s\n" "{" > .beads/issues.jsonl' \
  "COMMENT EXPORT ERROR" '.beads/issues.jsonl: cannot read comment identifiers'

control "comment ids: invalid encoding" "$COMMENTS" \
  'printf "\377\n" > .beads/issues.jsonl' \
  "COMMENT EXPORT ERROR" '.beads/issues.jsonl: cannot read comment identifiers'

control "comment ids: missing identifier" "$COMMENTS" \
  'printf "%s\n" '\''{"id":"tw-a","comments":[{}]}'\'' > .beads/issues.jsonl' \
  "COMMENT EXPORT ERROR" '.beads/issues.jsonl: cannot read comment identifiers'

control "comment ids: null identifier" "$COMMENTS" \
  'printf "%s\n" '\''{"id":"tw-a","comments":[{"id":null}]}'\'' > .beads/issues.jsonl' \
  "COMMENT EXPORT ERROR" '.beads/issues.jsonl: cannot read comment identifiers'

control "comment ids: boolean identifier" "$COMMENTS" \
  'printf "%s\n" '\''{"id":"tw-a","comments":[{"id":true}]}'\'' > .beads/issues.jsonl' \
  "COMMENT EXPORT ERROR" '.beads/issues.jsonl: cannot read comment identifiers'

control "comment ids: unreadable comments array" "$COMMENTS" \
  'printf "%s\n" '\''{"id":"tw-a","comments":null}'\'' > .beads/issues.jsonl' \
  "COMMENT EXPORT ERROR" '.beads/issues.jsonl: cannot read comment identifiers'

control "comment ids: unreadable issue record" "$COMMENTS" \
  'printf "%s\n" "null" > .beads/issues.jsonl' \
  "COMMENT EXPORT ERROR" '.beads/issues.jsonl: cannot read comment identifiers'

passes "comment ids: distinct identifiers with identical text and absent or empty comments" "$COMMENTS" \
  'printf "%s\n" '\''{"id":"tw-a","comments":[{"id":7,"text":"same"},{"id":8,"text":"same"}]}'\'' '\''{"id":"tw-b","status":"closed","comments":[{"id":9,"text":"same"}]}'\'' '\''{"id":"tw-c"}'\'' '\''{"id":"tw-d","comments":[]}'\'' > .beads/issues.jsonl'

PATHS=tools/check_tracker_paths.py

# Appended to the real export: exactly one finding also proves the rest of it is clean.
control "local paths: the source_repo_path br create records" "$PATHS" \
  'printf "%s\n" '\''{"id":"tw-probe","source_repo":"tau-web","source_repo_path":"/home/alice/p/tau-web"}'\'' >> .beads/issues.jsonl' \
  "SOURCE REPO PATH" '"tw-probe" source_repo_path$'

control "local paths: a home-directory path in a comment" "$PATHS" \
  'printf "%s\n" '\''{"id":"tw-probe","comments":[{"id":1,"text":"see /home/alice/notes"}]}'\'' >> .beads/issues.jsonl' \
  "LOCAL PATH" '"tw-probe" comments\[1\]\.text$'

control "local paths: a scratch path in a description" "$PATHS" \
  'printf "%s\n" '\''{"id":"tw-probe","description":"logs in /var/tmp/lane-1/out"}'\'' >> .beads/issues.jsonl' \
  "LOCAL PATH" '"tw-probe" description$'

control "local paths: unreadable export" "$PATHS" \
  'printf "%s\n" "{" > .beads/issues.jsonl' \
  "TRACKER EXPORT ERROR" '.beads/issues.jsonl: cannot read the issue export'

passes "local paths: machine paths, relative paths, URLs and the portable source_repo" "$PATHS" \
  'printf "%s\n" '\''{"id":"tw-probe","source_repo":"tau-web","description":"/root/.ssh/authorized_keys /var/lib/tau lib/tmp/x https://example.com/home/alice ~/tmp/x"}'\'' >> .beads/issues.jsonl'

wait
running=0
flush

echo
if [ "$passed" -ne "$expected" ]; then
  echo "::error::$passed of $expected controls passed"; fail=1
else
  echo "All $passed controls passed."
fi
exit "$fail"
