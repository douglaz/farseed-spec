import Lean
import TauWeb
/-! `lake exe witnesses DIR` — the witness files (ADR-0032, "How the implementation is
compared"), one JSON file per module under `DIR`; `tools/check_witnesses.py` holds the
committed copy under `docs/design/` equal to it. The schema is `docs/design/witness-file-v1.md`.

Every trace is run through the module's own `step`, and each step's outcome is read off the
world the step returned; the file's bound is the module's `bound` declaration, rendered. The
emitter refuses a module whose tagged witnesses it did not reach: a witness is a tagged theorem
in the module's namespace whose statement binds no variable — a decided proposition about a
concrete trace — and every one must be named by a trace here, every name here must be one, and
every other declaration the file names must be tagged. No hand-kept list survives a renamed
theorem either way.

ponytail: the tie between a trace and its theorem is by name, and the events they share are
the module's named `*Events` definitions; a trace-level tie (evaluating the constant the
theorem's statement names) when a witness is ever found to have drifted from its theorem. -/

open Lean

namespace TauWeb.Witnesses

open TauWeb.Allocation

/-! ## Allocation, in `STA-22b`'s vocabulary -/

def familyName : Family → String
  | .machine => "machines"
  | .pass => "passes"
  | .handoff => "handoffs"

def statusName : Status → String
  | .reserved => "reserved"
  | .created => "created"
  | .failed => "failed"
  | .destroyed => "destroyed"

/-- `seed` is the ordinal of the seed in the trace — 0 the initial one, each Replace the next —
never a seed identifier or key material. -/
def identityFields (i : Identity) : List (String × Json) :=
  [("seed", toJson i.epoch), ("derivation_version", toJson i.version),
   ("family", toJson (familyName i.family)), ("index", toJson i.index)]

def completionName : Completion → String
  | .fullReentry => "full_reentry"
  | .skipped => "skipped"

/-- The projection of harness knowledge: the journal as `STA-22b` names its parts, entries
oldest first. Nothing of the companion's `World` beyond the journal. -/
def journalJson (j : Journal) : Json :=
  Json.mkObj [
    ("seed", toJson j.epoch), ("derivation_version", toJson j.version),
    ("next_unused", Json.mkObj [("machines", toJson j.next.machine),
                                ("passes", toJson j.next.pass),
                                ("handoffs", toJson j.next.handoff)]),
    ("entries", Json.arr (j.entries.reverse.map fun e =>
      Json.mkObj (identityFields e.id ++ [("status", toJson (statusName e.status))])).toArray),
    ("sequence", toJson j.sequence),
    ("create_intents", toJson (j.createIntents.reverse.map fun i => Json.mkObj (identityFields i))),
    ("failures", toJson (j.failures.reverse.map fun (i, n) => Json.mkObj [
      ("identity", Json.mkObj (identityFields i)), ("checked_sequence", toJson n)])),
    ("mappings", toJson (j.mappings.map fun m => Json.mkObj [
      ("identity", Json.mkObj (identityFields m.allocation)), ("entry", toJson m.entry),
      ("predecessor", m.predecessor.map (fun i => Json.mkObj (identityFields i)) |>.getD Json.null),
      ("machine", toJson m.machine)])),
    ("restored_from_import", toJson j.restored),
    ("seed_backup", match j.ceremony with
      | none => Json.str "none"
      | some c => Json.str (completionName c)) ]

def observed (kind : String) (i : Identity) : Json :=
  Json.mkObj [("kind", kind), ("provenance", "adapter observation"),
              ("identity", Json.mkObj (identityFields i))]

def eventJson : Event → Json
  | .ceremony c appended => Json.mkObj [("kind", "seed_backup"), ("provenance", "operator act"),
      ("completion", completionName c), ("append", Json.mkObj [
        ("provenance", "storage outcome of an append"), ("durable", toJson appended)])]
  | .allocate f => Json.mkObj [("kind", "allocate"), ("provenance", "model request"),
                               ("family", toJson (familyName f))]
  | .created i => observed "created" i
  | .failed i n ok => Json.mkObj [("kind", "failed"), ("provenance", "local writer decision"),
      ("identity", Json.mkObj (identityFields i)), ("checked_sequence", toJson n),
      ("append", Json.mkObj [("provenance", "storage outcome of an append"), ("durable", toJson ok)])]
  | .beginCreate i => Json.mkObj [("kind", "begin_create"), ("provenance", "model request"),
      ("identity", Json.mkObj (identityFields i))]
  | .createIntent i ok => Json.mkObj [("kind", "create_intent"), ("provenance", "local writer decision"),
      ("identity", Json.mkObj (identityFields i)), ("appended", toJson ok)]
  | .sendCreate i ok => Json.mkObj [("kind", "send_create"), ("provenance", "model request"),
      ("identity", Json.mkObj (identityFields i)), ("appended", toJson ok)]
  | .inconclusive reason => Json.mkObj [("kind", "inconclusive"), ("provenance", if reason == 3 then "disposition" else "adapter observation"),
      ("reason", toJson reason)]
  | .replay => Json.mkObj [("kind", "replay"), ("provenance", "replay")]
  | .destroy i => observed "destroyed" i
  | .exportSheet => Json.mkObj [("kind", "export_sheet"), ("provenance", "operator act")]
  | .restore => Json.mkObj [("kind", "restore"), ("provenance", "import or restore")]
  | .replace => Json.mkObj [("kind", "replace"), ("provenance", "operator act")]

/-- One step: the event, whether an allocation was admitted and at which identity — read off
what the step issued — and the journal after. -/
def stepJson (p : Params) (w : World) (e : Event) : Json × World :=
  let w' := step p w e
  let outcome := match e, w'.issued with
    | .allocate _, i :: rest =>
      if rest == w.issued then
        [("allocation", "admitted"), ("identity", Json.mkObj (identityFields i))]
      else [("allocation", "refused")]
    | .allocate _, [] => [("allocation", "refused")]
    | .ceremony _ appended, _ => [("recorded", toJson appended)]
    | .failed _ _ _, _ => [("terminalized", toJson (w'.journal.failures != w.journal.failures))]
    | .sendCreate _ _, _ => [("sent", toJson (w'.sent != w.sent)),
        ("pending", toJson (w'.pending.map fun i => Json.mkObj (identityFields i)))]
    | .beginCreate _, _ | .replay, _ =>
        [("pending", toJson (w'.pending.map fun i => Json.mkObj (identityFields i)))]
    | _, _ => []
  (Json.mkObj ([("event", eventJson e)] ++ outcome ++ [("journal", journalJson w'.journal)]), w')

inductive Side
  | refused
  | admitted

def Side.name : Side → String
  | .refused => "refused"
  | .admitted => "admitted"

/-- One trace of the file's shape: its declarations, the module's assumptions, the pair if any,
the start and the steps. -/
def traceJson (decls : List String) (assumptions : Json) (pair : Option (Side × String))
    (start : Json) (steps : Array Json) : Json :=
  Json.mkObj <|
    [("declarations", toJson decls), ("assumptions", assumptions)] ++
    (match pair with
     | some (side, other) => [("pair", Json.mkObj [("side", side.name), ("with", other)])]
     | none => []) ++
    [("start", start), ("steps", Json.arr steps)]

structure Trace where
  decls : List String
  events : List Event
  params : Params := current
  start : World := init
  /-- A refused-and-admitted pair: this side, and the declaration of the other. -/
  pair : Option (Side × String) := none

def Trace.json (t : Trace) : Json :=
  let steps := (t.events.foldl
    (fun (acc, w) e => let (j, w') := stepJson t.params w e; (acc.push j, w'))
    (#[], t.start)).1
  traceJson t.decls (Json.mkObj [("restoredAllocatesNone", toJson t.params.restoredAllocatesNone),
    ("backupRecorded", toJson t.params.backupRecorded),
    ("unsentFailure", toJson t.params.unsentFailure), ("failureDurable", toJson t.params.failureDurable),
    ("senderFence", toJson t.params.senderFence)])
    t.pair (journalJson t.start.journal) steps

def noGuard : Params := { current with restoredAllocatesNone := false }

def allocationWitnesses : List Trace := [
  { decls := ["TauWeb.Allocation.backup_missing_refused"], events := backupMissingEvents,
    pair := some (.refused, "TauWeb.Allocation.backup_missing_admitted") },
  { decls := ["TauWeb.Allocation.backup_missing_admitted"], events := backupMissingEvents,
    params := { current with backupRecorded := false },
    pair := some (.admitted, "TauWeb.Allocation.backup_missing_refused") },
  { decls := ["TauWeb.Allocation.stale_sheet_refused"], events := staleSheetEvents,
    pair := some (.refused, "TauWeb.Allocation.stale_sheet_admitted") },
  { decls := ["TauWeb.Allocation.stale_sheet_admitted"], events := staleSheetEvents,
    params := noGuard, pair := some (.admitted, "TauWeb.Allocation.stale_sheet_refused") },
  { decls := ["TauWeb.Allocation.replace_allocates_again"], events := replaceAgainEvents },
  { decls := ["TauWeb.Allocation.failed_create_keeps_index"], events := failedCreateEvents },
  { decls := ["TauWeb.Allocation.successful_trace"], events := successfulEvents },
  { decls := ["TauWeb.Allocation.exhaustion_refuses"], events := exhaustionEvents,
    start := exhaustionStart },
  { decls := ["TauWeb.Allocation.unsent_failure_durable"], events := failureEvents },
  { decls := ["TauWeb.Allocation.possibly_sent_failure_refused"], events := possiblySentEvents 0,
    pair := some (.refused, "TauWeb.Allocation.possibly_sent_failure_admitted") },
  { decls := ["TauWeb.Allocation.possibly_sent_failure_admitted"], events := possiblySentEvents 0,
    params := { current with unsentFailure := false }, pair := some (.admitted, "TauWeb.Allocation.possibly_sent_failure_refused") },
  { decls := ["TauWeb.Allocation.failure_append_refused"], events := failedAppendEvents,
    pair := some (.refused, "TauWeb.Allocation.failure_append_admitted") },
  { decls := ["TauWeb.Allocation.failure_append_admitted"], events := failedAppendEvents,
    params := { current with failureDurable := false }, pair := some (.admitted, "TauWeb.Allocation.failure_append_refused") },
  { decls := ["TauWeb.Allocation.terminal_sender_refused"], events := fencedSenderEvents,
    pair := some (.refused, "TauWeb.Allocation.terminal_sender_admitted") },
  { decls := ["TauWeb.Allocation.terminal_sender_admitted"], events := fencedSenderEvents,
    params := { current with senderFence := false }, pair := some (.admitted, "TauWeb.Allocation.terminal_sender_refused") },
  { decls := ["TauWeb.Allocation.terminal_intent_refused"], events := terminalIntentEvents,
    pair := some (.refused, "TauWeb.Allocation.terminal_intent_admitted") },
  { decls := ["TauWeb.Allocation.terminal_intent_admitted"], events := terminalIntentEvents,
    params := { current with senderFence := false }, pair := some (.admitted, "TauWeb.Allocation.terminal_intent_refused") },
  { decls := ["TauWeb.Allocation.replay_sender_no_resend"], events := replaySenderEvents,
    params := { current with senderFence := true } },
  { decls := ["TauWeb.Allocation.failed_append_sender_progress"], events := failedAppendSenderEvents,
    params := { current with failureDurable := true } },
  { decls := ["TauWeb.Allocation.held_reservation_stays"], events := heldReservationEvents },
  { decls := ["TauWeb.Allocation.imported_failure_refused"], events := staleProofEvents,
    params := { current with unsentFailure := true }, pair := some (.refused, "TauWeb.Allocation.imported_failure_admitted") },
  { decls := ["TauWeb.Allocation.imported_failure_admitted"], events := staleProofEvents,
    params := { current with unsentFailure := false }, pair := some (.admitted, "TauWeb.Allocation.imported_failure_refused") },
  { decls := ["TauWeb.Allocation.stale_sequence_refused"], events := staleSequenceEvents,
    params := { current with unsentFailure := true }, pair := some (.refused, "TauWeb.Allocation.stale_sequence_admitted") },
  { decls := ["TauWeb.Allocation.stale_sequence_admitted"], events := staleSequenceEvents,
    params := { current with unsentFailure := false }, pair := some (.admitted, "TauWeb.Allocation.stale_sequence_refused") },
  { decls := ["TauWeb.Allocation.old_epoch_failure_refused"], events := oldEpochFailureEvents, params := { current with unsentFailure := true }, pair := some (.refused, "TauWeb.Allocation.old_epoch_failure_admitted") },
  { decls := ["TauWeb.Allocation.old_epoch_failure_admitted"], events := oldEpochFailureEvents, params := { current with unsentFailure := false }, pair := some (.admitted, "TauWeb.Allocation.old_epoch_failure_refused") },
  { decls := ["TauWeb.Allocation.restored_create_refused"], events := restoredCreateEvents,
    params := { current with senderFence := true }, pair := some (.refused, "TauWeb.Allocation.restored_create_admitted") },
  { decls := ["TauWeb.Allocation.restored_create_admitted"], events := restoredCreateEvents,
    params := { current with senderFence := false }, pair := some (.admitted, "TauWeb.Allocation.restored_create_refused") },
  { decls := ["TauWeb.Allocation.old_epoch_create_refused"], events := oldEpochCreateEvents,
    params := { current with senderFence := true }, pair := some (.refused, "TauWeb.Allocation.old_epoch_create_admitted") },
  { decls := ["TauWeb.Allocation.old_epoch_create_admitted"], events := oldEpochCreateEvents,
    params := { current with senderFence := false }, pair := some (.admitted, "TauWeb.Allocation.old_epoch_create_refused") },
  { decls := ["TauWeb.Allocation.restored_intent_refused"], events := restoredIntentEvents,
    params := { current with senderFence := true }, pair := some (.refused, "TauWeb.Allocation.restored_intent_admitted") },
  { decls := ["TauWeb.Allocation.restored_intent_admitted"], events := restoredIntentEvents,
    params := { current with senderFence := false }, pair := some (.admitted, "TauWeb.Allocation.restored_intent_refused") },
  { decls := ["TauWeb.Allocation.old_epoch_intent_refused"], events := oldEpochIntentEvents,
    params := { current with senderFence := true }, pair := some (.refused, "TauWeb.Allocation.old_epoch_intent_admitted") },
  { decls := ["TauWeb.Allocation.old_epoch_intent_admitted"], events := oldEpochIntentEvents,
    params := { current with senderFence := false }, pair := some (.admitted, "TauWeb.Allocation.old_epoch_intent_refused") },
  { decls := ["TauWeb.Allocation.nonreserved_failure_refused"], events := nonreservedFailureEvents, params := { current with unsentFailure := true }, pair := some (.refused, "TauWeb.Allocation.nonreserved_failure_admitted") },
  { decls := ["TauWeb.Allocation.nonreserved_failure_admitted"], events := nonreservedFailureEvents, params := { current with unsentFailure := false }, pair := some (.admitted, "TauWeb.Allocation.nonreserved_failure_refused") },
  { decls := ["TauWeb.Allocation.failure_retains_lineage"], events := lineageEvents, start := lineageStart } ] ++
  [0, 1, 2, 3].map fun reason =>
    { decls := ["TauWeb.Allocation.inconclusive_never_proves_unsent"], events := possiblySentEvents reason,
      params := { current with unsentFailure := true } }

def allocationEnumeration : List Trace :=
  (tracesUpTo bound).map fun es => { decls := ["TauWeb.Allocation.bounded_nodup"], events := es }

/-- One module's file: its text, the witnesses its traces name, and the other declarations the
file names — the bound's, each pair's other side — which must be tagged. -/
structure Module where
  name : String
  ns : Name
  text : String
  named : List String
  refs : List String

/-- The schema version of each emitted module. Allocation, pins and dispatch changed shape. -/
def schemaVersion (name : String) : Nat :=
  if name == "confinement" then 2 else
  if name == "authority" then 6 else if name == "allocation" then 3 else if name == "pins" then 7 else if name == "dispatch" then 10 else 1

/-- The header pretty, one trace per line: a diff names the trace that moved. -/
def fileText (name : String) (ns : Name) (bound : Json) (witnesses enumeration : List Json) :
    String :=
  let lines (ts : List Json) := String.intercalate ",\n" (ts.map fun t => "    " ++ t.compress)
  "{" ++ s!"\n  \"schema\": {schemaVersion name},\n" ++
  s!"  \"module\": \"{name}\",\n  \"namespace\": \"{ns}\",\n  \"bound\": {bound.compress},\n" ++
  s!"  \"witnesses\": [\n{lines witnesses}\n  ],\n" ++
  s!"  \"enumeration\": [\n{lines enumeration}\n  ]\n}\n"

def allocationModule : Module :=
  let boundDecl := "TauWeb.Allocation.bound"
  let bound := Json.mkObj [("declaration", boundDecl), ("events", toJson bound),
                           ("alphabet", Json.arr (alphabet.map eventJson).toArray)]
  let traces := allocationWitnesses ++ allocationEnumeration
  { name := "allocation", ns := `TauWeb.Allocation,
    text := fileText "allocation" `TauWeb.Allocation bound (allocationWitnesses.map (·.json))
      (allocationEnumeration.map (·.json)),
    named := traces.flatMap (·.decls),
    refs := boundDecl :: traces.filterMap fun t => t.pair.map (·.2) }

/-! ## Declaration, in `delivery-declaration-v1.md`'s vocabulary -/

namespace Declaration

open TauWeb.Declaration hiding Event Params current init

def verdictName : Verdict → String
  | .refused => "refused"
  | .blocked => "blocked"
  | .finding => "finding"
  | .pass => "pass"

def valueJson : Value → Json
  | .number n => toJson n
  | .flag b => toJson b
  | .list xs => toJson xs

/-- A field's presence as the document writes it: the value, or the marker; `missing` is the
member absent, so that a reader meets it as absent and not as `unspecified`. `"none"` for
`default_credentials` is the empty list, written as the table does. -/
def presenceJson (f : Field) : Presence Value → Option Json
  | .missing => none
  | .unspecified => some "unspecified"
  | .specified (.list []) => some (if f = .defaultCredentials then "none" else Json.arr #[])
  | .specified v => some (valueJson v)

/-- Keyed by the table's names. -/
def declarationJson (d : TauWeb.Declaration.Declaration) : Json :=
  Json.mkObj (fields.filterMap fun f => (presenceJson f (d f)).map ((row f).name, ·))

def machineJson (m : Machine) : Json :=
  Json.mkObj [("multi_tenant", toJson m.multiTenant),
              ("observed", Json.mkObj (fields.map fun f => ((row f).name, toJson (m.observed f))))]

/-- The projection of harness knowledge: each field's verdict as recorded, and whether
delivery was reached. -/
def recordJson (r : Record) : Json :=
  Json.mkObj [("verdicts", Json.mkObj (fields.filterMap fun f =>
                (r.verdict f).map fun v => ((row f).name, toJson (verdictName v)))),
              ("delivered", toJson r.delivered)]

def eventJson : TauWeb.Declaration.Event → Json
  | .check f => Json.mkObj [("kind", "check"), ("provenance", "adapter observation"),
                            ("field", toJson (row f).name)]
  | .deliver => Json.mkObj [("kind", "deliver"), ("provenance", "model request")]

/-- One step: the event, the verdict a check recorded or whether delivery was reached, and the
record after. -/
def stepJson (p : TauWeb.Declaration.Params) (m : Machine) (d : TauWeb.Declaration.Declaration)
    (r : Record) (e : TauWeb.Declaration.Event) : Json × Record :=
  let r' := TauWeb.Declaration.step p m d r e
  let outcome := match e with
    | .check f => [("verdict", toJson ((r'.verdict f).map verdictName))]
    | .deliver => [("delivered", toJson r'.delivered)]
  (Json.mkObj ([("event", eventJson e)] ++ outcome ++ [("record", recordJson r')]), r')

structure Trace where
  decls : List String
  declaration : TauWeb.Declaration.Declaration
  machine : Machine
  params : TauWeb.Declaration.Params := TauWeb.Declaration.current
  pair : Option (Side × String) := none

def Trace.json (t : Trace) : Json :=
  let steps := (walk.foldl
    (fun (acc, r) e => let (j, r') := stepJson t.params t.machine t.declaration r e; (acc.push j, r'))
    (#[], TauWeb.Declaration.init)).1
  traceJson t.decls (Json.mkObj [("emptyMeansPerField", toJson t.params.emptyMeansPerField)]) t.pair
    (Json.mkObj [("declaration", declarationJson t.declaration), ("machine", machineJson t.machine),
                 ("record", recordJson TauWeb.Declaration.init)])
    steps

def noRule : TauWeb.Declaration.Params := { TauWeb.Declaration.current with emptyMeansPerField := false }

def witnesses : List Trace := [
  { decls := ["TauWeb.Declaration.adhoc_delivered"], declaration := adhoc, machine := machine22 },
  { decls := ["TauWeb.Declaration.empty_inbound_refused"], declaration := emptyInbound,
    machine := machine22, pair := some (.refused, "TauWeb.Declaration.empty_inbound_admitted") },
  { decls := ["TauWeb.Declaration.empty_inbound_admitted"], declaration := emptyInbound,
    machine := machine22, params := noRule,
    pair := some (.admitted, "TauWeb.Declaration.empty_inbound_refused") },
  { decls := ["TauWeb.Declaration.undeclared_listener_finding"], declaration := adhoc,
    machine := machine22and80 },
  { decls := ["TauWeb.Declaration.empty_outbound_not_finding"], declaration := adhoc,
    machine := machineRestricted },
  { decls := ["TauWeb.Declaration.template_blocked"], declaration := template,
    machine := machineWithService },
  { decls := ["TauWeb.Declaration.absent_field_refused"], declaration := absentDriftChecks,
    machine := machine22 },
  { decls := ["TauWeb.Declaration.spendable_declared_refused"], declaration := spendableTrue,
    machine := machineMultiTenant } ]

def enumeration : List Trace :=
  cases.map fun c => { decls := ["TauWeb.Declaration.bounded"],
                       declaration := c.declaration, machine := c.machine }

def module : Module :=
  let boundDecl := "TauWeb.Declaration.bound"
  let bound := Json.mkObj [("declaration", boundDecl),
    ("base", Json.mkObj [("declaration", declarationJson bound.declaration),
                         ("machine", machineJson bound.machine)]),
    ("presences", Json.mkObj (fields.map fun f => ((row f).name,
      Json.arr ((bound.presences f).map fun v => (presenceJson f v).getD "missing").toArray))),
    ("observations", toJson bound.observations), ("tenancies", toJson bound.tenancies)]
  let traces := witnesses ++ enumeration
  { name := "declaration", ns := `TauWeb.Declaration,
    text := fileText "declaration" `TauWeb.Declaration bound (witnesses.map (·.json))
      (enumeration.map (·.json)),
    named := traces.flatMap (·.decls),
    refs := boundDecl :: traces.filterMap fun t => t.pair.map (·.2) }

end Declaration

/-! ## Relay admission, in `relay-protocol-v1.md`'s vocabulary -/

namespace Relay

-- The clashing names of TauWeb.Allocation, opened above, are qualified here on purpose.
open TauWeb.Relay hiding Family Event Params current step run bound alphabet tracesOf tracesUpTo

def phaseName : Phase → String
  | .opened => "opened"
  | .authAccepted => "auth_accepted"
  | .okSent => "ok_sent"
  | .closed => "closed"

def reasonName : Reason → String
  | .auth => "auth"
  | .pass => "pass"
  | .destination => "destination"
  | .address => "address"
  | .pace => "pace"
  | .dial => "dial"

def familyName : TauWeb.Relay.Family → String
  | .v4 => "v4"
  | .v6 => "v6"
  | .v4mapped => "v4_mapped"

/-- An address is its family and its opaque value, never wire bytes. -/
def addrJson (a : Addr) : Json :=
  Json.mkObj [("family", Json.str (familyName a.family)), ("value", toJson a.value)]

def hostJson : Host → Json
  | .dns n => Json.mkObj [("name", toJson n)]
  | .numeric a => Json.mkObj [("address", addrJson a)]

def destinationJson (d : Destination) : Json :=
  Json.mkObj [("host", hostJson d.host), ("port", toJson d.port)]

/-- The projection of harness knowledge: the connection as `relay-protocol-v1.md` names it — the
phase, whether the AUTH was accepted and whether OK went out, the addresses the dialer was
handed, the application bytes forwarded, and the refusal reason. Nothing of the companion's
`Connection` beyond it, and never a challenge, a signature or an address the relay did not dial. -/
def connectionJson (s : Connection) : Json :=
  Json.mkObj [
    ("phase", Json.str (phaseName s.phase)),
    ("auth_accepted", toJson s.accepted),
    ("ok_sent", toJson s.okSent),
    ("dialed", Json.arr (s.dialed.reverse.map addrJson).toArray),
    ("forwarded", toJson s.forwarded),
    ("refused", match s.refused with | some r => Json.str (reasonName r) | none => Json.null) ]

/-- The AUTH as the checks read it. Its provenance is `replay` exactly when the frame answers a
challenge that is not this connection's, and `operator act` otherwise, since the browser signs
with the operator's relay key. The challenge itself is not carried: what is compared is whether
the frame answered this connection's. -/
def authJson (s : Connection) (a : Auth) : Json :=
  Json.mkObj [
    ("kind", "auth"),
    ("provenance", Json.str (if a.challenge == s.challenge then "operator act" else "replay")),
    ("destination", destinationJson a.destinationTag),
    ("key", toJson a.key),
    ("event_kind", toJson a.kind),
    ("relay_tag", toJson a.relayTag),
    ("within_skew", toJson a.fresh),
    ("signature_verifies", toJson a.signature),
    ("answers_challenge", toJson (a.challenge == s.challenge)) ]

def eventJson (s : Connection) : TauWeb.Relay.Event → Json
  | .auth a => authJson s a
  | .dial up => Json.mkObj [("kind", "dial"), ("provenance", "adapter observation"),
                            ("connected", toJson up)]
  | .appFrame => Json.mkObj [("kind", "app_frame"), ("provenance", "operator act")]

/-- One step: the event, what the connection did with it, and the projection after. -/
def stepJson (p : TauWeb.Relay.Params) (r : TauWeb.Relay.Relay) (s : Connection)
    (e : TauWeb.Relay.Event) : Json × Connection :=
  let s' := TauWeb.Relay.step p r s e
  let outcome := match e with
    | .auth _ =>
      [("auth", Json.str (if s.phase != .opened then "ignored"
                          else if s'.accepted then "accepted" else "refused"))]
    | .dial _ =>
      [("dial", Json.str (if s.dialed.length < s'.dialed.length then "dialed" else "refused"))]
    | .appFrame => [("forwarded", toJson (decide (s.forwarded < s'.forwarded)))]
  (Json.mkObj ([("event", eventJson s e)] ++ outcome ++ [("connection", connectionJson s')]), s')

structure Trace where
  decls : List String
  events : List TauWeb.Relay.Event
  start : Connection
  relay : TauWeb.Relay.Relay := publisherRelay
  params : TauWeb.Relay.Params := TauWeb.Relay.current
  /-- A refused-and-admitted pair: this side, and the declaration of the other. -/
  pair : Option (Side × String) := none

/-- The pass the operator's key holds, as the checks read it: whether it is live, and one entry
per recorded host with whether pacing admits a dial to it now. An AUTH under another key finds
none. -/
def passJson (r : TauWeb.Relay.Relay) : Json :=
  match r.pass operatorKey with
  | none => Json.null
  | some p => Json.mkObj [
      ("live", toJson p.live),
      ("recorded", Json.arr (p.hosts.map fun h =>
        Json.mkObj [("host", hostJson h), ("paced", toJson (p.paced h))]).toArray) ]

/-- The assumptions: the guard parameter, and the classification tables and resolver answers the
trace ran under — `CHN-16a`'s pinned registries are the module's assumption, so a witness carries
the value it assumed rather than a table the companion owns. -/
def assumptionsJson (p : TauWeb.Relay.Params) : Json :=
  Json.mkObj [
    ("dialRequiresAuthAccepted", toJson p.dialRequiresAuthAccepted),
    ("special", Json.arr (facts.special.map addrJson).toArray),
    ("ownAddress", Json.arr (facts.own.map addrJson).toArray),
    ("resolve", Json.arr (facts.answers.map fun na =>
      Json.mkObj [("name", toJson na.1),
                  ("answers", Json.arr (na.2.map addrJson).toArray)]).toArray) ]

def startJson (t : Trace) : Json :=
  Json.mkObj [
    ("challenge", toJson t.start.challenge),
    ("destination", match t.start.destination with
                    | some d => destinationJson d | none => Json.null),
    ("classified", match t.start.classified with
                   | some x => addrJson x.addr | none => Json.null),
    ("pass", passJson t.relay),
    ("connection", connectionJson t.start) ]

def Trace.json (t : Trace) : Json :=
  let steps := (t.events.foldl
    (fun (acc, s) e => let (j, s') := stepJson t.params t.relay s e; (acc.push j, s'))
    (#[], t.start)).1
  traceJson t.decls (assumptionsJson t.params) t.pair (startJson t) steps

def noSeparation : TauWeb.Relay.Params :=
  { TauWeb.Relay.current with dialRequiresAuthAccepted := false }

def witnesses : List Trace := [
  { decls := ["TauWeb.Relay.handshake_ok"], events := handshakeEvents,
    start := recordedConnection },
  { decls := ["TauWeb.Relay.dial_before_auth_refused"], events := dialFirstEvents,
    start := recordedConnection,
    pair := some (.refused, "TauWeb.Relay.dial_before_auth_admitted") },
  { decls := ["TauWeb.Relay.dial_before_auth_admitted"], events := dialFirstEvents,
    start := recordedConnection, params := noSeparation,
    pair := some (.admitted, "TauWeb.Relay.dial_before_auth_refused") },
  { decls := ["TauWeb.Relay.replayed_signature_refused"], events := authEvents,
    start := nextConnection },
  { decls := ["TauWeb.Relay.mismatched_tag_refused"], events := strangerDestEvents,
    start := recordedConnection },
  { decls := ["TauWeb.Relay.unknown_key_refused"], events := strangerKeyEvents,
    start := recordedConnection },
  { decls := ["TauWeb.Relay.undeclared_destination_refused"], events := strangerDestEvents,
    start := strangerConnection },
  { decls := ["TauWeb.Relay.admitted_name_dialed"], events := cleanNameEvents,
    start := cleanConnection },
  { decls := ["TauWeb.Relay.forbidden_answer_refused"], events := mixedEvents,
    start := mixedConnection },
  { decls := ["TauWeb.Relay.mapped_loopback_refused"], events := mappedEvents,
    start := mappedConnection },
  { decls := ["TauWeb.Relay.paced_out_refused"], events := authEvents,
    start := recordedConnection, relay := pacedOutRelay },
  { decls := ["TauWeb.Relay.alternate_spelling_closed"], events := authEvents,
    start := alternateConnection },
  { decls := ["TauWeb.Relay.bad_port_closed"], events := authEvents,
    start := badPortConnection },
  { decls := ["TauWeb.Relay.bytes_before_ok_closed"], events := bytesBeforeOkEvents,
    start := recordedConnection },
  { decls := ["TauWeb.Relay.failed_dial_sends_no_ok"], events := failedDialEvents,
    start := recordedConnection } ]

def enumeration : List Trace :=
  (TauWeb.Relay.tracesUpTo TauWeb.Relay.bound).map fun es =>
    { decls := ["TauWeb.Relay.bounded"], events := es, start := recordedConnection }

def module : Module :=
  let boundDecl := "TauWeb.Relay.bound"
  let bound := Json.mkObj [
    ("declaration", boundDecl), ("events", toJson TauWeb.Relay.bound),
    ("alphabet", Json.arr (TauWeb.Relay.alphabet.map (eventJson recordedConnection)).toArray),
    ("start", startJson { decls := [], events := [], start := recordedConnection })]
  let traces := witnesses ++ enumeration
  { name := "relay", ns := `TauWeb.Relay,
    text := fileText "relay" `TauWeb.Relay bound (witnesses.map (·.json))
      (enumeration.map (·.json)),
    named := traces.flatMap (·.decls),
    refs := boundDecl :: traces.filterMap fun t => t.pair.map (·.2) }

end Relay

/-! ## Dispatch and the unresolved barrier, in `STA-24`'s vocabulary -/

namespace Dispatch

-- The clashing names of TauWeb.Allocation, opened above, are qualified here on purpose.
open TauWeb.Dispatch hiding Entry Event Journal Params World current init step run bound alphabet
  tracesOf tracesUpTo

def kindName : Kind → String
  | .create => "create"
  | .reset => "reset"
  | .reinstall => "reinstall"
  | .destroy => "destroy"
  | .activate => "activate"
  | .registerKey => "register_key"
  | .exec => "exec"
  | .deliveryReboot => "delivery_reboot"
  | .read => "read"
  | .inference => "inference"

/-- The operator's four choices, in `STA-24`'s words. -/
def continuationName : Continuation → String
  | .reinstall => "destructive_reinstall"
  | .abandon => "abandonment"
  | .asIfDone => "as_if_done"
  | .asIfNotDone => "as_if_not_done"

def reachName : Reach → String
  | .disposed => "disposed"
  | .resource => "resource"
  | .everyDispatch => "every_dispatch"
  | .stillUnresolved => "still_unresolved"

def lapseName : Lapse → String
  | .continuation => "continuation"
  | .anyIntent => "any_intent"
  | .firstOperation => "first_operation"

def keyName : Key → String
  | .entry => "entry"
  | .index => "index"
  | .call => "call"

def standingName : Standing → String
  | .unknown => "unknown"
  | .ended => "ended"
  | .succeeded => "succeeded"

def provenanceName : Provenance → String
  | .adapterRead => "adapter_read"
  | .pinCheckedHandshake => "pin_checked_handshake"
  | .jobRecord => "job_record"
  | .notifyEvent => "notify_event"
  | .modelText => "model_text"

/-- The resource as `STA-24` names it, never an identifier the vendor would recognize: an entry
is the approved machine entry's ordinal in the setup batch and a scope is an ordinal too. -/
def resourceJson : Resource → Json
  | .machine e => Json.mkObj [("machine_entry", toJson e)]
  | .inference => Json.mkObj [("inference", toJson true)]

/-- What a model named, which is what the request-to-entry mapping is compared on (ADR-0032). -/
def targetJson : Target → Json
  | .entry e => Json.mkObj [("entry", toJson e)]
  | .index n => Json.mkObj [("allocation_index", toJson n)]
  | .vendor v => Json.mkObj [("vendor_machine_id", toJson v)]
  | .inferenceCap => Json.mkObj [("inference_cap", toJson true)]

def receiptOperationName : ReceiptOperation → String
  | .order => "order"
  | .stop => "stop"
  | .restart => "restart"

def receiptBindingJson (b : ReceiptBinding) : Json := Json.mkObj [
  ("operation", receiptOperationName b.operation), ("account", toJson b.account),
  ("signed_request", toJson b.signedRequest)]

def receiptSourceName : ReceiptSource → String
  | .browserVendorTls => "browser_vendor_tls"
  | .arbitraryResponse => "arbitrary_response"
  | .jobOutput => "job_output"
  | .notifyEvent => "notify_event"
  | .proposedText => "proposed_text"

def receiptJson (r : Receipt) : Json := Json.mkObj [
  ("source", receiptSourceName r.source), ("call", toJson r.call),
  ("resource", resourceJson r.resource), ("target", targetJson r.target),
  ("binding", receiptBindingJson r.binding), ("validated", toJson r.validated),
  ("returned_vendor", toJson r.returnedVendor), ("returned_withheld", toJson r.returnedWithheld)]

def refusalJson : Refusal → Json
  | .identityExclusion records => Json.mkObj [("reason", "identity_exclusion"), ("records", toJson records)]
  | .unmapped => Json.mkObj [("reason", "unmapped")]
  | .deleted => Json.mkObj [("reason", "deleted")]
  | .binding => Json.mkObj [("reason", "binding")]
  | .facts => Json.mkObj [("reason", "facts")]
  | .append => Json.mkObj [("reason", "append")]
  | .approvalActivation => Json.mkObj [("reason", "approval_activation")]
  | .withdrawnApproval r c ap => Json.mkObj [
      ("reason", "withdrawn_approval"), ("resource", resourceJson r), ("call", toJson c),
      ("approved", Json.mkObj [("session", toJson ap.session), ("facts", toJson ap.facts),
        ("receipt_binding", (ap.receiptBinding.map receiptBindingJson).getD Json.null)])]
  | .barrier cs => Json.mkObj [("reason", "barrier"), ("calls", toJson cs)]
  | .continuation c =>
    Json.mkObj [("reason", "continuation"), ("in_force", continuationName c)]

/-- The entries the journal names, so that `reset_offer` is read over the entries in play. -/
def entriesOf (j : TauWeb.Dispatch.Journal) : List TauWeb.Dispatch.Entry :=
  (j.filterMap fun rec => match rec with
    | .association _ e | .quarantined _ e => some e
    | .resetPrereqs e _ _ => some e
    | .resetCollection e _ => some e
    | .reinstallApproval e _ _ => some e
    | .reinstallWithdrawal e _ _ => some e
    | .intent i => match i.resource with | .machine e => some e | .inference => none
    | _ => none).eraseDups

/-- One call as the journal holds it: the intent record, and whether it is still unresolved. A
read is never an unresolved call — it has no effect to be unresolved about. -/
def callJson (p : TauWeb.Dispatch.Params) (whole later : TauWeb.Dispatch.Journal) (i : Intent) : Json :=
  Json.mkObj [
    ("call", toJson i.call), ("target", targetJson i.target),
    ("resource", resourceJson i.resource), ("operation", kindName i.kind),
    ("session", toJson i.session),
    ("approved", Json.mkObj [("session", toJson i.approval.session),
                             ("facts", toJson i.approval.facts),
                             ("receipt_binding", (i.approval.receiptBinding.map receiptBindingJson).getD Json.null)]),
    ("state", Json.str (if !sideEffecting i.kind then "no_effect"
                        else if !later.any (settles p i whole) then "unresolved"
                        else "terminal")) ]

/-- Project each intent at its position. Only records after it can settle it; an older
terminal intent cannot be rewritten by a newer intent carrying the same id. -/
def callsJson (p : TauWeb.Dispatch.Params) (j : TauWeb.Dispatch.Journal) : List Json :=
  go [] j
where
  go (later : TauWeb.Dispatch.Journal) : TauWeb.Dispatch.Journal → List Json
    | [] => []
    | rec :: rest =>
      let tail := go (rec :: later) rest
      match rec with
      | .intent i => callJson p j later i :: tail
      | _ => tail

/-- Every disposition the journal holds, newest first, each with whether `acceptable` accepts it
against the reading of the journal before it — the test `inEffect` reads by. -/
def recorded (p : TauWeb.Dispatch.Params) : TauWeb.Dispatch.Journal → List (Disposition × Bool)
  | [] => []
  | .disposition d :: rest => (d, acceptable p (inEffect p rest) d) :: recorded p rest
  | _ :: rest => recorded p rest

/-- The projection of harness knowledge: the journal in `STA-24`'s vocabulary — the harness's own
mapping of what a model may name to the approved entry, the calls it holds, the barrier per
resource, every disposition the journal holds and whether it is valid, the disposition standing
per resource, the entries whose planned reset into the installed system may be offered
(`STA-20b`), and what was dispatched. `durable` is whether in-memory state is also what was
appended, which `STA-3` makes always true. Nothing of the companion's `World` beyond that, and
never external state. -/
def knowledgeJson (p : TauWeb.Dispatch.Params) (w : TauWeb.Dispatch.World) : Json :=
  let j := w.memory
  Json.mkObj [
    ("durable", toJson (w.memory == w.journal)),
    ("session_ends", toJson (j.reverse.filterMap fun rec => match rec with
      | .sessionEnd session => some session | _ => none)),
    ("contact_mappings", toJson (j.reverse.filterMap fun rec => match rec with
      | .contactMapping t v => some (Json.mkObj [("target", targetJson t), ("vendor", toJson v)])
      | _ => none)),
    ("deleted_machines", toJson (j.reverse.filterMap fun rec => match rec with
      | .deleted v => some v | _ => none)),
    ("waiting_connections", toJson (w.waiting.reverse.map fun pair => Json.mkObj [
      ("call", toJson pair.1.call), ("connection", toJson pair.1.connection)])),
    ("associations", Json.arr ((j.filterMap fun rec => match rec with
      | .association t e => some (Json.mkObj [("target", targetJson t), ("entry", toJson e)])
      | _ => none).reverse).toArray),
    ("quarantined", toJson ((j.reverse.filterMap fun rec => match rec with
      | .quarantined vendor e => some (Json.mkObj [("vendor", toJson vendor), ("entry", toJson e)])
      | _ => none))),
    ("identity_exclusions", toJson ((entriesOf j).map fun e =>
      Json.mkObj [("entry", toJson e), ("records", toJson (identityRisks j e))])) ,
    ("calls", Json.arr ((callsJson p (inEffect p j)).reverse).toArray),
    ("unresolved", Json.arr ((resourcesOf j).map fun r =>
      Json.mkObj [("resource", resourceJson r),
                  ("calls", toJson (unresolved p j r))]).toArray),
    ("dispositions", Json.arr ((recorded p j).reverse.map fun (d, valid) =>
      Json.mkObj [("resource", resourceJson d.resource), ("calls", toJson d.calls),
                  ("continuation", continuationName d.continuation),
                  ("valid", toJson valid)]).toArray),
    ("standing", Json.arr ((resourcesOf j).filterMap fun r =>
      if (restriction p j r).isSome then (standing p j r).map fun s =>
        Json.mkObj [("resource", resourceJson r), ("calls", toJson s.1.calls),
                    ("continuation", continuationName s.1.continuation)]
      else none).toArray),
    ("reset_offer", toJson ((entriesOf j).filter (offersReset p j))),
    ("current_installations", toJson ((entriesOf j).map fun e =>
      Json.mkObj [("entry", toJson e), ("installation", toJson (installationOf p j e))])),
    ("reinstall_approvals", toJson ((j.reverse.filterMap fun rec => match rec with
      | .reinstallApproval e c ap => some (Json.mkObj [
          ("entry", toJson e), ("call", toJson c),
          ("approved", Json.mkObj [("session", toJson ap.session), ("facts", toJson ap.facts),
        ("receipt_binding", (ap.receiptBinding.map receiptBindingJson).getD Json.null)])])
      | _ => none))),
    ("reinstall_withdrawals", toJson ((j.reverse.filterMap fun rec => match rec with
      | .reinstallWithdrawal e c ap => some (Json.mkObj [
          ("entry", toJson e), ("call", toJson c),
          ("approved", Json.mkObj [("session", toJson ap.session), ("facts", toJson ap.facts),
        ("receipt_binding", (ap.receiptBinding.map receiptBindingJson).getD Json.null)])])
      | _ => none))),
    ("reboot_results", toJson ((j.reverse.filterMap fun rec => match rec with
      | .deliveryRebootResult c r boot observed => some (Json.mkObj [
          ("call", toJson c), ("resource", resourceJson r), ("record_boot", toJson boot),
          ("observed_boot", toJson observed)])
      | _ => none))),
    ("prerequisite_records", toJson ((j.reverse.filterMap fun rec => match rec with
      | .resetCollection e n => some (Json.mkObj [
          ("kind", "command"), ("entry", toJson e), ("installation", toJson n)])
      | .resetPrereqs e n keys => some (Json.mkObj [
          ("kind", "result"), ("entry", toJson e), ("installation", toJson n), ("keys", toJson keys)])
      | _ => none))),
    ("receipts", toJson ((j.filterMap fun rec => match rec with
      | .receipt r => some (receiptJson r)
      | _ => none).reverse)),
    ("dispatched", toJson (w.dispatched.reverse.map Intent.call)) ]

/-- An event's provenance is ADR-0032's closed vocabulary; `appended` beside it is the storage
outcome of that event's own append, a driver instruction like a lost response. A read carries
what the far side reported, which is the adapter's answer and not the harness's decision. -/
def requestFields (rq : Request) (ap : Approval) : List (String × Json) := [
      ("call", toJson rq.call), ("target", targetJson rq.target),
      ("operation", kindName rq.kind), ("session", toJson rq.session),
      ("facts", toJson rq.facts),
      ("read_route", if rq.kind != .read then Json.null else if rq.readRoute == .machine then "machine" else "vendor_evidence"),
      ("connection", toJson rq.connection),
      ("approved", Json.mkObj [("session", toJson ap.session), ("facts", toJson ap.facts),
        ("receipt_binding", (ap.receiptBinding.map receiptBindingJson).getD Json.null)])]

def requestJson (rq : Request) (ap : Approval) (ok : Bool) : Json := Json.mkObj <|
  [("kind", Json.str "request"), ("provenance", Json.str (if rq.kind == .deliveryReboot then "operator act" else "model request"))] ++
    requestFields rq ap ++ [("appended", toJson ok)]

def eventJson (x : External) : TauWeb.Dispatch.Event → Json
  | .request rq ap ok => requestJson rq ap ok
  | .deletion v ok => Json.mkObj [("kind", "deletion"), ("provenance", "adapter observation"),
      ("vendor", toJson v), ("appended", toJson ok)]
  | .awaitConnection rq ap => Json.mkObj [("kind", "await_connection"), ("provenance", "model request"),
      ("request", Json.mkObj (requestFields rq ap))]
  | .connectionReady call ok => Json.mkObj [("kind", "connection_ready"), ("provenance", "adapter observation"),
      ("call", toJson call), ("appended", toJson ok)]
  | .closeConnection c => Json.mkObj [("kind", "close_connection"), ("provenance", "local writer decision"),
      ("connection", toJson c)]
  | .observe prov r k ok => Json.mkObj [
      ("kind", "read"), ("provenance", "adapter observation"),
      ("source", provenanceName prov), ("resource", resourceJson r),
      ("operation", kindName k), ("reports", standingName (x.reports r k)),
      ("appended", toJson ok)]
  | .receive r ok => Json.mkObj [
      ("kind", "receive"), ("provenance", "adapter observation"),
      ("receipt", receiptJson r), ("appended", toJson ok)]
  | .collectReboot c r boot ok => Json.mkObj [
      ("kind", "collect_reboot"), ("provenance", "adapter observation"),
      ("call", toJson c), ("resource", resourceJson r), ("record_boot", toJson boot),
      ("observed_boot", toJson (x.boot r)), ("appended", toJson ok)]
  | .dispose d ok => Json.mkObj [
      ("kind", "dispose"), ("provenance", "disposition"),
      ("resource", resourceJson d.resource), ("calls", toJson d.calls),
      ("continuation", continuationName d.continuation), ("appended", toJson ok)]
  | .associateEvidence id e withheld ok => Json.mkObj [
      ("kind", "associate_evidence"), ("provenance", "adapter observation"),
      ("vendor", toJson id), ("entry", toJson e), ("withheld", toJson withheld), ("appended", toJson ok)]
  | .associate t e => Json.mkObj [
      ("kind", "associate"), ("provenance", "operator act"),
      ("target", targetJson t), ("entry", toJson e)]
  | .resetPrereqs e keys ok => Json.mkObj [
      ("kind", "reset_prereqs"), ("provenance", "adapter observation"),
      ("entry", toJson e), ("keys", toJson keys), ("appended", toJson ok)]
  | .approveReinstall e c ap ok => Json.mkObj [
      ("kind", "approve_reinstall"), ("provenance", "operator act"),
      ("entry", toJson e), ("call", toJson c),
      ("approved", Json.mkObj [("session", toJson ap.session), ("facts", toJson ap.facts),
        ("receipt_binding", (ap.receiptBinding.map receiptBindingJson).getD Json.null)]),
      ("appended", toJson ok)]
  | .withdrawReinstall e c ap ok => Json.mkObj [
      ("kind", "withdraw_reinstall"), ("provenance", "operator act"),
      ("entry", toJson e), ("call", toJson c),
      ("approved", Json.mkObj [("session", toJson ap.session), ("facts", toJson ap.facts),
        ("receipt_binding", (ap.receiptBinding.map receiptBindingJson).getD Json.null)]),
      ("appended", toJson ok)]
  | .endSession session ok => Json.mkObj [("kind", "end_session"), ("provenance", "operator act"), ("session", toJson session), ("appended", toJson ok)]
  | .replay => Json.mkObj [("kind", "replay"), ("provenance", "replay")]

/-- One step: the event, what the harness did with it, and the projection after. -/
def stepJson (p : TauWeb.Dispatch.Params) (x : External) (w : TauWeb.Dispatch.World)
    (e : TauWeb.Dispatch.Event) : Json × TauWeb.Dispatch.World :=
  let w' := TauWeb.Dispatch.step p x w e
  let outcome := match e with
    | .request _ _ _ | .connectionReady _ _ =>
      match w'.verdict with
      | some (.dispatched _) => [("dispatch", Json.str "dispatched")]
      | some (.refused r) => [("dispatch", Json.str "refused"), ("refusal", refusalJson r)]
      | none => []
    | .observe _ r _ _ | .collectReboot _ r _ _ =>
      [("settled", toJson ((unresolved p w.memory r).filter fun c =>
        !(unresolved p w'.memory r).contains c))]
    | .receive r _ =>
      [("settled", toJson ((unresolved p w.memory r.resource).filter fun c =>
        !(unresolved p w'.memory r.resource).contains c))]
    | .resetPrereqs e _ _ => [("offer", toJson (offersReset p w'.memory e))]
    | .dispose d _ =>
      [("disposition", Json.str (if !accepts p w.memory d then "refused"
                                 else if w'.memory == w.memory then "not_appended"
                                 else "recorded"))]
    | .withdrawReinstall e c ap _ =>
      [("withdrawal", Json.str (if !acceptsWithdrawal w.memory e c ap then "refused"
                                else if w'.memory == w.memory then "not_appended"
                                else "recorded"))]
    | _ => []
  (Json.mkObj ([("event", eventJson x e)] ++ outcome ++ [("knowledge", knowledgeJson p w')]), w')

structure Trace where
  decls : List String
  events : List TauWeb.Dispatch.Event
  params : TauWeb.Dispatch.Params := TauWeb.Dispatch.current
  /-- What the far side reports for this trace; never in the file, since a witness carries no
  claim about external state (ADR-0032). What a read reported is on the read's own event.
  Both `far` and `events` are ignored when `segments` is non-empty. -/
  far : Far := farDone
  /-- Optional segments for changing reports. Each read emits its own report; segment far
  sides are internal to emission and add no member to the witness file. -/
  segments : List (Far × List TauWeb.Dispatch.Event) := []
  /-- The worker the trace starts from: the associations alone, except for the one witness whose
  journal a replay finds already written. -/
  start : TauWeb.Dispatch.World := TauWeb.Dispatch.init
  pair : Option (Side × String) := none

def assumptionsJson (p : TauWeb.Dispatch.Params) : Json :=
  Json.mkObj [("resourceKey", Json.str (keyName p.resourceKey)),
              ("durableBeforeApply", toJson p.durableBeforeApply),
              ("endedBelowSucceeded", toJson p.endedBelowSucceeded),
              ("dispositionBindsContinuation", toJson p.dispositionBindsContinuation),
              ("reach", Json.str (reachName p.reach)),
              ("destructiveStops", toJson p.destructiveStops),
              ("lapse", Json.str (lapseName p.lapse)),
              ("resetIntoRescueOnly", toJson p.resetIntoRescueOnly),
              ("newestActivationRead", toJson p.newestActivationRead),
              ("dispositionOwnResource", toJson p.dispositionOwnResource),
              ("sessionDestroyRefused", toJson p.sessionDestroyRefused),
              ("resetOfferCurrentInstallation", toJson p.resetOfferCurrentInstallation),
              ("approvedReinstallBoundary", toJson p.approvedReinstallBoundary),
              ("failedPrerequisiteWithdraws", toJson p.failedPrerequisiteWithdraws),
              ("approvalResetRequiresRescue", toJson p.approvalResetRequiresRescue),
              ("resetOfferFreshKeys", toJson p.resetOfferFreshKeys),
              ("reinstallWithdrawalEffective", toJson p.reinstallWithdrawalEffective),
              ("commandHold", toJson p.commandHold), ("rebootBootChange", toJson p.rebootBootChange),
              ("orderAssociation", toJson p.orderAssociation),
              ("identityExclusion", toJson p.identityExclusion),
              ("deletionContact", toJson p.deletionContact), ("pendingCleared", toJson p.pendingCleared)]

def Trace.json (t : Trace) : Json :=
  let segments := if t.segments.isEmpty then [(t.far, t.events)] else t.segments
  let steps := (segments.foldl
    (fun acc seg => seg.2.foldl
      (fun (js, w) e => let (j, w') := stepJson t.params seg.1.external w e; (js.push j, w'))
      acc)
    (#[], t.start)).1
  traceJson t.decls (assumptionsJson t.params) t.pair (knowledgeJson t.params t.start) steps

def witnesses : List Trace := [
  { decls := ["TauWeb.Dispatch.excluded_order_refused"], events := excludedOrderEvents,
    pair := some (.refused, "TauWeb.Dispatch.excluded_order_sent_without_guard") },
  { decls := ["TauWeb.Dispatch.excluded_order_sent_without_guard"], events := excludedOrderEvents,
    params := exclusionDisabled, pair := some (.admitted, "TauWeb.Dispatch.excluded_order_refused") },
  { decls := ["TauWeb.Dispatch.quarantine_has_no_target", "TauWeb.Dispatch.retained_quarantine_conflict"],
    events := quarantineEvents ++ [.associateEvidence 707 entryA false true,
      .associateEvidence 708 entryA false true, .replay] },
  { decls := ["TauWeb.Dispatch.withheld_association_excludes"], events := withheldAssociationEvents },
  { decls := ["TauWeb.Dispatch.failed_quarantine_append_changes_nothing"],
    events := unavailableEvents ++ [.associateEvidence 707 entryB false false, .replay] },
  { decls := ["TauWeb.Dispatch.unavailable_receipt_never_settles"],
    events := unavailableEvents ++ [.associateEvidence 710 entryA false true, .replay] },
  { decls := ["TauWeb.Dispatch.unavailable_uncorrelated_creates_no_risk"],
    events := [.receive unavailableOrder true, .replay] },
  { decls := ["TauWeb.Dispatch.unavailable_risk_survives_disposition"],
    events := unavailableEvents ++ [.dispose ⟨machineA, [901], .asIfDone⟩ true, .replay] },
  { decls := ["TauWeb.Dispatch.order_receipt_association_required"],
    events := orderWithoutAssociationEvents,
    pair := some (.refused, "TauWeb.Dispatch.order_receipt_without_association_admitted") },
  { decls := ["TauWeb.Dispatch.order_receipt_without_association_admitted"],
    events := orderWithoutAssociationEvents, params := noOrderAssociation,
    pair := some (.admitted, "TauWeb.Dispatch.order_receipt_association_required") },
  { decls := ["TauWeb.Dispatch.order_receipt_association_required"],
    events := orderWithoutIdEvents,
    pair := some (.refused, "TauWeb.Dispatch.order_receipt_without_association_admitted") },
  { decls := ["TauWeb.Dispatch.order_receipt_without_association_admitted"],
    events := orderWithoutIdEvents, params := noOrderAssociation,
    pair := some (.admitted, "TauWeb.Dispatch.order_receipt_association_required") },
  { decls := ["TauWeb.Dispatch.order_receipt_association_required"],
    events := orderWrongAssociationEvents },
  { decls := ["TauWeb.Dispatch.order_receipt_association_required"],
    events := orderFailedReceiptEvents },
  { decls := ["TauWeb.Dispatch.lnvps_receipt_confirms"],
    events := receiptEvents restartReceipt true },
  { decls := ["TauWeb.Dispatch.lnvps_receipt_refusals"],
    events := [.request resetRequest1 restartApproval true] ++
      refusedReceipts.flatMap (fun r => [.receive r true, .replay]) ++
      [.receive restartReceipt false, .replay] },
  { decls := ["TauWeb.Dispatch.lnvps_receipt_refusals"],
    events := [.request resetRequest1 approvalReset true, .receive restartReceipt true, .replay] },
  { decls := ["TauWeb.Dispatch.receipt_operation_limit"], events := operationReceiptEvents .order },
  { decls := ["TauWeb.Dispatch.receipt_operation_limit"], events := operationReceiptEvents .stop },
  { decls := ["TauWeb.Dispatch.receipt_operation_limit"], events := operationReceiptEvents .restart },
  { decls := ["TauWeb.Dispatch.receipt_operation_limit"],
    events := [.request { resetRequest1 with kind := .reinstall } restartApproval true,
      .receive restartReceipt true, .replay] },
  { decls := ["TauWeb.Dispatch.second_command_held"], events := secondCommandEvents,
    pair := some (.refused, "TauWeb.Dispatch.second_command_without_hold") },
  { decls := ["TauWeb.Dispatch.second_command_without_hold"], events := secondCommandEvents,
    params := withoutCommandHold, pair := some (.admitted, "TauWeb.Dispatch.second_command_held") },
  { decls := ["TauWeb.Dispatch.hold_reads_and_other_machines"], events := holdIsolationEvents },
  { decls := ["TauWeb.Dispatch.command_holds_delivery_reboot"], events := commandRebootEvents,
    pair := some (.refused, "TauWeb.Dispatch.delivery_reboot_without_hold") },
  { decls := ["TauWeb.Dispatch.delivery_reboot_without_hold"], events := commandRebootEvents,
    params := withoutCommandHold, pair := some (.admitted, "TauWeb.Dispatch.command_holds_delivery_reboot") },
  { decls := ["TauWeb.Dispatch.delivery_reboot_same_boot_refused"], events := sameBootRebootEvents,
    far := rebootDone, pair := some (.refused, "TauWeb.Dispatch.delivery_reboot_same_boot_admitted_without_guard") },
  { decls := ["TauWeb.Dispatch.delivery_reboot_same_boot_admitted_without_guard"], events := sameBootRebootEvents,
    far := rebootDone, params := withoutRebootBootChange,
    pair := some (.admitted, "TauWeb.Dispatch.delivery_reboot_same_boot_refused") },
  { decls := ["TauWeb.Dispatch.delivery_reboot_new_boot_settles"], events := newBootRebootEvents },
  { decls := ["TauWeb.Dispatch.delivery_reboot_failed_append_holds"], events := failedRebootAppendEvents },
  { decls := ["TauWeb.Dispatch.delivery_reboot_collection_identity"], events := invalidRebootCollections,
    far := rebootDone },
  { decls := ["TauWeb.Dispatch.delivery_reboot_exec_approval_refused"], events := execApprovedRebootEvents },
  { decls := ["TauWeb.Dispatch.delivery_reboot_requires_approval"], events := unapprovedRebootEvents },
  { decls := ["TauWeb.Dispatch.delivery_reboot_late_result_keeps_disposition"], events := disposedRebootEvents },
  { decls := ["TauWeb.Dispatch.approval_reset_requires_rescue_refused"], events := approvalResetGuardEvents,
    pair := some (.refused, "TauWeb.Dispatch.approval_reset_requires_rescue_admitted_without_guard") },
  { decls := ["TauWeb.Dispatch.approval_reset_requires_rescue_admitted_without_guard"], events := approvalResetGuardEvents,
    params := uncheckedApprovalReset, pair := some (.admitted, "TauWeb.Dispatch.approval_reset_requires_rescue_refused") },
  { decls := ["TauWeb.Dispatch.kept_keys_reset_offer_refused"], events := keptKeysOfferEvents,
    pair := some (.refused, "TauWeb.Dispatch.kept_keys_reset_offer_admitted_without_guard") },
  { decls := ["TauWeb.Dispatch.kept_keys_reset_offer_admitted_without_guard"], events := keptKeysOfferEvents,
    params := reusedOfferKeys, pair := some (.admitted, "TauWeb.Dispatch.kept_keys_reset_offer_refused") },
  { decls := ["TauWeb.Dispatch.withdrawn_approval_reset_refused"], events := approvalOnlyWithdrawalEvents,
    pair := some (.refused, "TauWeb.Dispatch.withdrawn_approval_reset_admitted_without_guard") },
  { decls := ["TauWeb.Dispatch.withdrawn_approval_reset_admitted_without_guard"], events := approvalOnlyWithdrawalEvents,
    params := ignoredWithdrawal, pair := some (.admitted, "TauWeb.Dispatch.withdrawn_approval_reset_refused") },
  { decls := ["TauWeb.Dispatch.stale_first_prerequisite_keeps_offer_withheld"], events := earlierKeysOfferEvents },
  { decls := ["TauWeb.Dispatch.replaced_reinstall_keeps_approval"], events := keptReinstallApprovalEvents },
  { decls := ["TauWeb.Dispatch.replaced_reinstall_withdraws_approval"], events := withdrawnReinstallApprovalEvents },
  { decls := ["TauWeb.Dispatch.withdrawal_after_dispatch_refused"], events := withdrawalAfterDispatchEvents },
  { decls := ["TauWeb.Dispatch.withdrawn_reset_under_reinstall_refused"], events := withdrawnUnderDispositionEvents },
  { decls := ["TauWeb.Dispatch.withdrawal_before_activation_named"], events := withdrawalWithoutActivationEvents },
  { decls := ["TauWeb.Dispatch.unresolved_activation_before_withdrawal_shown"],
    events := withdrawalWithUnresolvedActivationEvents },
  { decls := ["TauWeb.Dispatch.ended_session_approval_refused"], events := endedSessionApprovalEvents },
  { decls := ["TauWeb.Dispatch.successor_reapproval_opens_installation"], events := successorReapprovalEvents },
  { decls := ["TauWeb.Dispatch.reapproval_requires_new_activation"], events := reapprovalEvents },
  { decls := ["TauWeb.Dispatch.withdrawal_identity_and_failed_append"], events := withdrawalIdentityEvents },
  { decls := ["TauWeb.Dispatch.repeated_withdrawal_records"], events := repeatedWithdrawalEvents },
  { decls := ["TauWeb.Dispatch.approved_reinstall_after_done_disposition"],
    events := approvedContinuingDispositionEvents .asIfDone },
  { decls := ["TauWeb.Dispatch.approved_reinstall_after_not_done_disposition"],
    events := approvedContinuingDispositionEvents .asIfNotDone },
  { decls := ["TauWeb.Dispatch.approved_reinstall_keeps_disposition_activation_boundary"],
    events := approvedReinstallDispositionEvents },
  { decls := ["TauWeb.Dispatch.approved_reinstall_boundary_refused"], events := approvedReinstallEvents,
    pair := some (.refused, "TauWeb.Dispatch.approved_reinstall_boundary_admitted_without_guard") },
  { decls := ["TauWeb.Dispatch.approved_reinstall_boundary_admitted_without_guard"], events := approvedReinstallEvents,
    params := uncarriedApproval, pair := some (.admitted, "TauWeb.Dispatch.approved_reinstall_boundary_refused") },
  { decls := ["TauWeb.Dispatch.approved_reset_without_activation_opens_nothing"], events := approvedWithoutActivationEvents },
  { decls := ["TauWeb.Dispatch.second_rescue_reset_opens_nothing_more"], events := secondRescueResetEvents },
  { decls := ["TauWeb.Dispatch.unrelated_rescue_reset_opens_nothing"], events := unrelatedRescueResetEvents },
  { decls := ["TauWeb.Dispatch.approved_spent_activation_opens_nothing"], events := [],
    segments := [(farDone, approvedReinstallEvents.take 4), (activationNotConfirmed, approvedSpentReadEvents)] },
  { decls := ["TauWeb.Dispatch.failed_prerequisite_withdrawal_refused"], events := failedPrerequisiteEvents,
    pair := some (.refused, "TauWeb.Dispatch.failed_prerequisite_withdrawal_admitted_without_guard") },
  { decls := ["TauWeb.Dispatch.failed_prerequisite_withdrawal_admitted_without_guard"], events := failedPrerequisiteEvents,
    params := failedPrerequisiteKeepsOffer, pair := some (.admitted, "TauWeb.Dispatch.failed_prerequisite_withdrawal_refused") },
  { decls := ["TauWeb.Dispatch.failed_collection_per_entry_and_installation"], events := failedCollectionIsolationEvents },
  { decls := ["TauWeb.Dispatch.session_destroy_under_abandonment_refused"], events := sessionDestroyEvents,
    pair := some (.refused, "TauWeb.Dispatch.session_destroy_lifts_abandonment_without_guard") },
  { decls := ["TauWeb.Dispatch.session_destroy_lifts_abandonment_without_guard"], events := sessionDestroyEvents,
    params := sessionDestroyAllowed, pair := some (.admitted, "TauWeb.Dispatch.session_destroy_under_abandonment_refused") },
  { decls := ["TauWeb.Dispatch.predecessor_reset_offer_refused"], events := predecessorOfferEvents,
    pair := some (.refused, "TauWeb.Dispatch.predecessor_reset_offer_admitted_without_guard") },
  { decls := ["TauWeb.Dispatch.predecessor_reset_offer_admitted_without_guard"], events := predecessorOfferEvents,
    params := oldResetOffer, pair := some (.admitted, "TauWeb.Dispatch.predecessor_reset_offer_refused") },
  { decls := ["TauWeb.Dispatch.changed_keys_reset_offer_refused"], events := changedKeysOfferEvents,
    pair := some (.refused, "TauWeb.Dispatch.changed_keys_reset_offer_admitted_without_guard") },
  { decls := ["TauWeb.Dispatch.changed_keys_reset_offer_admitted_without_guard"], events := changedKeysOfferEvents,
    params := oldResetOffer, pair := some (.admitted, "TauWeb.Dispatch.changed_keys_reset_offer_refused") },
  { decls := ["TauWeb.Dispatch.command_bars_activation_and_reset"], events := commandBarsEvents },
  { decls := ["TauWeb.Dispatch.undisposed_command_bars_flow_destroy"], events := partialAbandonEvents },
  { decls := ["TauWeb.Dispatch.omitted_call_stays_settled"], events := omittedCallEvents },
  { decls := ["TauWeb.Dispatch.current_installation_reset_offered"], events := currentOfferEvents },
  { decls := ["TauWeb.Dispatch.dedicated_reset_retires_prerequisites"], events := dedicatedOfferEvents },
  { decls := ["TauWeb.Dispatch.same_action_new_call_id_refused"], events := sameActionEvents,
    pair := some (.refused, "TauWeb.Dispatch.same_action_new_call_id_admitted") },
  { decls := ["TauWeb.Dispatch.same_action_new_call_id_admitted"], events := sameActionEvents,
    params := onCall,
    pair := some (.admitted, "TauWeb.Dispatch.same_action_new_call_id_refused") },
  { decls := ["TauWeb.Dispatch.second_index_same_entry_refused"], events := secondIndexEvents,
    pair := some (.refused, "TauWeb.Dispatch.second_index_same_entry_admitted") },
  { decls := ["TauWeb.Dispatch.second_index_same_entry_admitted"], events := secondIndexEvents,
    params := onIndex,
    pair := some (.admitted, "TauWeb.Dispatch.second_index_same_entry_refused") },
  { decls := ["TauWeb.Dispatch.reset_offered_after_failed_append_refused"],
    events := resetOfferEvents,
    pair := some (.refused, "TauWeb.Dispatch.reset_offered_after_failed_append_admitted") },
  { decls := ["TauWeb.Dispatch.reset_offered_after_failed_append_admitted"],
    events := resetOfferEvents, params := noDurability,
    pair := some (.admitted, "TauWeb.Dispatch.reset_offered_after_failed_append_refused") },
  { decls := ["TauWeb.Dispatch.boot_id_change_not_success_refused"], events := bootIdEvents,
    far := farEnded,
    pair := some (.refused, "TauWeb.Dispatch.boot_id_change_not_success_admitted") },
  { decls := ["TauWeb.Dispatch.boot_id_change_not_success_admitted"], events := bootIdEvents,
    params := flatLattice, far := farEnded,
    pair := some (.admitted, "TauWeb.Dispatch.boot_id_change_not_success_refused") },
  { decls := ["TauWeb.Dispatch.resolution_append_failed_refused"], events := appendFailedEvents,
    pair := some (.refused, "TauWeb.Dispatch.resolution_append_failed_admitted") },
  { decls := ["TauWeb.Dispatch.resolution_append_failed_admitted"], events := appendFailedEvents,
    params := noDurability,
    pair := some (.admitted, "TauWeb.Dispatch.resolution_append_failed_refused") },
  { decls := ["TauWeb.Dispatch.disposition_one_continuation_refused"], events := dispositionEvents,
    pair := some (.refused, "TauWeb.Dispatch.disposition_unrestricted_admitted") },
  { decls := ["TauWeb.Dispatch.disposition_unrestricted_admitted"], events := dispositionEvents,
    params := unboundDisposition,
    pair := some (.admitted, "TauWeb.Dispatch.disposition_one_continuation_refused") },
  { decls := ["TauWeb.Dispatch.read_does_not_lift_abandonment"], events := abandonReadEvents,
    pair := some (.refused, "TauWeb.Dispatch.read_lifts_abandonment_without_guard") },
  { decls := ["TauWeb.Dispatch.read_lifts_abandonment_without_guard"],
    events := abandonReadEvents, params := lapseAnyIntent,
    pair := some (.admitted, "TauWeb.Dispatch.read_does_not_lift_abandonment") },
  { decls := ["TauWeb.Dispatch.continuing_permits_what_was_barred"], events := continueEvents,
    pair := some (.refused, "TauWeb.Dispatch.disposed_activation_bars_commands_without_guard") },
  { decls := ["TauWeb.Dispatch.disposed_activation_bars_commands_without_guard"],
    events := continueEvents, params := reachFromResource,
    pair := some (.admitted, "TauWeb.Dispatch.continuing_permits_what_was_barred") },
  { decls := ["TauWeb.Dispatch.destructive_choice_stops_commands_after_activation"],
    events := activationReinstallEvents },
  { decls := ["TauWeb.Dispatch.destructive_choice_stops_commands"],
    events := commandReinstallEvents,
    pair := some (.refused, "TauWeb.Dispatch.command_preempts_reinstall_without_guard") },
  { decls := ["TauWeb.Dispatch.command_preempts_reinstall_without_guard"],
    events := commandReinstallEvents, params := noDestructiveStop,
    pair := some (.admitted, "TauWeb.Dispatch.destructive_choice_stops_commands") },
  { decls := ["TauWeb.Dispatch.destructive_choice_stops_delivery_reboot"],
    events := destructiveRebootEvents,
    pair := some (.refused, "TauWeb.Dispatch.delivery_reboot_dispatched_without_destructive_stop") },
  { decls := ["TauWeb.Dispatch.delivery_reboot_dispatched_without_destructive_stop"],
    events := destructiveRebootEvents, params := noDestructiveStop,
    pair := some (.admitted, "TauWeb.Dispatch.destructive_choice_stops_delivery_reboot") },
  { decls := ["TauWeb.Dispatch.abandonment_stops_delivery_reboot"],
    events := abandonmentRebootEvents },
  { decls := ["TauWeb.Dispatch.read_and_inference_never_restricted"],
    events := readInferenceEvents,
    pair := some (.refused, "TauWeb.Dispatch.read_and_inference_restricted_without_guard") },
  { decls := ["TauWeb.Dispatch.read_and_inference_restricted_without_guard"],
    events := readInferenceEvents, params := reachEveryDispatch,
    pair := some (.admitted, "TauWeb.Dispatch.read_and_inference_never_restricted") },
  { decls := ["TauWeb.Dispatch.disposition_names_own_unresolved_calls"],
    events := otherResourceEvents,
    pair := some (.refused, "TauWeb.Dispatch.disposition_ends_call_elsewhere_without_guard") },
  { decls := ["TauWeb.Dispatch.disposition_ends_call_elsewhere_without_guard"],
    events := otherResourceEvents, params := dispositionByCallId,
    pair := some (.admitted, "TauWeb.Dispatch.disposition_names_own_unresolved_calls") },
  { decls := ["TauWeb.Dispatch.disposition_names_at_least_one_call"], events := noCallEvents },
  { decls := ["TauWeb.Dispatch.disposition_names_every_call_unresolved"],
    events := settledCallEvents },
  { decls := ["TauWeb.Dispatch.replacement_in_force"], events := replacementEvents,
    pair := some (.refused, "TauWeb.Dispatch.replaced_continuation_dispatched_without_guard") },
  { decls := ["TauWeb.Dispatch.replaced_continuation_dispatched_without_guard"],
    events := replacementEvents, params := reachStillUnresolved,
    pair := some (.admitted, "TauWeb.Dispatch.replacement_in_force") },
  { decls := ["TauWeb.Dispatch.replayed_invalid_disposition_means_nothing"],
    events := replayEvents, start := replayStart },
  { decls := ["TauWeb.Dispatch.evidence_after_disposition_changes_nothing"],
    events := evidenceAfterEvents },
  { decls := ["TauWeb.Dispatch.reset_without_rescue_refused"], events := strayResetEvents,
    pair := some (.refused, "TauWeb.Dispatch.reset_without_rescue_admitted") },
  { decls := ["TauWeb.Dispatch.reset_without_rescue_admitted"], events := strayResetEvents,
    params := anyResetReinstalls,
    pair := some (.admitted, "TauWeb.Dispatch.reset_without_rescue_refused") },
  { decls := ["TauWeb.Dispatch.spent_activation_not_counted"], events := [],
    segments := [(farDone, spentActivationStartEvents),
                 (activationNotConfirmed, spentActivationReadEvents), (farDone, freshActivationEvents)],
    pair := some (.refused, "TauWeb.Dispatch.spent_activation_counted_without_guard") },
  { decls := ["TauWeb.Dispatch.spent_activation_counted_without_guard"], events := [],
    params := staleActivationCounts,
    segments := [(farDone, spentActivationStartEvents),
                 (activationNotConfirmed, spentActivationReadEvents), (farDone, freshActivationEvents)],
    pair := some (.admitted, "TauWeb.Dispatch.spent_activation_not_counted") },
  { decls := ["TauWeb.Dispatch.preparation_keeps_restriction"], events := preparationEvents,
    pair := some (.refused, "TauWeb.Dispatch.preparation_lifts_restriction_without_guard") },
  { decls := ["TauWeb.Dispatch.preparation_lifts_restriction_without_guard"],
    events := preparationEvents, params := lapseFirstOperation,
    pair := some (.admitted, "TauWeb.Dispatch.preparation_keeps_restriction") },
  { decls := ["TauWeb.Dispatch.reinstall_does_not_refuse_key_registration"],
    events := reinstallStandingEvents },
  { decls := ["TauWeb.Dispatch.activation_before_disposition_not_counted"],
    events := earlierActivationEvents },
  { decls := ["TauWeb.Dispatch.activation_under_replaced_disposition_not_counted"],
    events := replacedActivationEvents },
  { decls := ["TauWeb.Dispatch.return_to_rescue_trace"], events := returnToRescueEvents },
  { decls := ["TauWeb.Dispatch.reset_waits_for_other_commands"], events := rescueCommandEvents },
  { decls := ["TauWeb.Dispatch.ceremony_trace"], events := ceremonyEvents },
  { decls := ["TauWeb.Dispatch.deleted_command_refused"], events := deletedCommandEvents, pair := some (.refused, "TauWeb.Dispatch.deleted_command_admitted") },
  { decls := ["TauWeb.Dispatch.deleted_command_admitted"], events := deletedCommandEvents, params := { TauWeb.Dispatch.current with deletionContact := false }, pair := some (.admitted, "TauWeb.Dispatch.deleted_command_refused") },
  { decls := ["TauWeb.Dispatch.deleted_reboot_refused"], events := deletedRebootEvents,
    pair := some (.refused, "TauWeb.Dispatch.deleted_reboot_admitted") },
  { decls := ["TauWeb.Dispatch.deleted_reboot_admitted"], events := deletedRebootEvents,
    params := { TauWeb.Dispatch.current with deletionContact := false },
    pair := some (.admitted, "TauWeb.Dispatch.deleted_reboot_refused") },
  { decls := ["TauWeb.Dispatch.deleted_collection_refused"], events := deletedCollectionEvents, pair := some (.refused, "TauWeb.Dispatch.deleted_collection_admitted") },
  { decls := ["TauWeb.Dispatch.deleted_collection_admitted"], events := deletedCollectionEvents, params := { TauWeb.Dispatch.current with deletionContact := false }, pair := some (.admitted, "TauWeb.Dispatch.deleted_collection_refused") },
  { decls := ["TauWeb.Dispatch.reused_connection_refused"], events := betweenCollectionsEvents, pair := some (.refused, "TauWeb.Dispatch.reused_connection_admitted") },
  { decls := ["TauWeb.Dispatch.reused_connection_admitted"], events := betweenCollectionsEvents, params := { TauWeb.Dispatch.current with deletionContact := false }, pair := some (.admitted, "TauWeb.Dispatch.reused_connection_refused") },
  { decls := ["TauWeb.Dispatch.opening_command_refused"], events := openingDeletionEvents execRequest approvalExec, pair := some (.refused, "TauWeb.Dispatch.opening_command_admitted") },
  { decls := ["TauWeb.Dispatch.opening_command_admitted"], events := openingDeletionEvents execRequest approvalExec, params := { TauWeb.Dispatch.current with deletionContact := false }, pair := some (.admitted, "TauWeb.Dispatch.opening_command_refused") },
  { decls := ["TauWeb.Dispatch.opening_collection_refused"], events := openingDeletionEvents collectionRequest approvalRead, pair := some (.refused, "TauWeb.Dispatch.opening_collection_admitted") },
  { decls := ["TauWeb.Dispatch.opening_collection_admitted"], events := openingDeletionEvents collectionRequest approvalRead, params := { TauWeb.Dispatch.current with deletionContact := false }, pair := some (.admitted, "TauWeb.Dispatch.opening_collection_refused") },
  { decls := ["TauWeb.Dispatch.deletion_keeps_uncertainty"], events := deletionUncertaintyEvents },
  { decls := ["TauWeb.Dispatch.failed_deletion_append_progress"], events := failedDeletionEvents, params := { TauWeb.Dispatch.current with durableBeforeApply := true } },
  { decls := ["TauWeb.Dispatch.deletion_append_refused"], events := deletionAppendEvents,
    pair := some (.refused, "TauWeb.Dispatch.deletion_append_admitted") },
  { decls := ["TauWeb.Dispatch.deletion_append_admitted"], events := deletionAppendEvents,
    params := { TauWeb.Dispatch.current with durableBeforeApply := false },
    pair := some (.admitted, "TauWeb.Dispatch.deletion_append_refused") },
  { decls := ["TauWeb.Dispatch.deleted_vendor_read_authority"], events := vendorReadEvents },
  { decls := ["TauWeb.Dispatch.connection_progress"], events := openingProgressEvents },
  { decls := ["TauWeb.Dispatch.replayed_connection_refused"], events := replayedConnectionEvents, pair := some (.refused, "TauWeb.Dispatch.replayed_connection_admitted") },
  { decls := ["TauWeb.Dispatch.replayed_connection_admitted"], events := replayedConnectionEvents, params := { TauWeb.Dispatch.current with pendingCleared := false }, pair := some (.admitted, "TauWeb.Dispatch.replayed_connection_refused") },
  { decls := ["TauWeb.Dispatch.closed_connection_refused"], events := closedConnectionEvents, pair := some (.refused, "TauWeb.Dispatch.closed_connection_admitted") },
  { decls := ["TauWeb.Dispatch.closed_connection_admitted"], events := closedConnectionEvents, params := { TauWeb.Dispatch.current with pendingCleared := false }, pair := some (.admitted, "TauWeb.Dispatch.closed_connection_refused") },
  { decls := ["TauWeb.Dispatch.deleted_index_refused"], events := deletedIndexEvents, pair := some (.refused, "TauWeb.Dispatch.deleted_index_admitted") },
  { decls := ["TauWeb.Dispatch.deleted_index_admitted"], events := deletedIndexEvents, params := { TauWeb.Dispatch.current with deletionContact := false }, pair := some (.admitted, "TauWeb.Dispatch.deleted_index_refused") },
  { decls := ["TauWeb.Dispatch.missing_contact_refused"], events := missingContactEvents, start := missingContactStart, pair := some (.refused, "TauWeb.Dispatch.missing_contact_admitted") },
  { decls := ["TauWeb.Dispatch.missing_contact_admitted"], events := missingContactEvents, start := missingContactStart, params := { TauWeb.Dispatch.current with deletionContact := false }, pair := some (.admitted, "TauWeb.Dispatch.missing_contact_refused") },
  { decls := ["TauWeb.Dispatch.same_entry_contact_preserved"], events := siblingContactEvents, start := siblingContactStart, params := { TauWeb.Dispatch.current with deletionContact := true } },
  { decls := ["TauWeb.Dispatch.sibling_connection_progress"], events := siblingConnectionEvents, params := { TauWeb.Dispatch.current with pendingCleared := true } } ]

def enumeration : List Trace :=
  (TauWeb.Dispatch.tracesUpTo TauWeb.Dispatch.bound).map fun es =>
    { decls := ["TauWeb.Dispatch.bounded"], events := es }

def module : Module :=
  let boundDecl := "TauWeb.Dispatch.bound"
  let bound := Json.mkObj [
    ("declaration", boundDecl), ("events", toJson TauWeb.Dispatch.bound),
    ("alphabet", Json.arr
      (TauWeb.Dispatch.alphabet.map (eventJson farDone.external)).toArray),
    ("start", knowledgeJson TauWeb.Dispatch.current TauWeb.Dispatch.init)]
  let traces := witnesses ++ enumeration
  { name := "dispatch", ns := `TauWeb.Dispatch,
    text := fileText "dispatch" `TauWeb.Dispatch bound (witnesses.map (·.json))
      (enumeration.map (·.json)),
    named := traces.flatMap (·.decls),
    refs := boundDecl :: traces.filterMap fun t => t.pair.map (·.2) }

end Dispatch

/-! ## The host-pin lifecycle, in `SEC-11`'s and `CHN-R1`'s vocabulary -/

namespace Pins

-- The clashing names of TauWeb.Allocation, opened above, are qualified here on purpose.
open TauWeb.Pins hiding Entry Event Params current init start step run bound alphabet tracesOf
  tracesUpTo

def systemName : System → String
  | .rescue => "rescue"
  | .installed => "installed"

def sourceName : Source → String
  | .rescueLast => "rescue_last"
  | .readyToReset => "ready_to_reset"
  | .attest _ => "attest"
  | .published => "published"
  | .modelText => "model_text"

def haltName : Halt → String
  | .noPin => "no_pin"
  | .mismatch => "mismatch"
  | .confirmsReset => "confirms_reset"

/-- What a pin is held per, as `CHN-R1` words it: the rescue pin is "per boot, not per machine",
and the installed system's keys are "generated there, per machine". -/
def perJson : Per → List (String × Json)
  | .boot n => [("per", "boot"), ("boot", toJson n)]
  | .machine => [("per", "machine")]

/-- A host-key set is a list of symbolic fingerprint ordinals, never key material. -/
def pinJson (pin : Pin) : Json :=
  Json.mkObj ([("entry", toJson pin.entry)] ++ perJson pin.per ++
              [("keys", toJson pin.keys), ("source", Json.str (sourceName pin.source)),
               ("installation", toJson pin.installation)] ++
              match pin.source with
              | .attest author => [("author", toJson author)]
              | _ => [])

/-- A reset as the harness journals it: the entry, the system it resets into, and the pin the
intent named as its expected next pin, where it named one (`STA-20b`). -/
def awaitedJson (a : TauWeb.Pins.Awaited) : Json :=
  Json.mkObj [("entry", toJson a.entry), ("into", Json.str (systemName a.into)),
              ("expects", match a.expect with | some x => toJson x | none => Json.null)]

def confirmedJson (x : TauWeb.Pins.Entry × System) : Json :=
  Json.mkObj [("entry", toJson x.1), ("into", Json.str (systemName x.2))]

def sessionJson (s : Session) : Json :=
  Json.mkObj [("entry", toJson s.entry), ("system", Json.str (systemName s.system)),
              ("boot", toJson s.boot), ("installation", toJson s.installation),
              ("presented", toJson s.keys), ("pin", pinJson s.pin)]

def groupsJsonAux (seen : List (TauWeb.Pins.Entry × Nat)) :
    List PublicationGroup → List Json
  | [] => []
  | g :: gs =>
    let n := (seen.lookup g.entry).getD 0
    Json.mkObj [("entry", toJson g.entry), ("installation", toJson n),
                ("observations", toJson g.observations.reverse)] ::
      groupsJsonAux ((g.entry, n + 1) :: seen) gs

def groupsJson (groups : List PublicationGroup) : Json :=
  Json.arr (groupsJsonAux [] groups.reverse).toArray

def haltedJson (h : Halted) : Json :=
  Json.mkObj [("entry", toJson h.entry), ("system", Json.str (systemName h.system)),
              ("presented", toJson h.keys), ("reason", Json.str (haltName h.reason))]

/-- The approved entries the harness knows anything about, oldest first, so that what is read
per entry — the snapshot, the boot — is read over those and not over an association list whose
older entries a lookup never reaches. -/
def entriesOf (k : Knowledge) : List TauWeb.Pins.Entry :=
  (k.pins.map (·.entry) ++ k.snapshot.map (·.1) ++ k.boot.map (·.1) ++ k.awaiting.map (·.entry) ++
    k.publicationGroups.map (·.entry) ++ k.installedGeneration.map (·.1) ++ k.pendingReinstall ++ k.pendingVerification ++
    k.confirmed.map (·.1) ++ k.sessions.map (·.entry) ++
    k.halts.map (·.entry) ++ k.consumed).reverse.eraseDups

/-- The machine an event names, if it names one. -/
def eventEntry : TauWeb.Pins.Event → Option TauWeb.Pins.Entry
  | .reset m _ | .rescueLast m _ | .readyToReset m _ | .attest m _ _ _ _
  | .published m _ _ | .reinstall m | .restore m | .verify m _ _ _ | .claim m _ _
  | .connect m _ _ => some m
  | .restart => none

/-- The machines a trace names: those in the knowledge it starts from and those any of its events
names, so that `planted_senders` lets a replayer judge an author at the step the event arrives,
before anything about that machine is journaled. -/
def namedBy (k : Knowledge) (es : List TauWeb.Pins.Event) : List TauWeb.Pins.Entry :=
  (entriesOf k ++ es.filterMap eventEntry).eraseDups

/-- The projection of harness knowledge: the pins and what they admitted, in `SEC-11`'s,
`CHN-R1`'s and `ARC-43`'s vocabulary. Nothing of the companion's `Knowledge` beyond it, and never
external state: `snapshot` is what the vendor's field showed when it was read, not what the
machine is running, and a session's `keys` is what the far sshd presented. `planted_senders`
covers exactly `named`, fixed before the trace runs, in that order at every step. -/
def knowledgeJson (k : Knowledge) (named : List TauWeb.Pins.Entry) : Json :=
  Json.mkObj [
    ("consumed_introductions", toJson k.consumed.reverse),
    ("planted_senders", Json.arr (named.map fun m =>
      Json.mkObj [("entry", toJson m), ("sender", toJson (plantedSender m))]).toArray),
    ("pins", Json.arr (k.pins.reverse.map pinJson).toArray),
    ("publication_groups", groupsJson k.publicationGroups),
    ("current_installations", Json.arr ((entriesOf k).map fun m =>
      Json.mkObj [("entry", toJson m), ("installation", toJson (installationOf k m))]).toArray),
    ("pending_reinstall", toJson k.pendingReinstall.reverse),
    ("pending_verification", toJson k.pendingVerification.reverse),
    ("snapshot", Json.arr ((entriesOf k).filterMap fun m =>
      (k.snapshot.lookup m).map fun f =>
        Json.mkObj [("entry", toJson m),
                    ("keys", match f with | some x => toJson x | none => Json.null)]).toArray),
    ("boot", Json.arr ((entriesOf k).map fun m =>
      Json.mkObj [("entry", toJson m), ("boot", toJson (bootOf k m))]).toArray),
    ("awaiting", Json.arr (k.awaiting.reverse.map awaitedJson).toArray),
    ("confirmed", Json.arr (k.confirmed.reverse.map confirmedJson).toArray),
    ("sessions", Json.arr (k.sessions.reverse.map sessionJson).toArray),
    ("halts", Json.arr (k.halts.reverse.map haltedJson).toArray) ]

/-- An event's provenance is ADR-0032's closed vocabulary; `source` beside it, on the
events that offer a pin, is `ARC-43`'s admission source, which is what `admits` reads. -/
def eventJson : TauWeb.Pins.Event → Json
  | .reset m into => Json.mkObj [
      ("kind", "reset"), ("provenance", "operator act"),
      ("entry", toJson m), ("into", Json.str (systemName into))]
  | .rescueLast m keys => Json.mkObj [
      ("kind", "rescue_last"), ("provenance", "adapter observation"), ("source", "rescue_last"),
      ("entry", toJson m),
      ("keys", match keys with | some f => toJson f | none => Json.null)]
  | .readyToReset m f => Json.mkObj [
      ("kind", "ready_to_reset"), ("provenance", "adapter observation"),
      ("source", "ready_to_reset"), ("entry", toJson m), ("keys", toJson f)]
  | .attest m pr f author durable => Json.mkObj (
      [("kind", Json.str "attest"), ("provenance", Json.str "adapter observation"), ("source", Json.str "attest"),
       ("entry", toJson m), ("keys", toJson f), ("author", toJson author),
       ("append", Json.mkObj [("provenance", "storage outcome of an append"),
                              ("durable", toJson durable)])] ++ perJson pr)
  | .published m pr keys => Json.mkObj (
      [("kind", Json.str "published"), ("provenance", Json.str "adapter observation"),
       ("source", Json.str "published"), ("entry", toJson m), ("keys", toJson keys)] ++ perJson pr)
  | .reinstall m => Json.mkObj [
      ("kind", "reinstall"), ("provenance", "operator act"), ("entry", toJson m)]
  | .restore m => Json.mkObj [
      ("kind", "restore"), ("provenance", "import or restore"), ("entry", toJson m)]
  | .verify m keys authorized durable => Json.mkObj [
      ("kind", "verify"), ("provenance", "adapter observation"), ("entry", toJson m),
      ("keys", match keys with | some f => toJson f | none => Json.null),
      ("authorized", toJson authorized),
      ("append", Json.mkObj [("provenance", "storage outcome of an append"),
                             ("durable", toJson durable)])]
  | .restart => Json.mkObj [("kind", "restart"), ("provenance", "crash")]
  | .claim m pr f => Json.mkObj (
      [("kind", Json.str "claim"), ("provenance", Json.str "model request"),
       ("source", Json.str "model_text"), ("entry", toJson m)] ++ perJson pr ++
      [("keys", toJson f)])
  | .connect m sys keys => Json.mkObj [
      ("kind", "connect"), ("provenance", "adapter observation"), ("entry", toJson m),
      ("system", Json.str (systemName sys)), ("presents", toJson keys)]

/-- One step: the event, what the harness did with it, and the projection after. -/
def stepJson (p : TauWeb.Pins.Params) (k : Knowledge) (e : TauWeb.Pins.Event)
    (named : List TauWeb.Pins.Entry) : Json × Knowledge :=
  let k' := TauWeb.Pins.step p k e
  let outcome := match e with
    | .reset m _ => [("boot", toJson (bootOf k' m))]
    | .restore m | .verify m _ _ _ =>
      [("verification_pending", toJson (k'.pendingVerification.contains m)),
       ("retry_available", toJson (retryAvailable p k' m))]
    | .restart => [("replayed", toJson true)]
    | .attest m _ _ _ _ =>
      [("pinned", toJson (decide (k.pins.length < k'.pins.length))),
       ("consumed", toJson (k'.consumed.contains m))]
    | .published _ _ _ | .rescueLast _ _ | .readyToReset _ _ | .claim _ _ _ =>
      [("pinned", toJson (decide (k.pins.length < k'.pins.length)))]
    | .reinstall m => [("pending", toJson (k'.pendingReinstall.contains m))]
    | .connect m sys keys =>
      match TauWeb.Pins.check k m sys keys with
      | .admitted _ => [("check", Json.str "admitted")]
      | .halted h => [("check", Json.str "halted"), ("halt", Json.str (haltName h))]
  (Json.mkObj ([("event", eventJson e)] ++ outcome ++ [("knowledge", knowledgeJson k' named)]),
   k')

structure Trace where
  decls : List String
  events : List TauWeb.Pins.Event
  params : TauWeb.Pins.Params := TauWeb.Pins.current
  /-- The witnesses run from nothing known; the enumeration from `TauWeb.Pins.start`. -/
  start : Knowledge := TauWeb.Pins.init
  /-- A refused-and-admitted pair: this side, and the declaration of the other. -/
  pair : Option (Side × String) := none

def assumptionsJson (p : TauWeb.Pins.Params) : Json :=
  Json.mkObj [("sourceAdmitsPin", toJson p.sourceAdmitsPin),
    ("attestAuthorMatches", toJson p.attestAuthorMatches),
    ("attestSingleUse", toJson p.attestSingleUse), ("attestDurable", toJson p.attestDurable),
    ("attestFirstContact", toJson p.attestFirstContact),
    ("publishedComplete", toJson p.publishedComplete),
    ("publishedFresh", toJson p.publishedFresh),
    ("publishedWithin", toJson p.publishedWithin),
    ("reinstallRetiresPin", toJson p.reinstallRetiresPin),
    ("installedFirstContact", toJson p.installedFirstContact),
    ("readyAfterReinstallFresh", toJson p.readyAfterReinstallFresh),
    ("restoreBeforeContact", toJson p.restoreBeforeContact),
    ("restoreReadAuthorized", toJson p.restoreReadAuthorized),
    ("restoreSavedPin", toJson p.restoreSavedPin),
    ("restoreEvidenceDurable", toJson p.restoreEvidenceDurable),
    ("senderAssociation", "planted sender ordinal equals machine entry; fixed across restart"),
    ("sealAuthor", "observed author after unwrap; cryptography assumed"),
    ("journalAppend", "successful append atomically persists machine, pins and consumed state; restart retains them"),
    ("window", "attest observations delivered during the browser introduction window"),
    ("publication", "observed vendor status response; all recorded observations, including incomplete and refused publications, and pending reinstall records persist across restart; ordinary publication and reinstall append failures remain outside this companion; verify carries read authorization, transport failure and atomic evidence/revalidation append outcome, with no committed evidence or contact release on failure; failed append records nothing and leaves knowledge unchanged, the pending hold stands across restart, and the next authorized read can still succeed; Restore starts with validated admitted pins/history; TLS, scan honesty, timing and integrated no-contact behavior remain outside")]

def Trace.json (t : Trace)
    (named : List TauWeb.Pins.Entry := namedBy t.start t.events) : Json :=
  let steps := (t.events.foldl
    (fun (acc, k) e => let (j, k') := stepJson t.params k e named; (acc.push j, k'))
    (#[], t.start)).1
  traceJson t.decls (assumptionsJson t.params) t.pair (knowledgeJson t.start named) steps

def witnesses : List Trace := [
  { decls := ["TauWeb.Pins.restore_failed_conflict_stays_withheld"], events := restoreFailedConflictEvents },
  { decls := ["TauWeb.Pins.restore_failed_append_retry_admits"], events := restoreFailedAppendRetryEvents publishedKeys },
  { decls := ["TauWeb.Pins.restore_failed_append_retry_admits"], events := restoreFailedAppendRetryEvents [999] },
  { decls := ["TauWeb.Pins.restore_waiting_refused"], events := restoreWaitingEvents,
    params := TauWeb.Pins.current, pair := some (.refused, "TauWeb.Pins.restore_waiting_admitted_without_guard") },
  { decls := ["TauWeb.Pins.restore_waiting_admitted_without_guard"], events := restoreWaitingEvents,
    params := { TauWeb.Pins.current with restoreBeforeContact := false }, pair := some (.admitted, "TauWeb.Pins.restore_waiting_refused") },
  { decls := ["TauWeb.Pins.restore_contradiction_refused"], events := restoreContradictionEvents,
    params := TauWeb.Pins.current, pair := some (.refused, "TauWeb.Pins.restore_contradiction_admitted_without_guard") },
  { decls := ["TauWeb.Pins.restore_contradiction_admitted_without_guard"], events := restoreContradictionEvents,
    params := { TauWeb.Pins.current with publishedWithin := false }, pair := some (.admitted, "TauWeb.Pins.restore_contradiction_refused") },
  { decls := ["TauWeb.Pins.restore_unauthorized_read_refused"], events := restoreUnauthorizedEvents,
    params := TauWeb.Pins.current, pair := some (.refused, "TauWeb.Pins.restore_unauthorized_read_admitted_without_guard") },
  { decls := ["TauWeb.Pins.restore_unauthorized_read_admitted_without_guard"], events := restoreUnauthorizedEvents,
    params := { TauWeb.Pins.current with restoreReadAuthorized := false }, pair := some (.admitted, "TauWeb.Pins.restore_unauthorized_read_refused") },
  { decls := ["TauWeb.Pins.restore_failed_append_refused"], events := restoreFailedAppendEvents,
    params := TauWeb.Pins.current, pair := some (.refused, "TauWeb.Pins.restore_failed_append_admitted_without_guard") },
  { decls := ["TauWeb.Pins.restore_failed_append_admitted_without_guard"], events := restoreFailedAppendEvents,
    params := { TauWeb.Pins.current with restoreEvidenceDurable := false }, pair := some (.admitted, "TauWeb.Pins.restore_failed_append_refused") },
  { decls := ["TauWeb.Pins.restore_different_set_refused"], events := restoreDifferentEvents,
    params := { TauWeb.Pins.current with publishedWithin := false }, pair := some (.refused, "TauWeb.Pins.restore_different_set_admitted_without_guard") },
  { decls := ["TauWeb.Pins.restore_different_set_admitted_without_guard"], events := restoreDifferentEvents,
    params := { TauWeb.Pins.current with publishedWithin := false, restoreSavedPin := false }, pair := some (.admitted, "TauWeb.Pins.restore_different_set_refused") },
  { decls := ["TauWeb.Pins.restore_retry_after_failure_admits"], events := restoreRetryEvents },
  { decls := ["TauWeb.Pins.restore_partial_retry_admits"], events := restorePartialEvents },
  { decls := ["TauWeb.Pins.restore_prior_contradiction_refused"], events := restorePriorContradictionEvents },
  { decls := ["TauWeb.Pins.restore_contradiction_withdraws_retry"], events := restoreContradictionEvents.take 3 },
  { decls := ["TauWeb.Pins.restore_contradiction_retry_offered_without_guard"], events := restoreContradictionEvents.take 3,
    params := { TauWeb.Pins.current with publishedWithin := false } },
  { decls := ["TauWeb.Pins.restore_complete_mismatch_refused"], events := restoreMismatchEvents },
  { decls := ["TauWeb.Pins.restore_retired_pin_refused"], events := restoreRetiredEvents },

  { decls := ["TauWeb.Pins.kept_root_keys_after_reinstall_refused"], events := keptRootEvents,
    pair := some (.refused, "TauWeb.Pins.kept_root_keys_pinned_without_guard") },
  { decls := ["TauWeb.Pins.kept_root_keys_pinned_without_guard"], events := keptRootEvents,
    params := staleReadyAllowed, pair := some (.admitted, "TauWeb.Pins.kept_root_keys_after_reinstall_refused") },
  { decls := ["TauWeb.Pins.observed_keys_after_reinstall_refused"], events := observedRootEvents,
    pair := some (.refused, "TauWeb.Pins.observed_keys_pinned_without_guard") },
  { decls := ["TauWeb.Pins.observed_keys_pinned_without_guard"], events := observedRootEvents,
    params := staleReadyAllowed, pair := some (.admitted, "TauWeb.Pins.observed_keys_after_reinstall_refused") },
  { decls := ["TauWeb.Pins.pin_ceremony_trace"], events := ceremonyEvents },
  { decls := ["TauWeb.Pins.rescue_pin_not_reused_across_boots"], events := reuseEvents },
  { decls := ["TauWeb.Pins.reordered_rescue_refused"], events := rescueReorderedEvents },
  { decls := ["TauWeb.Pins.empty_fresh_rescue_refused"], events := rescueEmptyFreshEvents },
  { decls := ["TauWeb.Pins.overlapping_rescue_refused"], events := rescueOverlappingEvents },
  { decls := ["TauWeb.Pins.recorded_empty_rescue_admitted"], events := recordedEmptyRescueEvents },
  { decls := ["TauWeb.Pins.unread_rescue_baseline_refused"], events := unreadRescueEvents },
  { decls := ["TauWeb.Pins.connection_before_fill_refused"], events := beforeFillEvents },
  { decls := ["TauWeb.Pins.installed_pin_from_model_text_refused"], events := modelTextEvents,
    pair := some (.refused, "TauWeb.Pins.installed_pin_from_model_text_admitted") },
  { decls := ["TauWeb.Pins.installed_pin_from_model_text_admitted"], events := modelTextEvents,
    params := anySource,
    pair := some (.admitted, "TauWeb.Pins.installed_pin_from_model_text_refused") },
  { decls := ["TauWeb.Pins.pin_halt_is_confirmation"], events := resumeProbeEvents },
  { decls := ["TauWeb.Pins.other_machine_pin_refused"], events := otherMachineEvents },
  { decls := ["TauWeb.Pins.mismatched_key_halts"], events := mismatchEvents },
  { decls := ["TauWeb.Pins.attest_admits_and_connects"], events := attestEvents },
  { decls := ["TauWeb.Pins.wrong_author_refused"], events := wrongAuthorEvents,
    pair := some (.refused, "TauWeb.Pins.wrong_author_admitted") },
  { decls := ["TauWeb.Pins.wrong_author_admitted"], events := wrongAuthorEvents,
    params := anyAuthor, pair := some (.admitted, "TauWeb.Pins.wrong_author_refused") },
  { decls := ["TauWeb.Pins.wrong_author_then_valid"], events := wrongThenValidEvents },
  { decls := ["TauWeb.Pins.attest_rescue_refused"], events := attestRescueEvents,
    params := { TauWeb.Pins.current with sourceAdmitsPin := true } },
  { decls := ["TauWeb.Pins.repeat_attest_refused"], events := repeatAttestEvents,
    params := laterAttest, pair := some (.refused, "TauWeb.Pins.repeat_attest_admitted") },
  { decls := ["TauWeb.Pins.repeat_attest_admitted"], events := repeatAttestEvents,
    params := repeatAttest, pair := some (.admitted, "TauWeb.Pins.repeat_attest_refused") },
  { decls := ["TauWeb.Pins.attest_per_machine"], events := independentAttestEvents },
  { decls := ["TauWeb.Pins.failed_attest_refused"], events := failedAttestEvents,
    pair := some (.refused, "TauWeb.Pins.failed_attest_admitted") },
  { decls := ["TauWeb.Pins.failed_attest_admitted"], events := failedAttestEvents,
    params := volatileAttest, pair := some (.admitted, "TauWeb.Pins.failed_attest_refused") },
  { decls := ["TauWeb.Pins.failed_append_then_valid"], events := failedThenValidEvents },
  { decls := ["TauWeb.Pins.attest_after_job_pin_refused"], events := afterJobPinEvents,
    pair := some (.refused, "TauWeb.Pins.attest_after_job_pin_admitted") },
  { decls := ["TauWeb.Pins.attest_after_job_pin_admitted"], events := afterJobPinEvents,
    params := laterAttest, pair := some (.admitted, "TauWeb.Pins.attest_after_job_pin_refused") },
  { decls := ["TauWeb.Pins.published_source_admitted"], events := publishedEvents },
  { decls := ["TauWeb.Pins.published_rescue_refused"], events := publishedRescueEvents,
    pair := some (.refused, "TauWeb.Pins.published_rescue_admitted_without_source_guard") },
  { decls := ["TauWeb.Pins.published_rescue_admitted_without_source_guard"],
    events := publishedRescueEvents, params := anySource,
    pair := some (.admitted, "TauWeb.Pins.published_rescue_refused") },
  { decls := ["TauWeb.Pins.incomplete_publication_refused"], events := partialPublishedEvents,
    pair := some (.refused, "TauWeb.Pins.incomplete_publication_admitted_without_guard") },
  { decls := ["TauWeb.Pins.incomplete_publication_admitted_without_guard"],
    events := partialPublishedEvents, params := incompleteAllowed,
    pair := some (.admitted, "TauWeb.Pins.incomplete_publication_refused") },
  { decls := ["TauWeb.Pins.empty_publication_refused"], events := incompletePublishedEvents },
  { decls := ["TauWeb.Pins.partial_then_complete_admitted"], events := partialThenCompleteEvents },
  { decls := ["TauWeb.Pins.complete_contradiction_after_incomplete_refused"],
    events := partialThenDisjointEvents,
    pair := some (.refused, "TauWeb.Pins.complete_contradiction_admitted_without_guard") },
  { decls := ["TauWeb.Pins.complete_contradiction_admitted_without_guard"],
    events := partialThenDisjointEvents, params := contradictionAllowed,
    pair := some (.admitted, "TauWeb.Pins.complete_contradiction_after_incomplete_refused") },
  { decls := ["TauWeb.Pins.incomplete_history_refuses_after_reinstall_restart"],
    events := incompleteReinstallRestartEvents },
  { decls := ["TauWeb.Pins.older_incomplete_history_refuses"],
    events := olderIncompleteEvents },
  { decls := ["TauWeb.Pins.overlapping_publication_refused"], events := stalePublishedEvents,
    pair := some (.refused, "TauWeb.Pins.overlapping_publication_admitted_without_guard") },
  { decls := ["TauWeb.Pins.overlapping_publication_admitted_without_guard"],
    events := stalePublishedEvents, params := staleAllowed,
    pair := some (.admitted, "TauWeb.Pins.overlapping_publication_refused") },
  { decls := ["TauWeb.Pins.older_publication_still_refused_after_restart"],
    events := olderHistoryEvents },
  { decls := ["TauWeb.Pins.refused_complete_publication_remains_history"],
    events := refusedHistoryEvents },
  { decls := ["TauWeb.Pins.old_pin_refused_pending_reinstall"], events := reinstallPendingEvents,
    pair := some (.refused, "TauWeb.Pins.old_pin_admitted_without_reinstall_guard") },
  { decls := ["TauWeb.Pins.old_pin_admitted_without_reinstall_guard"],
    events := reinstallPendingEvents, params := oldPinRetained,
    pair := some (.admitted, "TauWeb.Pins.old_pin_refused_pending_reinstall") },
  { decls := ["TauWeb.Pins.old_pin_refused_after_pending_restart"],
    events := reinstallPendingRestartEvents,
    pair := some (.refused, "TauWeb.Pins.old_pin_admitted_after_restart_without_reinstall_guard") },
  { decls := ["TauWeb.Pins.old_pin_admitted_after_restart_without_reinstall_guard"],
    events := reinstallPendingRestartEvents, params := oldPinRetained,
    pair := some (.admitted, "TauWeb.Pins.old_pin_refused_after_pending_restart") },
  { decls := ["TauWeb.Pins.pending_restart_then_fresh_admitted"],
    events := reinstallRestartFreshEvents },
  { decls := ["TauWeb.Pins.pending_restart_per_machine"],
    events := reinstallRestartOtherMachineEvents },
  { decls := ["TauWeb.Pins.fresh_reinstall_admitted"], events := reinstallFreshEvents },
  { decls := ["TauWeb.Pins.publication_history_per_machine"], events := independentPublishedEvents },
  { decls := ["TauWeb.Pins.replacement_without_reinstall_refused"],
    events := replacedWithoutReinstallEvents,
    pair := some (.refused, "TauWeb.Pins.replacement_without_reinstall_admitted_without_guard") },
  { decls := ["TauWeb.Pins.replacement_without_reinstall_admitted_without_guard"],
    events := replacedWithoutReinstallEvents, params := replaceWithoutReinstall,
    pair := some (.admitted, "TauWeb.Pins.replacement_without_reinstall_refused") },
  { decls := ["TauWeb.Pins.job_pin_after_reinstall_admitted"], events := jobAfterReinstallEvents },
  { decls := ["TauWeb.Pins.unused_attest_after_reinstall_admitted"], events := attestAfterReinstallEvents },
  { decls := ["TauWeb.Pins.consumed_attest_after_reinstall_refused"], events := consumedAfterReinstallEvents },
  { decls := ["TauWeb.Pins.cross_source_replacement_refused"], events := jobReplacesPublishedEvents,
    pair := some (.refused, "TauWeb.Pins.cross_source_replacement_admitted_without_guard") },
  { decls := ["TauWeb.Pins.cross_source_replacement_admitted_without_guard"],
    events := jobReplacesPublishedEvents, params := genericReplacementAllowed,
    pair := some (.admitted, "TauWeb.Pins.cross_source_replacement_refused") },
  { decls := ["TauWeb.Pins.cross_source_after_reinstall_admitted"],
    events := jobAfterPublishedReinstallEvents },
  { decls := ["TauWeb.Pins.compact_history_keeps_boundary"], events := compactHistoryEvents },
  { decls := ["TauWeb.Pins.split_partial_completion_admitted"], events := splitPartialCompletionEvents },
  { decls := ["TauWeb.Pins.partial_polls_complete_after_restart"], events := multiPollCompletionEvents },
  { decls := ["TauWeb.Pins.refused_observation_blocks_later_installation"],
    events := refusedAcrossInstallationsEvents },
  { decls := ["TauWeb.Pins.duplicate_observation_does_not_restore_pin"],
    events := duplicateAfterReinstallEvents },
  { decls := ["TauWeb.Pins.historic_session_survives_reinstall"],
    events := historicSessionEvents },
  { decls := ["TauWeb.Pins.dedicated_reinstall_admitted"],
    events := dedicatedReinstallEvents },
  { decls := ["TauWeb.Pins.second_job_without_reinstall_refused"],
    events := secondJobWithoutReinstallEvents },
  { decls := ["TauWeb.Pins.earlier_job_exact_refused"],
    events := earlierJobExactEvents },
  { decls := ["TauWeb.Pins.earlier_job_overlap_refused"],
    events := earlierJobOverlapEvents },
  { decls := ["TauWeb.Pins.earlier_attest_overlap_refused"],
    events := earlierAttestOverlapEvents },
  { decls := ["TauWeb.Pins.older_job_after_restart_refused"],
    events := olderJobRestartEvents },
  { decls := ["TauWeb.Pins.other_machine_job_history_admitted"],
    events := otherMachineJobHistoryEvents },
  { decls := ["TauWeb.Pins.disjoint_after_job_admitted"],
    events := disjointAfterJobEvents } ]

def enumeration : List Trace :=
  (TauWeb.Pins.tracesUpTo TauWeb.Pins.bound).map fun es =>
    { decls := ["TauWeb.Pins.bounded"], events := es, start := TauWeb.Pins.start }

def module : Module :=
  let boundDecl := "TauWeb.Pins.bound"
  -- The header and every enumerated trace share the start-and-alphabet machine basis,
  -- including the empty trace. Observed authors never supply sender associations.
  let named := namedBy TauWeb.Pins.start TauWeb.Pins.alphabet
  let bound := Json.mkObj [
    ("declaration", boundDecl), ("events", toJson TauWeb.Pins.bound),
    ("alphabet", Json.arr (TauWeb.Pins.alphabet.map eventJson).toArray),
    ("start", knowledgeJson TauWeb.Pins.start named)]
  let traces := witnesses ++ enumeration
  { name := "pins", ns := `TauWeb.Pins,
    text := fileText "pins" `TauWeb.Pins bound (witnesses.map (·.json))
      (enumeration.map (·.json named)),
    named := traces.flatMap (·.decls),
    refs := boundDecl :: traces.filterMap fun t => t.pair.map (·.2) }

end Pins

/-! ## Processed session authority and its explicit Dispatch seam -/
namespace Authority
open TauWeb.Authority

def identityJson (i : TauWeb.Authority.Identity) : Json := Json.mkObj [
  ("incarnation", toJson i.incarnation), ("worker", toJson i.worker), ("session", toJson i.session)]
def limitsJson (l : Limits) : Json := Json.mkObj [
  ("key", toJson l.key), ("origin", toJson l.origin), ("cap", toJson l.cap), ("expiry", toJson l.expiry)]
def keyStateName : KeyState → String
  | .valid => "valid" | .uncertain => "uncertain" | .expired => "expired"
  | .exhausted => "exhausted" | .incompatible => "incompatible"
def keyJson (k : KeyEvidence) : Json := Json.mkObj [
  ("original", limitsJson k.original), ("state", keyStateName k.state),
  ("issuer_acceptance", toJson k.issuerAcceptance), ("authenticated_interval", toJson k.authenticatedInterval),
  ("evidenced_rates", toJson k.evidencedRates), ("monotonic_continuity", toJson k.monotonicContinuity),
  ("exact_arithmetic", toJson k.exactArithmetic), ("anchor_check", toJson k.anchorCheck),
  ("pair_check", toJson k.pairCheck), ("upper_before_expiry", toJson k.upperBeforeExpiry),
  ("allowance_established", toJson k.allowanceEstablished)]
def evidenceJson (e : Evidence) : Json := Json.mkObj [
  ("connected", toJson e.connected), ("scan_ready", toJson e.scanReady), ("safe_unsent", toJson e.safeUnsent),
  ("key", e.key.map keyJson |>.getD Json.null)]
def pathJson : Path → Json
  | .independent => Json.mkObj [("kind", "bring_your_own_or_local")]
  | .procured l => Json.mkObj [("kind", "procured"), ("original", limitsJson l)]
def workJson (work : Work) : Json := Json.mkObj [
  ("authority", identityJson work.who),
  ("request", Json.mkObj [("call", toJson work.request.call), ("target", Dispatch.targetJson work.request.target),
    ("operation", Dispatch.kindName work.request.kind), ("session", toJson work.request.session),
    ("read_route", if work.request.kind != .read then Json.null else if work.request.readRoute == .machine then "machine" else "vendor_evidence"),
    ("connection", toJson work.request.connection),
    ("facts", toJson work.request.facts), ("approved", Json.mkObj [("session", toJson work.approval.session),
      ("facts", toJson work.approval.facts), ("receipt_binding", work.approval.receiptBinding.map Dispatch.receiptBindingJson |>.getD Json.null)])])]
def issuedJson (i : Issued) : Json := Json.mkObj [("work", workJson i.work), ("resource", Dispatch.resourceJson i.resource)]
def verdictJson : TauWeb.Dispatch.Verdict → Json
  | .dispatched _ => Json.mkObj [("dispatch", "dispatched")]
  | .refused r => Json.mkObj [("dispatch", "refused"), ("reason", Dispatch.refusalJson r)]
def validationJson (v : Validation) : Json := Json.mkObj [
  ("work", workJson v.work), ("resource", Dispatch.resourceJson v.resource),
  ("revision", toJson v.revision), ("checked", verdictJson v.checked)]
def actorJson (a : Actor) : Json := Json.mkObj [
  ("authority", identityJson a.who), ("bound", toJson a.bound), ("path", pathJson a.path),
  ("interrupted", toJson a.interrupted), ("revision", toJson a.revision),
  ("validation", a.validation.map validationJson |>.getD Json.null), ("key_withheld", toJson a.keyWithheld), ("paused", toJson a.paused),
  ("sealed_terminal", toJson a.sealedTerminal), ("lost_key", toJson a.lostKey),
  ("renewal", toJson a.renewal), ("successor", a.successor.map limitsJson |>.getD Json.null),
  ("renewal_due", toJson a.renewalDue)]
def knowledgeJson (dp : TauWeb.Dispatch.Params) (w : TauWeb.Authority.World) : Json := Json.mkObj [
  ("dispatch", Dispatch.knowledgeJson dp w.dispatch), ("actors", toJson (w.actors.map actorJson)),
  ("fenced", toJson (w.fenced.map identityJson)), ("ended_sessions", toJson w.ended), ("locked", toJson w.locked),
  ("ceremony", toJson w.ceremony), ("ceremony_owed", toJson w.ceremonyOwed),
  ("issued", toJson (w.issued.map issuedJson)), ("published", toJson (w.published.map issuedJson))]
def candidateJson (c : Candidate) : Json := Json.mkObj [
  ("authority", identityJson c.who), ("bound", toJson c.bound), ("path", pathJson c.path),
  ("renewal", toJson c.renewal)]
def renewalJson (e : RenewalEvidence) : Json := Json.mkObj [
  ("same_terms", toJson e.sameTerms), ("clock_valid", toJson e.clockValid),
  ("resolved", toJson e.resolved), ("appended", toJson e.appended), ("minted", toJson e.minted)]
def reasonName : EndReason → String
  | .explicit => "explicit" | .replace => "replace" | .expiry => "expiry"
  | .capExhaustion => "cap_exhaustion" | .abandon => "abandon"
def pauseName : PauseReason → String
  | .discard => "discard" | .lock => "lock" | .pagehide => "pagehide_bfcache" | .reload => "reload" | .shutdown => "shutdown"
def localJson : Local → Json
  | .hide => Json.mkObj [("kind", "hide"), ("provenance", "processed lifecycle notification")]
  | .visible => Json.mkObj [("kind", "visible"), ("provenance", "processed lifecycle notification")]
  | .suspend i => Json.mkObj [("kind", "suspend"), ("provenance", "processed lifecycle notification"), ("authority", identityJson i)]
  | .invalidate i => Json.mkObj [("kind", "invalidate"), ("provenance", "adapter observation"), ("authority", identityJson i)]
  | .validate w e => Json.mkObj [("kind", "validate_continuation"), ("provenance", "adapter observation"), ("work", workJson w), ("evidence", evidenceJson e)]
  | .endSession i reason => Json.mkObj [("kind", "end_session"), ("provenance", "operator act"), ("authority", identityJson i), ("reason", reasonName reason)]
  | .replace => Json.mkObj [("kind", "replace_end"), ("provenance", "operator act")]
  | .pause r => Json.mkObj [("kind", "pause"), ("provenance", "processed lifecycle notification"), ("reason", pauseName r)]
  | .resume old incarnation ok => Json.mkObj [("kind", "resume"), ("provenance", "operator act"), ("old", identityJson old), ("incarnation", toJson incarnation), ("authorized", toJson ok)]
  | .sealTerminal who ok => Json.mkObj [("kind", "sealed_terminal"), ("provenance", "adapter observation"), ("authority", identityJson who), ("appended", toJson ok)]
  | .finishCeremony choice ok => Json.mkObj [("kind", "finish_ceremony"), ("provenance", "operator act"),
      ("completion", match choice with | .fullReentry _ => "full_reentry" | .skipped => "skipped"),
      ("same_seed", match choice with | .fullReentry same => toJson same | .skipped => Json.null),
      ("appended", toJson ok)]
  | .enterCeremony => Json.mkObj [("kind", "enter_ceremony"), ("provenance", "operator act")]
  | .unlock ok => Json.mkObj [("kind", "unlock"), ("provenance", "operator act"), ("authorized", toJson ok)]
  | .admit c ok => Json.mkObj [("kind", "fresh_admission"), ("provenance", "operator act"), ("candidate", candidateJson c), ("authorized", toJson ok)]
  | .grow i e ok => Json.mkObj [("kind", "grow_binding"), ("provenance", "operator act"), ("authority", identityJson i), ("entry", toJson e), ("authorized", toJson ok)]
  | .assessKey i k => Json.mkObj [("kind", "assess_key"), ("provenance", "adapter observation"), ("authority", identityJson i), ("evidence", keyJson k)]
  | .renew i s e => Json.mkObj [("kind", "renew_key"), ("provenance", "adapter observation"), ("authority", identityJson i), ("successor", limitsJson s), ("evidence", renewalJson e)]
def eventJson : TauWeb.Authority.Event → Json
  | .lifecycle l => localJson l
  | .request w e ok => Json.mkObj [("kind", "ordinary_request"), ("provenance", "model request"), ("work", workJson w), ("evidence", evidenceJson e), ("appended", toJson ok)]
  | .publish origin w e => Json.mkObj [("kind", "actionable_publication"), ("provenance", "harness publication"), ("origin", issuedJson origin), ("continuation", workJson w), ("evidence", evidenceJson e)]
  | .record r c => Json.mkObj [("kind", "received_record"), ("provenance", match r with | .disposition _ _ => "disposition" | _ => "adapter observation"),
      ("record", Dispatch.eventJson TauWeb.Dispatch.farDone.external r.event),
      ("custody", Json.mkObj [("authorized", toJson c.authorized), ("writer_owns_store", toJson c.writerOwnsStore), ("store_access", toJson c.storeAccess)])]
  | .replay => Json.mkObj [("kind", "replay"), ("provenance", "replay")]
def stepJson (p : TauWeb.Authority.Params) (dp : TauWeb.Dispatch.Params) (w : TauWeb.Authority.World) (e : TauWeb.Authority.Event) : Json × TauWeb.Authority.World :=
  let next := TauWeb.Authority.step p dp TauWeb.Dispatch.farDone.external w e
  let outcome := match e with
    | .request work ev _ =>
      let delegated := eligible p dp (boundary p w work ev) work ev
      [("authority_eligible", toJson delegated),
       ("sent", toJson (decide (next.dispatch.dispatched.length > w.dispatch.dispatched.length))),
       ("delegated_verdict", if delegated then next.dispatch.verdict.map verdictJson |>.getD Json.null else Json.null)]
    | .publish _ _ _ => [("published", toJson (decide (next.published.length > w.published.length)))]
    | .record _ _ => [("journal_changed", toJson (next.dispatch.journal != w.dispatch.journal))]
    | _ => []
  (Json.mkObj ([("event", eventJson e)] ++ outcome ++ [("knowledge", knowledgeJson dp next)]), next)

def assumptionsJson (p : TauWeb.Authority.Params) (dp : TauWeb.Dispatch.Params) : Json := Json.mkObj [
  ("executionFresh", toJson p.executionFresh), ("bindingSessionLifetime", toJson p.bindingSessionLifetime),
  ("resumeValidation", toJson p.resumeValidation), ("lostKeySticky", toJson p.lostKeySticky),
  ("ceremonyPending", toJson p.ceremonyPending), ("ceremonyCompletion", toJson p.ceremonyCompletion),
  ("ceremonyAppend", toJson p.ceremonyAppend), ("ceremonyRelease", toJson p.ceremonyRelease),
  ("ceremonyActive", toJson p.ceremonyActive), ("ceremonyUnlocked", toJson p.ceremonyUnlocked),
  ("sealUnlocked", toJson p.sealUnlocked),
  ("resumeAuthorized", toJson p.resumeAuthorized), ("resumeUnlocked", toJson p.resumeUnlocked),
  ("pauseRequired", toJson p.pauseRequired), ("resumeTerminal", toJson p.resumeTerminal), ("sealedTerminalRequired", toJson p.sealedTerminalRequired),
  ("endFence", toJson p.endFence), ("workerIdentity", toJson p.workerIdentity),
  ("requestSession", toJson p.requestSession), ("machineMembership", toJson p.machineMembership),
  ("growthExclusive", toJson p.growthExclusive), ("growthAvailable", toJson p.growthAvailable), ("requestOriginal", toJson p.requestOriginal),
  ("hidePreserves", toJson p.hidePreserves), ("ceremonyHideLocks", toJson p.ceremonyHideLocks),
  ("unsentContinuation", toJson p.unsentContinuation), ("validationTerminal", toJson p.validationTerminal), ("validationRequired", toJson p.validationRequired), ("validationMatches", toJson p.validationMatches),
  ("publicationDispatch", toJson p.publicationDispatch), ("publicationOrigin", toJson p.publicationOrigin), ("individualOnly", toJson p.individualOnly),
  ("exclusiveBinding", toJson p.exclusiveBinding), ("procuredEligibility", toJson p.procuredEligibility),
  ("scopedExpiry", toJson p.scopedExpiry), ("preserveKnowledge", toJson p.preserveKnowledge),
  ("renewalOnce", toJson p.renewalOnce), ("renewalAtExpiry", toJson p.renewalAtExpiry),
  ("renewalTerms", toJson p.renewalTerms), ("renewalFailureEnds", toJson p.renewalFailureEnds),
  ("dispatch", Dispatch.assumptionsJson dp),
  ("external_hypotheses", toJson (["single writer and current store custody", "processed-event ordering only",
    "operator admission and binding authorization", "symbolic identities; execution-name reuse is checked, not assumed away", "end represents stopped workers and closed channels",
    "current connection, scan and safe-unsent evidence", "full current issuer/clock/limits evidence including both discrepancy checks",
    "original-call to continuation correlation is an interface convention",
    "renewal availability, terms, clock, resolution, intent and successor evidence; no cap arithmetic or revocation"] : List String))]

structure Trace where
  declarations : List String
  events : List TauWeb.Authority.Event
  startState : TauWeb.Authority.World := initial
  params : TauWeb.Authority.Params := TauWeb.Authority.current
  dispatchParams : TauWeb.Dispatch.Params := TauWeb.Dispatch.current
  pair : Option (Side × String) := none

def named (short : String) : String := "TauWeb.Authority." ++ short

def paired (good bad : String) (events : List TauWeb.Authority.Event) (p : TauWeb.Authority.Params)
    (dp : TauWeb.Dispatch.Params := TauWeb.Dispatch.current)
    (startState : TauWeb.Authority.World := initial) : List Trace := [
  { declarations := [named good], events, startState, pair := some (.refused, named bad) },
  { declarations := [named bad], events, startState, params := p, dispatchParams := dp, pair := some (.admitted, named good) }]

def witnesses : List Trace :=
  paired "unauthorized_resume_refused" "unauthorized_resume_without_check" unauthorizedResumeEvents { TauWeb.Authority.current with resumeAuthorized := false } ++
  paired "locked_resume_refused" "locked_resume_without_check" lockedResumeEvents { TauWeb.Authority.current with resumeUnlocked := false } ++
  paired "fresh_actor_end_authority_refused" "fresh_actor_without_session_end" freshEndedRequest { TauWeb.Authority.current with endFence := false } TauWeb.Dispatch.current endedFreshActor ++
  paired "locked_ceremony_entry_refused" "locked_ceremony_entry_without_check" (lockedCeremonyEvents false) { TauWeb.Authority.current with ceremonyUnlocked := false } ++
  [{ declarations := [named "unlocked_ceremony_entry_progress"], events := lockedCeremonyEvents true }] ++
  paired "locked_seal_refused" "locked_seal_without_check" (lockedSealEvents false) { TauWeb.Authority.current with sealUnlocked := false } ++
  [{ declarations := [named "unlocked_seal_progress"], events := lockedSealEvents true }] ++
  paired "inactive_ceremony_completion_refused" "inactive_ceremony_without_guard" inactiveCompletionEvents { TauWeb.Authority.current with ceremonyActive := false } ++
  ([Completion.fullReentry true, .skipped].map fun c =>
    { declarations := [named "paid_ceremony_preserves_key_and_approval"], events := paidCeremonyEvents c }) ++
  paired "self_resume_refused" "self_resume_fences_without_check" reuseEvents { TauWeb.Authority.current with executionFresh := false } ++
  paired "execution_collision_refused" "execution_collision_without_check" (collisionEvents 2) { TauWeb.Authority.current with executionFresh := false } ++
  paired "retired_execution_refused" "retired_execution_without_check" (retiredReuseEvents 1) { TauWeb.Authority.current with executionFresh := false } ++
  paired "retired_admission_refused" "retired_admission_without_check" reusedAdmissionEvents { TauWeb.Authority.current with executionFresh := false } ++
  paired "fenced_binding_admission_refused" "fenced_binding_admission_without_check" fencedAdmissionEvents { TauWeb.Authority.current with bindingSessionLifetime := false } TauWeb.Dispatch.current fencedDormant ++
  paired "fenced_binding_growth_refused" "fenced_binding_growth_without_check" fencedGrowthEvents { TauWeb.Authority.current with bindingSessionLifetime := false } TauWeb.Dispatch.current fencedGrowthWorld ++
  paired "fresh_identity_end_refused" "fresh_identity_without_session_end" freshEndedEvents { TauWeb.Authority.current with endFence := false } TauWeb.Dispatch.current endedProjection ++
  paired "resume_validation_refused" "resume_without_validation_reset" unvalidatedResumeEvents { TauWeb.Authority.current with resumeValidation := false } ++
  paired "lost_key_second_resume_refused" "lost_key_second_resume_without_latch" (lostAgainEvents false) { TauWeb.Authority.current with lostKeySticky := false } ++
  ([Event.lifecycle .hide, .replay].flatMap fun e => paired "interrupted_ceremony_refused" "interrupted_ceremony_without_guard" (interruptedCeremonyEvents e) { TauWeb.Authority.current with ceremonyPending := false }) ++
  paired "completed_ceremony_progress" "completed_ceremony_without_release" (completedCeremonyEvents .skipped true) { TauWeb.Authority.current with ceremonyRelease := false } ++
  paired "failed_ceremony_append_refused" "failed_ceremony_append_without_guard" (completedCeremonyEvents .skipped false) { TauWeb.Authority.current with ceremonyAppend := false } ++
  paired "mismatched_ceremony_refused" "mismatched_ceremony_without_guard" (completedCeremonyEvents (.fullReentry false) true) { TauWeb.Authority.current with ceremonyCompletion := false } ++
  [ { declarations := [named "incarnation_retirement_keeps_binding"], events := overlapEvents },
    { declarations := [named "repeated_resume_retains_authority"], events := repeatedResumeEvents },
    { declarations := [named "fresh_resume_validation_progress"], events := validatedResumeEvents },
    { declarations := [named "sealed_key_repeated_resume_progress"], events := lostAgainEvents true },
    { declarations := [named "completed_ceremony_progress"], events := completedCeremonyEvents (.fullReentry true) true } ] ++
  ([PauseReason.lock, .pagehide, .reload, .shutdown, .discard].map fun r =>
    { declarations := [named "ceremony_pause_paths_refused"], events := interruptedCeremonyEvents (.lifecycle (.pause r)) }) ++
  paired "borrowed_session_refused" "borrowed_session_without_check" borrowedSessionEvents { TauWeb.Authority.current with requestSession := false } ++
  paired "unbound_entry_refused" "unbound_entry_without_check" unboundEvents { TauWeb.Authority.current with machineMembership := false } ++
  paired "live_entry_growth_refused" "live_entry_growth_without_check" contestedGrowthEvents { TauWeb.Authority.current with growthExclusive := false } ++
  paired "request_original_limits_refused" "request_original_limits_without_check" changedRequestLimitsEvents { TauWeb.Authority.current with requestOriginal := false } ++
  [ { declarations := [named "matching_session_bound_entry_progress"], events := matchingRequestEvents },
    { declarations := [named "free_entry_growth_progress"], events := freeGrowthEvents },
    { declarations := [named "request_unchanged_limits_progress"], events := originalRequestLimitsEvents } ] ++
  paired "paused_growth_refused" "paused_growth_without_check" (pausedGrowthEvents false) { TauWeb.Authority.current with growthAvailable := false } ++
  [{ declarations := [named "resumed_growth_progress"], events := pausedGrowthEvents true },
    { declarations := [named "unlocked_paused_growth_refused"], events := unlockedPausedGrowthEvents }] ++
  paired "issued_continuation_refused" "issued_continuation_without_guard" issuedContinuationEvents { TauWeb.Authority.current with unsentContinuation := false } ++
  paired "validation_terminal_ends" "validation_terminal_without_guard" (validationEndEvents .expired) { TauWeb.Authority.current with validationTerminal := false } ++
  paired "validation_terminal_ends" "validation_terminal_without_guard" (validationEndEvents .exhausted) { TauWeb.Authority.current with validationTerminal := false } ++
  paired "publication_barrier_refused" "publication_barrier_without_dispatch" publicationBarrierEvents { TauWeb.Authority.current with publicationDispatch := false } ++
  [ { declarations := [named "publication_after_durable_confirmation"], events := publicationReleasedEvents },
    { declarations := [named "unsafe_boundary_refused"], events := unsafeBoundaryEvents } ] ++
  paired "ended_refused" "ended_admitted_without_fence" endEvents { TauWeb.Authority.current with endFence := false } ++
  paired "late_publication_refused" "late_publication_without_fence" lateEvents { TauWeb.Authority.current with endFence := false } ++
  paired "stale_origin_refused" "stale_origin_transferred_without_guard" transferEvents { TauWeb.Authority.current with publicationOrigin := false } ++
  paired "stale_worker_refused" "stale_worker_without_guard" workerEvents { TauWeb.Authority.current with workerIdentity := false } ++
  paired "hidden_progress" "hide_ends_without_preservation" hideEvents { TauWeb.Authority.current with hidePreserves := false } ++
  paired "suspension_refused" "suspension_without_validation_guard" suspensionEvents { TauWeb.Authority.current with validationRequired := false } ++
  paired "wrong_continuation_refused" "wrong_continuation_without_match" wrongContinuationEvents { TauWeb.Authority.current with validationMatches := false } ++
  paired "live_predecessor_refuses_successor" "live_predecessor_without_exclusion" doubleBindingEvents { TauWeb.Authority.current with exclusiveBinding := false } ++
  paired "individual_end_keeps_sibling" "individual_end_global_without_guard" isolationEvents { TauWeb.Authority.current with individualOnly := false } ++
  paired "ceremony_hide_locks" "ceremony_hide_without_lock" ceremonyEvents { TauWeb.Authority.current with ceremonyHideLocks := false } ++
  paired "successor_barrier_refused" "successor_barrier_without_entry_key" seamEvents TauWeb.Authority.current { TauWeb.Dispatch.current with resourceKey := .call } ++
  paired "failed_confirmation_keeps_barrier" "failed_confirmation_without_durability" (settlementEvents false) TauWeb.Authority.current { TauWeb.Dispatch.current with durableBeforeApply := false } ++
  paired "validation_preserves_uncertainty" "fabricated_validation_settles_without_guard" seamPrefix { TauWeb.Authority.current with preserveKnowledge := false } ++
  paired "expired_session_ssh_refused" "expired_session_ssh_without_gate" expiryEvents { TauWeb.Authority.current with procuredEligibility := false } ++
  [{ declarations := [named "expired_session_ssh_refused"], events := renewingExpiryEvents }] ++
  ([KeyState.expired, .exhausted].map fun s =>
    { declarations := [named "validation_terminal_ends"], events := renewingValidationEndEvents s }) ++
  paired "superseded_key_refused" "superseded_key_without_check" supersededEvents { TauWeb.Authority.current with requestOriginal := false } ++
  paired "successor_requires_seal" "successor_seal_without_check" unsealedSuccessorEvents { TauWeb.Authority.current with sealedTerminalRequired := false } ++
  paired "third_key_refused" "third_key_without_check" thirdKeyEvents { TauWeb.Authority.current with renewalOnce := false } ++
  paired "early_renewal_refused" "early_renewal_without_check" earlyRenewalEvents { TauWeb.Authority.current with renewalAtExpiry := false } ++
  paired "failed_renewal_ends" "failed_renewal_without_end" failedRenewalEvents { TauWeb.Authority.current with renewalFailureEnds := false } ++
  (changedTermsCases.flatMap fun (s, ev) =>
    paired "changed_terms_renewal_ends" "changed_terms_renewal_without_check" (changedTermsEvents s ev) { TauWeb.Authority.current with renewalTerms := false }) ++
  (barredCases.map fun ev => { declarations := [named "barred_renewal_withholds"], events := barredRenewalEvents ev }) ++
  [ { declarations := [named "renewal_at_expiry_progress"], events := renewalEvents },
    { declarations := [named "barred_renewal_withholds"], events := barredRenewalEvents { renewalOk with resolved := false } ++
        renewalTail successorLimits renewalOk ++ [.request readA successorReady true] },
    { declarations := [named "cap_exhaustion_never_renews"], events := capRenewalEvents },
    { declarations := [named "superseded_cap_exhaustion_ends"], events := supersededCapEvents },
    { declarations := [named "held_key_expiry_ends"], events := unsealedExpiryEvents },
    { declarations := [named "held_key_expiry_ends"], events := lostKeyExpiryEvents },
    { declarations := [named "ended_session_cannot_renew"], events := endedRenewalEvents },
    { declarations := [named "renewing_repair_cannot_renew"], events := renewingChangedLimitsEvents },
    { declarations := [named "renewing_cap_end_cannot_repair"], events := renewingCapEvents },
    { declarations := [named "expired_key_cannot_repair"], events := expiredRepairEvents } ] ++
  paired "procured_expiry_keeps_independent_session" "expiry_spreads_without_scope" expiryIsolationEvents { TauWeb.Authority.current with scopedExpiry := false } ++
  paired "ordinary_append_failure_refused" "ordinary_append_failure_without_durability" failedIntentEvents TauWeb.Authority.current { TauWeb.Dispatch.current with durableBeforeApply := false } ++
  [ { declarations := [named "current_connection_and_scan_required"], events := readinessEvents },
    { declarations := [named "changed_dispatch_requires_current_validation"], events := holdChangeEvents } ] ++
  [ { declarations := [named "hidden_cross_session_approval_refused"], events := pendingEvents },
    { declarations := [named "validated_progress_and_publication"], events := validatedEvents },
    { declarations := [named "invalidation_requires_new_validation"], events := invalidatedEvents },
    { declarations := [named "unsafe_validation_refused"], events := unsafeEvents },
    { declarations := [named "validation_and_readmission_cannot_revive"], events := endedValidationEvents },
    { declarations := [named "bound_growth_preserves_applicable_approval"], events := growthEvents },
    { declarations := [named "durable_confirmation_opens_successor"], events := settlementEvents true },
    { declarations := [named "historical_record_without_revival"], events := historicalEvents },
    { declarations := [named "historical_record_requires_custody"], events := noCustodyEvents },
    { declarations := [named "historical_record_requires_authorization"], events := recordCustodyEvents { custody with authorized := false } },
    { declarations := [named "historical_record_requires_store_access"], events := recordCustodyEvents { custody with storeAccess := false } },
    { declarations := [named "uncertain_clock_then_unchanged_repair"], events := repairEvents },
    { declarations := [named "repair_cannot_renew"], events := changedLimitsEvents },
    { declarations := [named "cap_end_cannot_repair"], events := capEvents },
    { declarations := [named "incompatible_acceptance_withheld"], events := incompatibleEvents },
    { declarations := [named "independent_has_no_procured_deadline"], events := independentExpiryEvents },
    { declarations := [named "inference_uncertainty_not_machine_barrier"], events := inferenceEvents } ] ++
  paired "initial_without_terminal_refused" "initial_without_terminal_guard" initialWithoutTerminalEvents { TauWeb.Authority.current with sealedTerminalRequired := false } ++
  [ { declarations := [named "no_terminal_resume_stays_held"], events := noTerminalResumeEvents } ] ++
  ([EndReason.expiry, .capExhaustion, .abandon].map fun r =>
    { declarations := [named "scoped_end_keeps_nonholders"], events := scopedEndEvents r }) ++
  paired "pause_requires_resume" "pause_without_resume_guard" pausedEvents { TauWeb.Authority.current with pauseRequired := false } ++
  paired "end_cannot_resume" "end_resumes_without_fence" endedResumeEvents { TauWeb.Authority.current with endFence := false } ++
  paired "resume_without_sealed_terminal_withholds" "resume_without_terminal_guard" lostSealEvents { TauWeb.Authority.current with resumeTerminal := false } ++
  [ { declarations := [named "ceremony_pause_preserves_session"], events := ceremonyResumeEvents },
    { declarations := [named "sealed_terminal_resume_progress"], events := sealedResumePrefix true ++ [.request resumedRead keyReady true] },
    { declarations := [named "lost_terminal_stays_withheld_until_end"], events := lostUntilEndEvents },
    { declarations := [named "incarnation_fence_after_resume"], events := staleResumeEvents } ] ++
  ([PauseReason.lock, .pagehide, .reload, .shutdown, .discard].map fun r =>
    { declarations := [named "eligible_same_session_resume"], events := resumeEvents r }) ++
  ([EndReason.explicit, .replace, .expiry, .capExhaustion, .abandon].map fun r =>
    { declarations := [named "session_end_paths_fence"], events := globalEvents r }) ++
  ([(false, true), (true, false), (true, true)].map fun (a, b) =>
    { declarations := [named "both_clock_discrepancies_required"], events := clockCheckEvents a b })

theorem witness_lengths : (witnesses.all fun t => t.events.length ≤ witnessBound) = true := by decide +kernel

/-- Counterfactual traces are marked as comparison controls, including required progress traps. -/
theorem counterfactuals_marked : (witnesses.all fun t =>
    (t.params == TauWeb.Authority.current && t.dispatchParams == TauWeb.Dispatch.current) ||
      t.pair.isSome) = true := by decide +kernel

def Trace.json (t : Trace) : Json :=
  let steps := (t.events.foldl (fun (js, w) e =>
    let (j, next) := stepJson t.params t.dispatchParams w e; (js.push j, next)) (#[], t.startState)).1
  traceJson t.declarations (assumptionsJson t.params t.dispatchParams) t.pair (knowledgeJson t.dispatchParams t.startState) steps

def module : Module :=
  let boundDecl := "TauWeb.Authority.witnessBound"
  let bound := Json.mkObj [("declaration", boundDecl), ("events", toJson witnessBound),
    ("coverage", "named finite histories only; no exhaustive alphabet or enumeration")]
  { name := "authority", ns := `TauWeb.Authority,
    text := fileText "authority" `TauWeb.Authority bound (witnesses.map (·.json)) [],
    named := witnesses.flatMap (·.declarations),
    refs := boundDecl :: witnesses.filterMap fun t => t.pair.map (·.2) }
end Authority

namespace Confinement
open TauWeb.Confinement

def named (n : String) := "TauWeb.Confinement." ++ n

structure Sample where
  name : String
  start : Json
  steps : List Json
  assumptions : Json := Json.mkObj []
  pair : Option (Side × String) := none

def event (kind origin : String) (fields : List (String × Json) := []) : Json :=
  Json.mkObj ([("kind", toJson kind), ("provenance", toJson origin)] ++ fields)

def scan (name fixture : String) (body : Bytes) (held : List Bytes)
    (rescan := true) (pair : Option (Side × String) := none) : Sample :=
  let result := (redactBytes body some held rescan).toOption
  { name, pair, start := Json.mkObj [("fixture", fixture)],
    assumptions := Json.mkObj [("rescan", toJson rescan), ("fields", "none")],
    steps := [Json.mkObj [("event", event "scan" "adapter observation"),
      ("released", toJson result.isSome), ("length", toJson (result.map List.length))]] }

def goalJson (g : Goal) := Json.mkObj [("approvals", toJson g.approvals),
  ("bound", toJson g.bound), ("no_brief", toJson g.noBriefAccepted),
  ("pending", toJson g.pending), ("context_entries", toJson g.context.length)]

def inputJson : Input → Json
  | .web _ => event "web" "adapter observation"
  | .ssh _ => event "ssh" "adapter observation"
  | .reply _ => event "reply" "model request"
  | .propose op => event "propose" "model request" [("operation", toJson op)]
  | .exec m _ => event "exec" "model request" [("machine", toJson m), ("command", "sample")]

def actions (name : String) (g : Goal) (es : List Input) : Sample :=
  let steps := es.mapM (m := StateM Goal) fun e => do
    let (next, issued) := goalStep (← get) e
    set next
    return Json.mkObj [("event", inputJson e), ("knowledge", goalJson next),
      ("issued_to", toJson (issued.map Prod.fst))]
  { name, start := goalJson g, steps := steps.run' g }

def readJson (r : TopUpRead) := Json.mkObj
  [("account_generation", toJson r.generation), ("top_up_off", toJson r.off)]

def ledgerJson (s : Ledger) := Json.mkObj [("ending", toJson s.ending),
  ("reads", toJson (s.reads.map readJson)), ("first_sealed", toJson s.firstSealed),
  ("first", toJson s.first), ("second", toJson s.second)]

def renewalJson (e : RenewalEvidence) := Json.mkObj
  [("expired", toJson e.expired), ("same_terms", toJson e.sameTerms),
   ("lost_key", toJson e.lostKey), ("unresolved", toJson e.unresolved)]

def actionJson : Action → Json
  | .mint read evidence => event "mint" "local writer decision"
      [("read", readJson read), ("renewal", toJson (evidence.map renewalJson))]
  | .sealFirst => event "seal_first" "storage outcome of an append"
  | .usage k n => event "usage" "adapter observation" [("renewed", toJson k), ("amount", toJson n)]
  | .endWork => event "end" "operator act"
  | .command => event "command" "model request"
  | .body => event "body" "local writer decision"
  | .revoke => event "revoke" "local writer decision"

def releaseJson : Release → Json
  | .none => Json.null
  | .body => "body"
  | .command => "command"
  | .cleanup => "cleanup"

def account (name : String) (t : Terms) (es : List Action) (start : Ledger := {}) : Sample :=
  let steps := es.mapM (m := StateM Ledger) fun e => do
    let (next, issued) := advance t (← get) e
    set next
    return Json.mkObj [("event", actionJson e), ("release", releaseJson issued),
      ("knowledge", ledgerJson next)]
  { name, start := ledgerJson start, steps := steps.run' start,
    assumptions := Json.mkObj [("cap", toJson t.cap), ("scale", toJson t.scale),
      ("renewal", toJson t.renewal), ("account_generation", toJson t.generation),
      ("issuer_enforces", toJson true)] }

def lineJson : Line → Json
  | .other raw _ => Json.mkObj [("opaque", "unterminated"), ("length", toJson raw.length)]
  | .tagged k l f lf => Json.mkObj [("key", toJson k.id), ("label", toJson l),
      ("fingerprint", toJson f), ("lf", toJson lf)]

def editJson : Edit → Json
  | .read => event "read" "operator act"
  | .add l k => event "add" "operator act" [("label", toJson l), ("key", toJson k.id)]
  | .revoke l => event "revoke" "operator act" [("label", toJson l)]
  | .retire l f => event "retire" "local writer decision" [("label", toJson l), ("fingerprint", toJson f)]

def device (name : String) (op : Edit) (lines : List Line := file) : Sample :=
  let result := edit activeKey lines op
  { name, start := Json.mkObj [("active", toJson activeKey.id), ("lines", toJson (lines.map lineJson))],
    assumptions := Json.mkObj [("classified", toJson true), ("readback", toJson true)],
    steps := [Json.mkObj [("event", editJson op), ("accepted", toJson result.isSome),
      ("lines", toJson ((result.getD lines).map lineJson))]] }

def samples : List Sample := [
  scan "overlap_progress" "overlap" overlap needles,
  scan "junction_refused" "junction" [1,2,3] junction true (some (.refused, named "junction_without_rescan")),
  scan "junction_without_rescan" "junction" [1,2,3] junction false (some (.admitted, named "junction_refused")),
  actions "proposal_stays_pending" goal (contextEvents ++ [.exec 1 [4]]),
  actions "bound_progress" goal [.exec 1 [4]],
  actions "unbound_refused" goal [.exec 2 [4]],
  actions "mode_refused" { goal with noBriefAccepted := false } [.exec 1 [4]],
  account "paid_progress" paid history,
  account "end_fences" paid [.command, .body, .revoke] ended,
  account "ceiling_progress" ceiling [firstMint],
  account "excess_refused" excess [firstMint],
  account "top_up_refused" paid [.mint ⟨7, false⟩ none],
  account "stale_first_refused" paid [.mint staleRead none],
  account "stale_renewal_refused" paid (sealedFirst ++ [.mint staleRead (some eligible)]),
  account "intent_alone_refused" paid [firstMint, renewal],
  account "early_refused" paid (sealedFirst ++ [renewWith { eligible with expired := false }]),
  account "changed_refused" paid (sealedFirst ++ [renewWith { eligible with sameTerms := false }, renewal]),
  account "lost_refused" paid (sealedFirst ++ [renewWith { eligible with lostKey := true }]),
  account "unresolved_refused" paid (sealedFirst ++ [renewWith { eligible with unresolved := true }]),
  account "high_cap_refused" above (sealedFirst ++ [renewal]),
  account "single_refused" single (sealedFirst ++ [renewal]),
  account "third_refused" paid (sealedFirst ++ [renewal, renewal]),
  account "ended_mint_refused" paid [.endWork, firstMint],
  account "exhaustion_stops" paid (sealedFirst ++ [.usage false 5000, renewal]),
  device "retirement_progress" (.retire 3 20),
  device "active_retirement_refused" (.retire 3 10),
  device "mistagged_active_kept" (.retire 3 20) [mistagged, .tagged ⟨2,20⟩ 3 20 true],
  device "mistagged_refused" (.retire 3 20) mistaggedFile,
  device "active_refused" (.revoke 3),
  device "add_before_unterminated" (.add 4 ⟨3,30⟩),
  device "revoke_progress" (.revoke 8) (.tagged ⟨4,40⟩ 8 40 true :: file)]

def module : Module :=
  let bound := named "witnessBound"
  let header := Json.mkObj [("declaration", bound), ("events", toJson witnessBound),
    ("coverage", "named histories only")]
  let traces := samples.map fun s =>
    traceJson [named s.name] s.assumptions s.pair s.start s.steps.toArray
  { name := "confinement", ns := `TauWeb.Confinement,
    text := fileText "confinement" `TauWeb.Confinement header traces [],
    named := samples.map (named ·.name), refs := bound :: samples.filterMap (·.pair.map Prod.snd) }

end Confinement

def modules : List Module :=
  [allocationModule, Declaration.module, Relay.module, Dispatch.module, Pins.module, Authority.module,
   Confinement.module]

/-- A statement that binds no variable: a decided proposition about a concrete trace, `let`s
and non-dependent arrows (`¬P`, `A → B`) included. -/
partial def bindsNothing : Expr → Bool
  | .forallE _ _ body _ => !body.hasLooseBVars && bindsNothing body
  | .letE _ _ _ body _ => bindsNothing body
  | .mdata _ e => bindsNothing e
  | _ => true

def tagged (env : Environment) (n : Name) : Bool := (TauWeb.reqAttr.getParam? env n).isSome

/-- The tagged theorems under `ns` whose statement binds nothing: the decided witnesses. -/
def taggedWitnesses (env : Environment) (ns : Name) : List Name :=
  env.constants.toList.filterMap fun (n, info) =>
    if ns.isPrefixOf n && tagged env n && info.isTheorem && bindsNothing info.type then some n
    else none

end TauWeb.Witnesses

open TauWeb.Witnesses in
unsafe def main (args : List String) : IO UInt32 := do
  let some dir := args.head? | IO.eprintln "usage: lake exe witnesses DIR"; return 2
  enableInitializersExecution
  initSearchPath (← findSysroot) [".lake/build/lib/lean"]
  withImportModules #[{ module := `TauWeb }] {} (trustLevel := 0) fun env => do
    let mut failures := 0
    for m in modules do
      let witnesses := (taggedWitnesses env m.ns).map (·.toString)
      for t in witnesses do
        if !m.named.contains t then
          IO.eprintln s!"FAIL  witness {t} is tagged but no trace in the emitter reaches it (module {m.name})"
          failures := failures + 1
      for n in m.named.eraseDups do
        if !witnesses.contains n then
          IO.eprintln s!"FAIL  {n} is named by a trace but is not a tagged witness under {m.ns} (module {m.name})"
          failures := failures + 1
      for n in m.refs.eraseDups do
        if !tagged env n.toName then
          IO.eprintln s!"FAIL  {n} is named by the file but is not a tagged declaration (module {m.name})"
          failures := failures + 1
      if failures == 0 then
        let path := System.FilePath.mk dir / s!"{m.name}-witnesses-v{schemaVersion m.name}.json"
        IO.FS.writeFile path m.text
        IO.println s!"witnesses: {m.name}: {m.named.eraseDups.length} witnesses reached -> {path}"
    return (if failures == 0 then 0 else 1)
