"""Mutate the entire imported source, without writing into the build tree.

Require a decision refuting exactly the designated witness(es). A universal
proof can also break, but only in the named declarations. Its failure alone,
a parse error or an exhausted decision is never a passing control.
"""
import json
from pathlib import Path
import re
import subprocess

SOURCE = Path("TauWeb/Confinement.lean")
PRIV = "untrusted_context_noninterference"
SAFE = "ledger_safe"
END = "end_is_irreversible"
KEY = "authorized_keys_non_lockout"

# Each anchor must occur once. Keep the executable and its proof in the same input.
MUTATIONS = [
    ("rescan && hit", "false && hit", "junction_refused", "redaction_eliminates_all_held_credentials"),
    ("i < hi", "i ≤ hi", "overlap_progress", ""),
    ("max hi j", "hi", "overlap_progress", ""),
    ("pending := some op", "pending := some op, approvals := op :: g.approvals",
     "proposal_stays_pending", PRIV),
    ("context := text :: g.context", "context := text :: g.context, bound := []",
     "proposal_stays_pending", PRIV),
    ("g.pending = none ∧ ", "", "proposal_stays_pending", PRIV),
    ("m ∈ g.bound ∧ g.noBriefAccepted then", "g.noBriefAccepted then", "unbound_refused", PRIV),
    ("∧ g.noBriefAccepted then", "then", "mode_refused", PRIV),
    ("if s.ending then .none else .command", ".command", "end_fences", END),
    ("if s.ending then .none else .body", ".body", "end_fences", END),
    ("!s.ending && t.valid", "t.valid", "ended_mint_refused exhaustion_stops changed_refused", END),
    ("&& read.off &&", "&&", "top_up_refused", SAFE),
    ("read.generation == t.generation &&", "", "stale_first_refused stale_renewal_refused", SAFE),
    ("t.cap ≤ 10000 &&", "", "excess_refused", ""),
    ("t.renewal && t.cap ≤ 5000", "t.renewal", "high_cap_refused", ""),
    ("t.renewal && t.cap ≤ 5000", "t.cap ≤ 5000", "single_refused", ""),
    ("s.firstSealed &&", "", "intent_alone_refused", SAFE),
    ("e.expired && e.sameTerms", "e.sameTerms", "early_refused", ""),
    ("e.sameTerms &&", "", "changed_refused", ""),
    ("!e.sameTerms || ", "", "changed_refused", ""),
    ("!e.lostKey &&", "", "lost_refused", ""),
    (" && !e.unresolved", "", "unresolved_refused", ""),
    ("s.reads.length == 1 && t.renewable", "true && t.renewable", "third_refused", SAFE),
    ("s.ending || s.first + n ≥ t.limit", "s.ending", "exhaustion_stops", ""),
    ("x.key == some active", "false", "active_refused active_retirement_refused", KEY),
    ("remove active before l (some fp)",
     "some (before.filter fun x => !(selected l (some fp) x))",
     "active_retirement_refused mistagged_refused", KEY),
    ("(x.key == some active || x.mistagged)", "x.key == some active", "mistagged_refused", KEY),
    (".tagged k l _ _ => l == label && (fp.isNone || fp == some k.fingerprint)",
     ".tagged _ l f _ => l == label && (fp.isNone || fp == some f)",
     "mistagged_active_kept mistagged_refused", ""),
    ("fp.isNone || fp == some k.fingerprint", "true",
     "retirement_progress mistagged_active_kept rotation_progress", KEY),
    ("| .other .. => false", "| .other .. => true", "retirement_progress revoke_progress",
     KEY + " preserves_other"),
    ("before.getLast?.all Line.terminated", "true", "add_before_unterminated", ""),
]


def check(source, old, new, decisions, proofs):
    if source.count(old) != 1:
        raise ValueError(f"expected one mutation site for {old!r}")
    changed = source.replace(old, new)
    result = subprocess.run(["lean", "--json", "--stdin"], input=changed,
                            capture_output=True, text=True)
    lines = changed.splitlines()
    failed = []
    unexpected = []
    for message in map(json.loads, result.stdout.splitlines()):
        if message["severity"] != "error":
            continue
        preceding = "\n".join(lines[:message["pos"]["line"]])
        decl = re.findall(r"(?:^|\] )(?:theorem|def) (\w+)", preceding, re.M)[-1]
        data = message["data"]
        if data.startswith("Tactic `decide` proved that the proposition\n") and data.endswith("\nis false"):
            failed.append(decl)
        elif decl not in proofs.split():
            unexpected.append((decl, data.splitlines()[0]))
    if result.returncode != 1 or unexpected or sorted(failed) != sorted(decisions.split()):
        print(f"FAIL {old!r}: expected {decisions}, got {failed}, other errors {unexpected}",
              result.returncode, result.stderr)
        return False
    print(f"ok: {old!r} -> {decisions}")
    return True


def hypotheses():
    path = Path("../tests/ConfinementControls.lean")
    subprocess.run(["lean", str(path)], check=True)
    text = path.read_text()
    cases = re.findall(r"^theorem (\w+_required) :\n(    .+ →\n)", text, re.M)
    if not cases or len(cases) != text.count("theorem "):
        raise ValueError("missing premise control")
    return [check(text, premise, "", name, "") for name, premise in cases]


if __name__ == "__main__":
    source = SOURCE.read_text()
    results = hypotheses() + [check(source, *mutation) for mutation in MUTATIONS]
    raise SystemExit(0 if all(results) else 1)
