# 01 — Architecture

## The AI runs only in the browser

**ARC-1** The harness's AI MUST run in the operator's browser, and only there. A provisioned
machine is a target of the harness, never an actor for it: it MUST NOT hold a credential
belonging to the harness — an inference key, a vendor API token, the key of an untyped vendor
scope (`SEC-3`, `CNF-11`). Its one exception is the attest sender key, which `SEC-5` row 7
lets authorize "One host-key introduction" and nothing else (`CHN-7`). An application inference
key (`ARC-1b`) is not a credential belonging to the harness: the harness mints it from the
operator's inference account for an operator's application, only on the operator's press.
Harness code never uses it for inference and the model has no tool that does, although a model
with root on its machine can read it there, as it can any application secret (`SEC-5` row 12).
And the harness MUST NOT
ask a machine to act: nothing a machine
sends starts work in the harness
([ADR-0003](./docs/adr/0003-the-ai-runs-only-in-the-browser.md), narrowed by
[ADR-0039](./docs/adr/0039-installed-agents-are-the-operators-applications.md)).

A machine may *tell* the harness something over the notify channel (`CHN-17`), and what it
tells is an **observation**: typed untrusted, never gating, never acting. The channel's one
use today is the attest introduction (`CHN-R5`), which acts on nothing on the machine's behalf;
its only authority is the one-time introduction, handled as the credential `SEC-5` classifies.
A harness inference key on a machine is a harness credential living outside browser memory, and
a machine that can call the harness's model unprompted is the harness acting unprompted — which
is the thing this project exists to avoid. A machine that can send an event the browser treats
as content is not that, and the typing is what makes the difference. Nor is a machine holding an
application inference key: the application's calls with it are its own, under that key's cap;
they reach no session, and nothing they return starts work in the harness.

*What this requirement used to say* was that the AI runs in the browser and that a machine
"MUST NOT initiate work". Read as a rule about every AI and every machine, that forbids the
operator from installing software that acts — which is most of what anybody installs. It was
narrowed on 2026-10-05 to what the harness can answer for: its own model and its own
credentials.

**ARC-1a An always-on agent the operator installs is the operator's application, not the
harness's AI.** Software the operator has the harness install may act on its own on its
machine; Hermes, an always-on agent with a model of its own, is the first. `ARC-1` binds the
harness's AI and the harness's credentials and says nothing against it. What the harness owes
about one:

- **Its key is an application secret** (`SEC-5` row 12), placed by `place_secret` (`ARC-43`).
  It is the operator's credential for the application, never a harness credential. Its inference
  key may instead be an application inference key the harness mints for it (`ARC-1b`), which is
  the application's credential in the same way.
- **The harness MUST record each installed application under a name unique on its machine.**
  Names are compared by exact string equality; applications on different machines may have
  the same name. The name identifies the application in its secret placement and recovery record.
- **Its outbound destinations and its always-on service are stated in the machine's delivery
  declaration** (`ARC-39`). The harness does not constrain an installed agent's reach beyond
  what that declaration states.
- **Its model provider is an elective party** (`TRU-E12`), listed in the trust display.
- **The delivery card MUST say so**, with the application's name where this example has
  Hermes: "Hermes is an AI that acts on this server by itself. tau-web's promises cover what
  tau-web's AI does, not what Hermes does." Beside it the card MUST explain that Delivered
  covers the declared machine state and the fixed lockdown checks, and MUST say, substituting
  the application's name: "It does not mean Hermes works". The card carries `ARC-43`'s evidence
  labels beside Delivered where applicable.

**ARC-1b An operator's application may be given an inference key the harness mints for it, and
that key outlives the session.** On the procured path (`ARC-31a`), at the model's request or the
operator's own, and on the operator's press, the harness mints an **application inference
key** from the inference account credential (`SEC-5` row 14) for one application recorded on one
machine of the bound set, and places it there under `place_secret`'s rules (`ARC-43`). It is that application's
credential and never a session's key; of an application's key `ARC-1a` says "It is the
operator's credential for the application, never a harness credential". `SEC-5` row 24 is its row
([ADR-0088](./docs/adr/0088-the-harness-mints-an-application-inference-key-that-outlives-the-session.md)).
What the harness owes:

- **The model asks; the operator answers once.** The model asks through `request_harness_job`,
  naming `place_inference_key` with the arguments `place_secret` takes and no value. Before
  anything is minted, the harness runs every `place_secret` check that does not read the value;
  a refusal mints nothing. Otherwise it composes one card whose only answers are **"Create
  key"** and **"Don't"**. "Create key" approves the mint and the placement together, with no
  second press. "Don't" mints nothing, sends nothing to the aggregator and spends nothing, and
  the request returns to the model as declined. An unanswered card mints nothing, and a new
  request composes a new card. The operator may ask by their own press, without a model: the same
  checks run and the same card follows. There the arguments come from the operator's choices and
  the harness's record of that application, never from a model, and the card says so in place of
  presenting the names and purpose as what the model asked for.
- **The card states the terms.** It states what `place_secret`'s card states, except the
  sentence on a key the operator minted at its service and, on a multi-tenant machine,
  `ARC-43`'s statement of `ARC-37`'s rule and its not-spendable confirmation: in their place the
  card carries the classification question below, and the key is minted only once the machine is
  single-purpose. It also says that the key is minted from
  the operator's inference balance, with the cap and expiry below; that it outlives the session
  and ends only when its machine is destroyed, its expiry passes or the operator revokes it; and
  that it can read the account's usage history, as a session key can: `ARC-31a` says "A session
  key can read the account's usage history". Where a rotation, through either job, would end a
  placement that holds an application inference key, its card says, in place of `place_secret`'s
  statement that revoking the old value at its service is the operator's act, which the harness
  does not verify, that the rotation revokes nothing and that the old key stays live until its
  expiry, its machine's destruction or the operator's Revoke below.
- **The cap and expiry are fixed.** Each key's cap is 0.25 US dollars, and its expiry is 30 days
  (2,592,000 seconds) after the origin of its mint authorization, fixed and recorded as
  `ARC-31a` fixes a session key's. A key is minted only where the pinned profile (`ARC-31a`)
  names the US dollar as the account's spend-accounting unit, at 0.25 in that unit; where it
  names another unit, or does not support that cap or expiry, the card says so and offers only
  "Don't". The operator sets neither: the 1 to 1440 minute range, the Start confirmation and the
  renewal are a session key's. The key MUST NOT be able to raise its own cap, mint another or
  attach funding, as a session key cannot.
- **One attempt per press, recorded first.** The mint is the inference adapter's own off-machine
  call (`SEC-12`), under `ARC-31a`'s intent, issuer-validation and clock rules for one mint, with
  the press where a session's confirmation stands. Its terminal follows `ARC-31a`'s terminal
  rules, the seal included: it records the key's identifier and the issuer's accepted facts, and
  carries the key privately in the encrypted local record under the data key, beside the
  inference account credential; its durable append MUST precede the placement's send. No
  lost-key hold applies. A durable intent consumes the press's one attempt. A refused, lost, malformed or uncertain mint, or broader, different,
  missing or unverifiable acceptance, places nothing and is never retried; a known identifier is
  revoked.
- **The key goes only to its placement.** From the validated mint response the key travels only
  as `place_secret`'s value: the job's standard input, under its custody, scan-reference
  (`SEC-5` row 23) and cross-check rules. It never enters model context or the transcript, and
  it is never exported in the sheet or shown. Its only other copy is the sealed one in its mint
  terminal (above), which survives Lock and reload and, like a session key's seal, stays in the
  append-only journal; once the key is confirmed revoked or past its expiry that copy supplies no
  authority and is never placed or used again. `place_secret`'s value checks apply to the key,
  except that it is not compared with itself as a credential the harness holds, and its own
  sealed mint terminal is permitted custody of it, not a kept record carrying it (`SEC-5`). A key whose placement is refused, cancelled or never sent, or whose bytes are lost
  before they are sent, is revoked by its identifier, and nothing mints a replacement. In every
  other rule that names an application secret or `SEC-5` row 12, its placement is an application
  secret's placement.
- **Its identifier stays with its machine.** The issuer's identifier for the key, never the key,
  is journaled with the placement in that machine's state, with the key's cap and expiry, and the
  recovery sheet carries them (`STA-16`). A Restore therefore keeps every revocation duty below:
  a restored key is listed as of export and can be revoked by its identifier.
- **It outlives the session.** It is not a key the session minted (`ARC-31a`). A session's End,
  expiry or cap exhaustion and an explicit app Lock neither revoke it nor end its placement, and
  End owes no revocation of it.
- **Three things end it, and nothing else.** (1) Its machine's destruction: once the harness's
  destroy of that machine is confirmed under its operation contract (at LNVPS, the stop that
  stands in for a destroy, `ARC-22`), or once the existing deletion evidence for that machine is
  durably recorded (`SEC-5`), whichever comes first, the harness requests its revocation. (2) Its
  expiry, which the issuer enforces. (3) The operator's revocation: the harness MUST list in the
  trust display every application inference key that is neither confirmed revoked nor past its
  expiry, whatever its placement's state (rotated, refused, never sent, or on a destroyed
  machine), with its machine, application name, cap, expiry and revocation state, and offer a
  Revoke action there, in a session or outside one; on that act the harness requests its
  revocation. A mint whose outcome is unknown and whose identifier is not known is listed too, as
  a key that may exist until that mint's recorded expiry, which the harness cannot revoke. Each revocation
  request is harness code's, made with the account credential under its existing custody, never
  a session's or a model's. An owed revocation survives reopening and is discharged by the
  model-free cleanup path, and a possibly sent revoke is reconciled, never blindly resent, as
  `ARC-31a`'s revocation owed after End is. The key is shown revoked only on the issuer's
  confirmation; unknown revocation stays unknown, and expiry is not evidence of it. Revocation
  ends the key, not its placement: the placement, its scan reference and its placement listing
  end as `ARC-43` and `SEC-5` say. A rotation, through either job, revokes nothing.
- **On a multi-tenant machine, the card asks first.** The key spends inference credit, and
  `ARC-37` says "A multi-tenant machine MUST NOT hold spendable key material". On an ad-hoc
  machine bound under the harness default, the key's card carries the classification question
  `ARC-36a`'s one exception allows, unless the card offers only "Don't" for another reason (a
  pinned profile whose unit is not the US dollar or that does not support the cap or expiry,
  above), and "Create key" mints only together with the operator's answer that the machine
  serves no parties they have never met, which makes it single-purpose first. The question's
  answers come before the key's: "Create key" is offered only once the operator has answered
  "No", and with "Yes", "Not sure" or no answer the card's only way out is
  "Don't". Any other answer, or none, keeps it multi-tenant and mints nothing. On any other
  multi-tenant machine (`ARC-36`), its class an operator's answer or a profile's preset, the
  request is refused before any card, as `ARC-36a` refuses a request requiring a less
  restrictive class.
- **Not without the account credential.** On the bring-your-own path nothing is minted: the
  request is refused, and the operator may place a key obtained elsewhere with `place_secret`.

The exposure from one leaked application inference key is the lesser of the remaining balance
and its cap, under the conditions `ARC-31a` sets on a session key's bound. Anything with root on
its machine can read it, a later session's model included (`SEC-5` row 12).

**ARC-2** The harness has no executor outside the operator's browser. Closing or losing its
page/worker stops browser work; already accepted remote work can outlive it. A merely hidden
surviving page is distinct from a closed app. `STA-23` says "An ordinary visibility-only hide MUST NOT end or pause an unlocked session, clear its runtime authority, or invalidate its approvals."
It also says "Phones may freeze or discard the page without a final callback; no background execution window, memory survival, socket continuity or timely cleanup is promised."
Every step MUST be recoverable across actual interruption, with durable progress surviving
worker loss. `STA-9` states the limit: "The journal records what was sent, not what the machine did with it."

## What the harness does not do

**ARC-35** The harness provisions and operates; it MUST NOT serve. Any obligation a tenant
must meet **while the operator's browser is closed** has to be met on the machine, by the
tenant's own software, without a harness credential
([ADR-0023](./docs/adr/0023-a-tenants-runtime-obligations-belong-to-its-machines.md)).

This is a constraint on what can be a tenant, and it is worth checking before building rather
than after. A project whose value depends on answering the outside world while the operator is
away must put that answer on the machine — with no **harness** credential, since `SEC-3`
forbids that and `SEC-6` notes a model with root would read it anyway — or accept that it is
not a fit. A tenant's *own* credential on its own machine is permitted (`SEC-3`'s note on what
it binds, `SEC-5` row 12) and is what `ARC-38`'s delegated receiving needs in order to authenticate to
the service it delegates to. For lnrent that resolves to the machine being the capacity it sells.
An operator's application (`ARC-1a`) is the same shape with no tenant: it answers while the
browser is closed, on the machine, with its own credential and none of the harness's.

**ARC-36** A machine that serves parties the operator has never met is **multi-tenant**. This
is a definition rather than a rule: it names the class `ARC-37` binds, and what such a machine
must demonstrate is whatever its declaration states under `ARC-39` — including its listening
surface, since `SEC-T1`'s deny-everything-but-one-port is btc-policy's rule and binds only
there.

**ARC-36a Machine class defaults conservatively, never from the model.** Every machine carries
a class, single-purpose or multi-tenant. A tenant's profile presets it. For initial admission
of an ad-hoc machine, the harness MUST use the conservative multi-tenant class without a
separate classification question when the task can proceed within that class's restrictions.
For that admission, the harness MUST journal the class and its provenance with the machine
before binding (`SEC-1`), and so before installation (`ARC-44`), distinguishing a harness
default from an operator's explicit answer. A default is not an operator answer. Here an
ad-hoc machine's *initial admission* is its setup up to the machine's first binding
(`SEC-1`), and *setup approval* is the operator's batched approval of that setup on
`ARC-15`'s setup screen.

While an ad-hoc machine's initial admission remains open, through setup approval and before
binding, if no explicit operator answer has yet been journaled for that machine, the harness
MUST explain the concrete conflict before asking the classification questions for requested
behavior that requires a less restrictive class. It MUST obtain an explicit operator answer
before admitting that behavior. The questions are authored by the harness and ship in the
signed bundle, with nothing preselected.
The explicit answer and its resolved class MUST be journaled before admitting that behavior,
and before binding and installation. A further relaxing request MUST NOT use the question
path to relax an operator-answered restrictive class or admit behavior incompatible with that
class; its operator-answer provenance MUST be retained.
The model MUST NOT word the questions, answer them or
preselect an answer. Model text, a suggested or previously displayed answer, restored UI state
and replay of default provenance MUST NOT manufacture an operator answer. An operator who
answers "not sure" has a **multi-tenant** machine. The model MAY propose a tightening,
single-purpose to multi-tenant, and nothing else: it never relaxes a class or supplies or
relaxes the operator's answer.

Apart from the one exception below, once an ad-hoc machine has been bound under the harness
default, the harness MUST refuse a request requiring a less restrictive class for the rest of that session and in any later
session that re-enters it (`SEC-1`), explaining the concrete conflict without presenting the
classification questions. Apart from that exception, its class does not relax in that session or
in a later session that re-enters the machine (`SEC-1`), which is not its initial admission: the
question path stays
closed, and the journaled class and harness-default provenance carry over; those
requests MUST leave the journaled class and harness-default provenance
unchanged. The question path supplies no exception to `SEC-1`'s binding, re-entry, growth or
exposure checks. A multi-tenant machine is always bound alone
(`SEC-1`). The restrictions apply in full to a harness-defaulted machine: `ARC-37` says
"A multi-tenant machine MUST NOT hold **spendable** key material", and `ARC-43` says "the
operator confirms the value is not spendable before it is sent; without that confirmation
nothing is placed". A goal or declaration supplies no exception. A one-machine task needing
no wallet can proceed under these restrictions without a classification screen
([ADR-0073](./docs/adr/0073-ad-hoc-conservative-class-default.md)).

**The one exception: the application inference key's card.** When the model, or the operator by
their own press, asks for an application inference key (`ARC-1b`) on an ad-hoc machine bound
under the harness default, the key's card MAY present the signed, harness-authored
classification question, with nothing preselected; the model MUST NOT word, answer or preselect it, and the rules above against
manufacturing an operator answer apply. Only the operator's explicit answer that the machine
serves no parties they have never met, given on that card together with its "Create key", makes
the machine single-purpose. That answer and its resolved class MUST be journaled with
operator-answer provenance before the key's mint intent, and they carry over to later sessions
as any operator answer does. "Not sure", an answer that the machine does serve such parties, no
answer, and "Don't" change nothing: the class and its harness-default provenance stay, and
nothing is minted. No other request uses this path, and a machine whose class came from an
operator's answer or a profile's preset is never asked on it. Nor is a machine restored from a
sheet (`STA-16`): the sheet carries its class but not that class's provenance, so a restored
class never counts as a harness default here. The path supplies no exception to
`SEC-1`'s binding, re-entry, growth or exposure checks
([ADR-0088](./docs/adr/0088-the-harness-mints-an-application-inference-key-that-outlives-the-session.md)).

*What this requirement used to say* was that hardening a multi-tenant machine is a different
problem and that `ARC-17` and `OPN-14` were written for the single-purpose case. Both are now
handled: the declaration covers the difference, and the harness does not need to know what a
guest boundary looks like in order to check that the declared one holds.

**ARC-37** A multi-tenant machine MUST NOT hold **spendable** key material. Receiving is
watch-only or delegated:

- **Watch-only receiving** holds public material and nothing else: enough to derive receive
  addresses and observe settlement, never enough to spend, so an escaped guest finds nothing
  to take.
- **Receiving that cannot be watch-only** is **delegated** to a receiving service the
  operator chose, which takes the payment and notifies the machine (`ARC-38`). The profile
  names the mechanism either way.

The rule is stated as removal rather than as isolation on purpose. A boundary between a
stranger and a hot wallet is a boundary that has to hold every time; a machine with no
spending authority has nothing for the boundary to protect. This is the same move `SEC-13`
makes for the app and `ARC-30` makes for inference credits, applied to a machine that sells.

**ARC-38** A runtime obligation (`ARC-35`) may be discharged **at a third party the operator
chose, which notifies the machine**, rather than on the machine itself. This is the disposition
that keeps a credential off a box hosting strangers. Its price is an elective trusted party
(`TRU-E9`) which must be named under `SEC-10` rather than absorbed, and which custodies value
between receipt and sweep — a real exposure, bounded by sweep frequency and by the operator's
own choice of service, and far smaller than the alternative it replaces.

## Two planes

**ARC-3** Actions split into two planes with different rules
([ADR-0002](./docs/adr/0002-cloud-plane-and-box-plane.md)).

```mermaid
flowchart TD
    B([Browser: the AI decides]) --> Q{Off the operator's<br/>machines?}
    Q -->|No| BOX["Box plane<br/>shell on a machine the operator owns"]
    Q -->|Yes| CLOUD{Does an adapter<br/>type the action?}
    CLOUD -->|Yes| TYPED["Typed operation<br/>approved on structured facts"]
    CLOUD -->|No| UNTYPED["Untyped call<br/>operator approves a scope"]
    BOX --> BB["Bounded by: the session's bound set,<br/>one machine by default"]
    TYPED --> TB["Bounded by: the facts shown,<br/>and the session's binding"]
    UNTYPED --> UB["Bounded by: the credential<br/>nothing else. Stated as such"]
    BOX -.->|"never — SEC-3"| CLOUD
    classDef bound fill:#e8f5e9,stroke:#4a7c59
    classDef unbound fill:#ffebee,stroke:#a54a4a
    class BB,TB bound
    class UB unbound
```

**Cloud plane** covers any action taken **off** the operator's machines with a credential
they supplied — creating, destroying, resizing, firewalling or paying at a vendor, and
equally a call to any other third-party service
([ADR-0017](./docs/adr/0017-off-machine-calls-and-scope-approval.md)). It has two approval
modes:

- **Typed operations**, where an adapter exists: the action carries structured metadata and
  each one is approved on its own facts rather than on command text.
- **Untyped calls**, where none does: the operator approves a *scope* — this credential,
  this origin — every call is recorded before it is sent, and the harness **claims nothing
  about what the credential can do.** It usually cannot know: most services publish no
  machine-readable statement of what a key authorizes, and a bound stated on a guess is
  worse than none. A vendor with no adapter is reached this way too, under the conditions
  `SEC-4` attaches to an untyped vendor scope.

One off-machine call is neither: an **inference request** is composed by the harness's own
adapter, never chosen by the model, and is approved once at session creation rather than per
call or by scope. `ARC-31a` states how it is recorded.

**Box plane** covers shell execution on a machine the operator already owns. It is
free-form, never pre-approved, always recorded.

The split is **off-machine versus on-machine**, and each side carries its own reasoning
rather than sharing one. Box-plane work can be free-form because the worst case is ruining
the machines of one bound set — one machine by default, already bought (`SEC-1`) — and that
bound is what makes it tolerable. Cloud-plane
work has no such bound: it can spend a credit card, publish irreversibly, or read an entire
account.

**ARC-4** Approval means two different things and the interface MUST NOT blur them.
Approving an *operation* means seeing structured facts about one action and permitting it —
available only where an adapter types the action, or where the harness composed the job itself
and shows its facts on a card (`ARC-43`'s `place_secret`). Approving a *scope* means permitting a
class of activity in advance, which is what box-plane work runs under, because its contents
are not known beforehand, and what an untyped call runs under, because nothing types it.

**ARC-5** A scope names where a credential goes, not what it can do. Box-plane work is
bounded by the session's bound set. An untyped call is bounded only by the credential — so approving
one is approving that key's full authority at that host, for as long as it is valid,
whatever the brief intended at the time. Where a service offers a scoped or read-only key,
using one is the only thing that actually narrows this, and it is the operator's move
rather than the harness's.

**ARC-6** A scope MUST be an exact origin, and a redirect that leaves it MUST end the call.
Browsers follow redirects automatically, and a credential riding in a custom header rides
along to the new origin — a body does too, under 307/308 — so an approved host with an open
redirect would otherwise launder the credential to an origin nobody approved, in a request
never recorded. (A query-string credential is not replayed by the browser; only a server
that echoes it into the redirect target forwards it.) The mechanics force the strict form:
under browser fetch, following is automatic unless disabled, and the redirected request
would be sent before any check could run. So **every scoped call is sent with redirect
following disabled**, and a redirect response simply ends the call. The browser returns a
blocked redirect opaque, destination hidden, so nothing can be auto-surfaced for approval:
reaching wherever the service moved starts from what the service documents, as a new scope.

**ARC-42** A vendor's CORS configuration constrains what the browser may send and read, and
those constraints are facts to be probed rather than assumed. Measured against the cloud vendor
the proof of concept tested, and recorded because the specification lost them once already:

- **Only headers the destination allow-lists survive the preflight.** That vendor permits
  exactly `X-Requested-With`, `Authorization` and `Content-Type`. A typed adapter therefore
  cannot rely on adding a header of its own; anything else fails the preflight and the request
  is never sent.
- **Only exposed headers are readable.** That vendor exposes `Link` and `X-Correlation-ID` and
  nothing more, so rate-limit headers and `Retry-After` are invisible to the harness even when
  sent. **Backoff must be driven by the status code alone.**
- **The origin is echoed unconditionally and no `Allow-Credentials` is returned.** Any origin
  may call the API, so **the token is the entire security boundary** — which is why the account
  behind it should be dedicated and disposable, and why nothing may ever be sent with
  `credentials: include`.

**One consequence reaches `SEC-12`.** Its mechanism for ensuring no simple request is ever
transmitted — every untyped call carrying a custom header, so a preflight always happens —
works only where the destination allow-lists that header. Against a service with a fixed
allow-list it fails the preflight instead, which is the *safe* failure: nothing is sent, and
`SEC-12`'s harmless probe routes that origin to the tunnel. The design is sound, but **more
destinations will route to the tunnel than the corpus assumed**, which raises what `CHN-12` and
`OPN-20` are worth.

## Box-plane execution is command-granular

**ARC-7** Remote box-plane execution MUST be command-at-a-time: the harness sends one
command, captures its output, and returns to the model. It is not an interactive terminal
session.

**Every model-issued command is one stateless, detached job** (`STA-20`, `STA-20b`). No shell
state — working directory, variables, an entered chroot — survives from one job to the next.
A brief is therefore authored so that each example block is self-contained: a block that needs
the installed root wraps its own `chroot /mnt sh -c '…'`, and a value one step needs from
another has a named source rather than a variable — the bundle (`bundle/`), a per-session value
the harness shows the model (a bound machine's client public key), a per-machine value
the harness always shows the model (the current installation id `<machine>-<n>`, `STG-20`), a decision the model made
and composed into the command it issues (which `ARC-8` journals as sent), or a machine-derived
value recomputed inside the consuming command. Nothing is carried.

**Every command and every harness job names its machine.** The model names the target; the
harness resolves that name against the session's bound set, and a command or job naming a
machine outside the set is not sent (`SEC-1`). With a set of one this costs nothing. With a
larger set it is what stands between an honest, confused model and the wrong disk: a job's
record, the values captured from it and the pins it yields belong to the machine it named, and
satisfy no check about another.

In Replace's model-free flow (`STA-17`, `SEC-1`), which no session holds, the harness names
the one machine it is migrating; that flow's commands and jobs go to that machine alone, and
their records and captured values belong to that machine and satisfy no check about another.

**ARC-8** Recording commits **per command**, before transmission. For a tracked launch,
the committed command MUST contain the actual command bytes to be transmitted, including the
launcher, any privilege acquisition and the payload as transmitted. Recording only the inner
payload, or reconstructing or normalizing the command afterwards, does not meet this rule.
Secret standard input is separate from these command bytes (`STA-20`, `SEC-5`).

Without the per-command granularity above, "Every byte recorded before transmission" would
imply a granularity nobody chose, resting on an
execution model nobody had stated, and the two plausible readings differ by orders of
magnitude in cost on a phone. Command granularity also produces a transcript an operator
can read, which is what an action transcript is for.

The cost is stated: anything genuinely interactive — an installer that stops to prompt —
MUST be handled by the brief rather than answered live.

**ARC-43 Values the harness checks MUST come from jobs the harness composed, the vendor's
`/rescue/last` for a rescue boot's host keys (`CHN-R1`), an attest seal (`CHN-R5`) or a host
certificate accepted under `CHN-R5a` for installed-system host keys, or LNVPS published host keys
only as an installed-system pin (`CHN-R7`),
read by direct fetch from the recorded vendor status response over browser-terminated TLS,
or operation-confirmation evidence admitted by `STA-24`; never from model text.**
For attest duties, `CHN-R5` says "accepts the fingerprints only if the seal's author is the sender key it planted"; `CHN-5` says "Single-use MUST be enforced by the browser, not by any relay".
`STA-24` identifies the evidence forms: "Evidence is the observation the operation's own reconciliation contract
admits, or its expressly admitted exact-call receipt".
Operation-confirmation evidence admitted by STA-24 supplies authority only for that operation’s result, not for delivery checks or host-key pins.
For account verification, see `STG-21`; for order-listing, registration, renewal,
reinstall and combined deletion predicates, see `STG-21a`. Listing omission
or a direct-read 404 grants nothing outside the deletion contract. Arbitrary vendor output
has no authority. Apart from these operation results and the rescue, attest and LNVPS pins,
every checked value is job output. The artifact hash
(`ARC-25`, `CNF-24`) and, on the dedicated path, the installed host keys (`CHN-R1`, `CNF-22`)
are read by **harness-owned box-plane jobs**, requested by the model where permitted or
initiated by the harness itself. These reads take their values from the job record's captured
output. The jobs are:

- `fetch_artifact` — downloads the pinned URL to a harness-fixed path on the machine, hashes it,
  compares against the bundle's value and halts the install on a mismatch (`STG-6`).
- `ready_to_reset` — reads `/mnt/etc/ssh/ssh_host_*_key.pub`, following no symbolic link and
  reading no private key file; its captured output carries each key it reads as its
  `{family, fingerprint}` (`SEC-5` row 5) and no key bytes. It refuses, journaling nothing of
  that file, when a file it reads
  holds anything but one public key. It refuses the entire read when no entry matches
  `ssh_host_*_key.pub`, when any matching entry is a symbolic link or is otherwise not a
  regular file (a directory, FIFO, device node or socket included), or when any of `/mnt`,
  `/mnt/etc` and `/mnt/etc/ssh` is missing, is a symbolic link or is not a directory. It
  does not open or read a matching non-regular entry or follow a link; a valid regular
  public-key file beside a refused entry does not supply a partial result. On `STA-17`'s
  key-written rescue-rekey path, it also refuses the entire read unless `/mnt` is the root that
  `rescue_install_key` wrote, as `STA-17` identifies it. These discovery
  refusals journal neither a pin nor a prerequisite result of the entire read. In the other
  cases specified here, it journals
  the pins, except of a read `STA-20b`
  refuses ("A read sharing the rescue boot's pin is refused before its keys are journaled as
  pins"), unmounts the target, and
  only then offers the reset typed operation (`STA-20b`'s planned-reset ordering), unless
  `STA-20b` withholds the offer.
- `place_secret` — writes one **application secret** (`SEC-5` row 12) to a file on a named
  machine of the bound set. Its rules are below.
- `place_inference_key` — writes one **application inference key** (`SEC-5` row 24), minted for
  it, to a file on a named machine of the bound set, under `place_secret`'s rules as `ARC-1b`
  qualifies them. Its rules are `ARC-1b`'s.
- `digest_secret` — a harness-initiated read of a recorded placement, under the rules below.
  The model MUST NOT request it through `request_harness_job` or supply its command.
- `delivery_reboot` — a harness-initiated reboot outside LNVPS, only as the evidence clause
  below permits. The model MUST NOT request it through `request_harness_job` or supply its
  command. Its own job record follows `STA-20`; its result is the boot change, not the
  command's exit. The operator's yes is the intent's approval, journaled with it; a re-issue
  needs a fresh yes. A reboot held behind a command in flight when the operator said yes
  records no intent; its first issue after release asks for the yes again. Its terminal record
  is a collection of that call's job record for that machine reading a boot other than the
  record's own, whatever exit code it carries and whether or not the record was marked
  complete (the reboot can stop the job before that mark), appended durably before dispatch
  resumes; it claims the observed boot change, never an exit status or a cause. An exit or a
  proven end read on the record's own boot, a missing record, an incomplete one that carries
  no boot of its own, and a record of another machine settle nothing (`STA-20`'s hold). The
  flow reconnects on the pin and collects until such a read lands, shown to the operator and
  stoppable. A halted key check ends a reconnect attempt: `ARC-41` says "the harness does not
  reconnect on its own". The same bytes sent through `exec` are an ordinary `STA-20` command.
- `replace_root_label` — a harness-initiated rewrite of a dedicated machine's root label
  during Replace's model-free direct re-entry migration or the model-free rescue rekey, outside
  any session. The model MUST NOT request it through `request_harness_job` or supply its command.
  Its rules are `STA-17`'s.
- `rescue_install_key` — a harness-initiated job in the rescue system during the model-free
  rescue rekey, outside any session, that makes `STA-17`'s root-label check and writes the
  fresh-seed client key only as that check allows. The model MUST NOT request it through
  `request_harness_job` or supply its command. Its rules are `STA-17`'s.
- `rescue_host_key_read` — a harness-initiated, read-only job in the rescue system after the
  rescue rekey's root-label stop, outside any session, that reads one root's installed host keys
  for the one reset back. The model MUST NOT request it through `request_harness_job` or supply
  its command. Its rules are `STA-17`'s.

Listener observations, outbound-restriction observations and service state/enablement
observations used for delivery also MUST come from harness-composed reads. The signed
checklist (`OPN-14`) states those reads in `bundle/lockdown.toml`, beside the fixed lockdown
checks. A read that ran and exited with a status its entry does not name, or found no binary,
is that check's finding, never a pass; a read refused or held before dispatch, or with no
record, settles nothing (`STA-20`, `STA-24`). The model proposes values, not the measuring
procedure.

For the LNVPS path's **init-specific systemd case** (OpenRC waits for the dedicated path's row),
a declared service name MUST be bare, match `^[A-Za-z0-9_][A-Za-z0-9:_.-]*$`, and be at most
247 bytes. The harness appends `.service`, keeping the whole within systemd.unit(5)'s 255
bytes, and passes `--` before it. No `@` instances, `.socket` or `.timer` entries are admitted
until a declaration needs one. The guarantee is the shell-inert character set together with
the wrapper's quoting: an SSH exec carries a string, not an argv. Service-manager selection
and the user-account grammar live in the declaration format.

**Evidence for `enabled-survives-reboot`.** Reads alone establish "enabled", not "survives".
A machine declaring such a service gets one harness-composed reboot at delivery, after the
last placement, **only with the operator's explicit yes at that moment**. Record the boot
identity, reboot, reconnect on the pin, confirm a new boot identity and the unit active, then
run the delivery check before any model command.
From the operator's yes journaled with the reboot's intent until the delivery check's verdict
is durably journaled, the dispatch check, serialized with the intent's append, holds the model's
box-plane commands to that machine as `STA-20`'s hold does, and the held result names the pending
check; the verdict, or the operator's journaled stop of the pending check, shown to the operator,
ends it. A stop settles no verdict and is shown as a stopped check, never as a pass. New boot
identity plus active unit is the init-agnostic survival evidence. The delivery check also catches a restriction a boot drops;
it asserts nothing beyond the declaration.

At LNVPS the reboot is the typed restart, with its own vendor confirmation under `STA-24`:
"the observation the operation's own reconciliation contract admits". Until that confirmation,
box-plane dispatch stays stopped. `STG-21a` owns restart confirmation and says
"It does not establish a completed guest boot or service survival."
The subsequent boot-identity read is a harness-composed
box-plane read for survival evidence, never the restart's confirmation: `STA-24` says a job
record "cannot clear a cloud-plane barrier". Elsewhere use `delivery_reboot` above.

No reboot is offered when no such service is declared or a `running-at-delivery` service is
also declared, since reboot would end it. For an `enabled-survives-reboot` service, if no
reboot is demonstrated, including when the operator declines, the lifecycle MUST be labelled **"enabled, restart not demonstrated"**
beside Delivered on the delivery card and in the trust display, wherever Delivered appears
for that machine. That labelled state is no difference from the declaration, raises no
lifecycle finding, and leaves the machine Delivered when its checks otherwise pass. A later
boot-identity change plus a re-check lifts the label. A user-scope unit without `Linger=yes`
is still a difference and a lifecycle finding.

On re-entry (`STG-9`), read every declared service's unit, and read enablement only for
`enabled-survives-reboot` services. Offer a reboot again only when the unit or its enablement
changed; a boot-identity change since the last check counts as a demonstration when re-checked.

**When `running-at-delivery` binds.** Each check that finds the service running MUST journal
the boot identity with that result. Its lifecycle binds on that boot until the boot changes;
a service never found running binds. An amendment that newly declares a service
`running-at-delivery` re-anchors it: from that amendment it counts as never found running, so it
binds until a check finds it running. Stopped on that boot is a lifecycle finding (`ARC-17`).
Stopped after that boot changed, having been found running on it, raises no finding and MUST
carry the note **"stopped since a restart, as approved"** wherever Delivered appears for that
machine. A boot change never clears a standing lifecycle finding; with that service's
`running-at-delivery` promise unchanged, a re-check clears it only when it finds the service
running. An edit that leaves the promise as it was neither clears a standing finding nor turns
a note into a finding. `ARC-17` says "after
the operator amends its declaration by a journaled act"; that re-check route remains. In a
session that places a secret, this note does not count for the post-placement demonstration
(`ARC-17`): a stopped service is a lifecycle finding there.

The reboot's settlement is `TauWeb.Dispatch.deliveryRebootResult`, read by
`TauWeb.Dispatch.settles` (ADR-0032). Its guard's pair is
`TauWeb.Dispatch.delivery_reboot_same_boot_refused` /
`TauWeb.Dispatch.delivery_reboot_same_boot_admitted_without_guard`;
`TauWeb.Dispatch.delivery_reboot_new_boot_settles` carries the admitted new-boot read, and
`TauWeb.Dispatch.delivery_reboot_failed_append_holds` carries a failed append across replay.
The companion omits this evidence clause's pending-check hold and lifecycle reads.

Where a host-key pin may come from is `TauWeb.Pins.Source` and what each source may pin is
`TauWeb.Pins.admits` (ADR-0032), with `TauWeb.Pins.installed_pin_from_authorized_source` over
every trace. The model-text trap remains `TauWeb.Pins.installed_pin_from_model_text_refused`
and `TauWeb.Pins.installed_pin_from_model_text_admitted`. The companion carries the dedicated
path, attest and `CHN-R7`, with `TauWeb.Pins.published_source_admitted` and
`TauWeb.Pins.published_rescue_refused` exercising the new source boundary. A pin taken at a
jump-host first contact
(`CHN-R6`) is not among `TauWeb.Pins.Source`'s cases (T45), and neither is one accepted under
`CHN-R5a`. The
pin-source and delivery-reboot settlement clauses of `ARC-43` are formalized, except that
`ready_to_reset` journals no pin of a read sharing the rescue boot's pin, which is Markdown-only
(`STA-20b`). The discovery refusals above, the written-root refusal among them, and their
connection to reset-offer and dispatch
withholding are also Markdown-only: the companion has no file-discovery or root-identity input.
The rules of
`place_secret` and `digest_secret` below are not, and this text is their home (ADR-0032, "Authority is per
clause").

`fetch_artifact` and `ready_to_reset` are **box-plane work**: they run under the box-plane
scope like any `exec`, recorded before transmission (`ARC-8`) and never approved per call —
what distinguishes them is that the harness composed the command, not that the operator sees
it. Only the reset that `ready_to_reset` goes on to offer is a cloud-plane typed operation.

**`place_secret` differs on both counts, and says so.** It takes arguments from the model —
which machine, the application name, a path, an owner, a mode, a secret name and a purpose —
and never the value; and each
placement is approved by the operator on a card the harness composes, which makes it an
operation approved on facts (`ARC-4`). The operator enters the value on that card. Every rule
here is non-waivable:

- **The value is the job's standard input and never an argument.** `STA-20` says the machine's
  record holds "the **command as received**", so a value in the command line is a value on the
  machine's disk and in the journal. It is not put in an environment variable, in shell text or
  in a diagnostic either.
- **The application association is recorded.** `place_secret` MUST name an application recorded
  on the named machine and MUST record that application name with the placement, separately
  from the secret name and in the pre-transmission facts. A name recorded only on another machine
  does not qualify.
- **The job wrapper's duty is `STA-20`'s.** `STA-20` says "the job wrapper MUST NOT write that
  input to any file but the job's destination". The destination receives exactly the entered
  bytes: no added newline, wrapper, or `KEY=` prefix.
- **The value never enters model context on the way in**, and a carried occurrence of it never
  appears in cleartext in the journal, the transcript, the job record, a log or a request to
  the app's origin. `SEC-5` says "a complete exact matching window is a
  carried occurrence unless every byte has demonstrated permitted provenance below."
  What is recorded before the bytes leave (`ARC-8`) is the command, the
  machine, the application name, the distinct secret name, the destination and the approval —
  and that a value was sent, not the value.
- **Custody at each final representation, the preceding bullet's cleartext rule included, uses
  the occurrence rule in `SEC-5`.** Before any
  reservation, persistence or placement dispatch, check actual kept records and required
  placement facts, including the machine, application name, distinct secret name, path,
  purpose and approval. Refuse a placement if a kept record already contains a carried
  occurrence of its value (an application inference key's own sealed mint terminal is not
  one: `SEC-5`), or if its required recorded facts would carry that value and
  cannot satisfy custody without changing those facts. Independent structure supplies no
  refusal. The card says to mint or choose a different value at the service and offers no
  override or route through command text. Refusal wording and parser diagnostics MUST NOT
  quote or interpolate entered bytes. Malformed, stale, rejected and cancelled transfers
  retain protection through final answer construction and clear at their required boundary.
  Preserve the ordinary callback, report object, state, cards, sessions and placement listing.
- **A value equal to a credential the harness holds is refused** (`SEC-5`). Without that, a
  steered model asks for the vendor credential or the seed to be written where it has root, and
  `CNF-12` has something to send after all.
- **A value below the minimum in `SEC-5` is refused**, with its no-override message.
- **An unsafe destination is refused**: a mode that lets any account but the owner read the
  file, and a path that is a symbolic link or passes through one. An existing file MUST be
  refused unless the placement records name it as this placement; placing a new secret must
  not overwrite unrelated data. A placement record carrying an operator report (below) still
  names its file for the rotation of that placement, at the same machine, application name,
  secret name and path. The harness records each placement's time later than that of every
  placement record already at that machine, application name, secret name and path, whatever the
  device clock reads, so a reported record and a later placement there never share one.
  A later `place_secret` at a machine, application name, secret name and path already named
  by a placement record is a rotation there, even if the earlier placement's job never
  succeeded. A machine here is its recorded seed and machine index together. This admits
  no overwrite at another destination and waives none of the destination checks above.
- **`ARC-17`'s placement gates hold** — the fixed lockdown checks first, and the findings that
  refuse a secret. The card lists every lifecycle finding standing on the machine and says that
  placement clears none of them.
- **The card restates every acceptable weaker mode standing on the machine's bound set**
  (`SEC-14`), states the root-shell caveat `SEC-5` attaches to row 12, and shows the name and
  purpose and application name as what the model asked for, not as the harness's description.
- **On a multi-tenant machine (`ARC-36`) the card states `ARC-37`'s rule** — no spendable key
  material on this machine — and the operator confirms the value is not spendable before it is
  sent; without that confirmation nothing is placed. The harness cannot classify a value, so the
  confirmation is the operator's, recorded with the placement. A `place_inference_key` card
  carries `ARC-36a`'s classification question instead (`ARC-1b`).
- **The placed secret is listed in the trust display** until it is rotated or the machine is
  destroyed (`SEC-6`; at LNVPS, the vendor's confirmed deletion, `SEC-5` row 12), or until the
  operator reports it revoked (below), when it moves to history labelled operator-reported.
  A correction below restores its live listing unless independently ended, retaining that history.
  A first placement is listed, and its reference required, from the approved record made
  before its bytes leave, whatever its job then does. A nonzero exit, a job that stays
  unresolved, a disposition or a late completed record of a disposed call ends neither
  that listing nor that required reference. A
  rotation's new placement is listed from the record made before its bytes leave, whatever its
  job then does, and until `SEC-5` records that old placement's rotation it stays beside the new one as it
  was, listed live or in operator-reported history.
  After a Restore the display starts from the placement records the sheet holds (`STA-16`), listing
  a record with an uncorrected operator report in that history, never live; a corrected
  placement not independently ended is listed live as well as keeping its report history. Machine
  records may add entries, visibly labelled as machine-reported and advisory, but MUST NOT
  remove any. An absent file stays listed; absence, scan re-arm, a machine's claim of removal
  and the stop that stands in for a destroy (`ARC-22`) are not rotation or destruction.

A key the operator minted at its service with a cap, or one the operator can revoke there, is
the best practice, and the card says so. The harness mints a key for an application only as an
application inference key, through `place_inference_key` under `ARC-1b`; such a key is the
application's credential, not a harness credential on a machine (`ARC-1`). A
rotation's card says, before the operator approves it, that the rotation is not a revocation, and
that revoking the old value at its service is the operator's act, which the harness does not
verify: `SEC-5` says "The rotation claims neither revocation of the old value at its service nor
erasure of its copies".
The card MUST name each placement the rotation would end, by machine, application name,
secret name, path and placement time. Its no-revocation statement covers every such
placement's value, including an earlier attempt's value.
The set is the one fixed at the record made before its bytes leave. If it differs from
the set the approved card named, nothing is sent and a new card is composed.

**Re-arming after store loss or report correction is harness work.** On binding a session after
local-store loss, every placement the sheet records on that bound set's machines without an
uncorrected operator report, and not independently ended by rotation or confirmed destruction,
MUST have its required reference re-armed by `digest_secret` or the local paste below before
any model command or collection of old or new job records can release output to either the
model or the transcript on that bound set. The same procedures apply to the future required
reference restored by a report correction below. An uncorrected reported placement has no
required reference, and neither `digest_secret` nor the paste arms one for it. A placement
independently ended by rotation or destruction is not re-armed, even when its report and
correction history remain on the sheet. An ended placement without a report is not on a later
sheet; on each machine whose machine state carries the `reference_ended` mark, every job record
from before the loss stays withheld (`SEC-5`), and re-arming the other references releases none
of it. `digest_secret`
remains the default re-arm path. It reads the recorded path, refuses a
symbolic link or a path traversing one, writes nothing to the placement, and outputs only SHA-256 of the file's bytes
and their byte count, never the bytes. Normal machine-side capture remains `STA-20`'s; its
raw digest output MUST reach neither model context nor transcript, which receive status only.
The browser constructs the reference with a fresh browser-only key under `SEC-5` row 23;
no harness secret is sent to the machine. An entry known only from machine records requires
an explicit operator act before arming its reference.

Re-arming uses `SEC-5`'s occurrence rule: "It introduces no serializer-language admission test,
credential classification, entropy assessment, secret kind or additional minimum." A
machine hash and byte count require no syntax certificate or classifier result. Apply
custody to actual kept records before arming: a carried occurrence leaves the reference
unarmed, the machine path offering the local paste and a refused paste leaving rotation
through `place_secret` as the way on once its placement gates admit it. A wholly permitted
coincidence supplies no refusal. The digest path remains the default, with the existing
minimum, fallback, disposition and reference-preservation rules. The local paste writes
nothing to the machine; no scan material goes to the page, machine or sheet.

The same job MUST run immediately after placement, cross-checking the browser-held value's
hash and byte count. A mismatch is visible and MUST NOT silently replace the browser's
reference. With an intact store, later sessions retain that reference: a machine report cannot
overwrite it. After store loss or a report there is no old reference with which to detect every rewrite.
A machine-derived reference MUST be labelled **"re-armed from the machine's report"**, never
"protected" or proof that the original value was recovered. It covers no forgotten placement.
Further changed-file detection policy remains open in T48.

If the file is absent, changed against an intact reference, the digest job fails, `STA-24`
refuses it, a disposition leaves its outcome unknown, or the machine-reported byte length is
below `SEC-5`'s minimum, the harness MUST offer a visible fallback card: the operator may paste
the secret locally to create a fresh reference under `SEC-5`. Refusal or disposition alone
leaves the reference unarmed. While a destructive reinstall or abandonment disposition stands
on a machine (`STA-24`), the card is offered at once for every known required placement on it
whose reference is unarmed, the disposed digest's included, and says that rotation waits until
`STA-24` and `ARC-17`'s placement gates admit it. Where the commands the machine needs (its
install, or a fix for a finding that refuses placement) wait on these references, the card
says that neither a reinstall nor the stop that stands in for a destroy (`ARC-22`) ends that
wait. Under either disposition, at a vendor that offers the operator no destroy route, the
card offers no destroy and says the secret stays listed until it is rotated or the vendor's
deletion is confirmed, or until the operator reports that placement revoked (below), when it
moves to history labelled operator-reported.
A digest record of a call named by a destructive disposition arms nothing, whenever collected;
it is journaled and shown and cross-checks a paste. A digest result that arrives after the
paste, a disposed digest's record among them, is a cross-check only: a mismatch is visible
and MUST NOT replace the pasted reference. A pasted reference owes no new digest after the
reset. Under a destructive reinstall without a paste, no digest is
composed or re-issued for that machine's unarmed placements until one operator act after
the reinstall restarts the re-read for all of them: a refused digest as a first issue, a
disposed one as the operator's re-issue, never automatically. Offering or accepting the
paste neither delays the continuation nor lifts a restriction of `STA-20` or `STA-24`.
Under abandonment, clearing this gate does not resume the abandoned setup.
The paste writes nothing to the machine and is not a placement or rotation. Rotation goes
through the full `place_secret` ceremony. Re-arming neither reapproves the restored declaration nor any weaker mode; until the operator does,
`place_secret`'s card restates the restored state as "unknown since export" (`STA-16`).

Model `exec` across the bound set MUST wait while any known required placement reference is
unarmed. Only harness jobs whose output goes to **neither** model nor transcript are exempt;
read-only work, reconnect records and a job merely hidden from the model are not loopholes. The
delivery check's harness-composed reads are such jobs: they release their verdict and findings,
never their raw output, so a re-check runs while a reference is unarmed and a rotation that waits
on it is not held by this barrier.
Unscanned output is withheld under `SEC-5`, with no automatic retry authority added to `STA-6`.
After Restore the harness asks whether secrets were placed since export, with no answer
preselected; **"Not sure" is treated as yes**. It displays unknown coverage and restates it at
later irreversible acts under `STA-16`, but that unknown inventory does not itself block
work once all known required references are armed.

**A destroyed machine's references stop being required; the wait lifts only itself.** Once
`SEC-5` retires a destroyed machine's references (`SEC-5` says "the row 23 scan key and
reference of every placement on M end"), the re-arm above and the `exec` wait no longer require
its placements, and nothing re-creates them: the fallback card is no longer offered for those
placements, and a paste or late digest record arms nothing for them. Retiring that wait lifts
this one prerequisite. It clears no command hold, resource barrier, pending check, other
unarmed-reference requirement, destructive restriction or unknown command outcome. It does not
shrink an actual session's membership and authorizes no new contact with the destroyed machine.
Fresh output still owes every other release prerequisite; its scan is `SEC-5`'s, and `SEC-5`
says "Destruction never counts as a scan: bytes withheld before it stay withheld".

**A rotation ends the old placement's wait; what was withheld stays withheld.** A rotation's new
placement's reference is required from the record made before its bytes leave, whatever its job
then does, since from that record on its bytes may have left: `STA-4` says an intent with no
terminal record means the call "may have been sent, never that it was not". An old placement
without an uncorrected report keeps its reference required beside the new one's until `SEC-5` records
that old placement's rotation, and output owes both references. Once `SEC-5`
retires the rotated placement's reference (`SEC-5` says "P's row 23 scan key and reference end,
and nothing re-creates them"), the re-arm above and the `exec` wait no longer require that
placement, a paste or late digest record arms nothing for it, and the new placement's reference
stays required alongside every other placement the act did not end. The same wait retirement
applies to each additional placement whose rotation that act records under `SEC-5`:
"The same journal act also records the rotation of every earlier still-live placement without a report".
Retiring that wait lifts this one prerequisite and clears no command
hold, resource barrier, pending check, other unarmed-reference requirement, destructive
restriction or unknown command outcome. Fresh output still owes every other release
prerequisite; its scan is `SEC-5`'s, and `SEC-5` says "A rotation never counts as a scan: bytes
withheld before it stay withheld".

**An operator report ends one lost-key placement's wait; what was withheld stays withheld.**
After revoking a placement's key at its service, the operator may report that one placement
revoked while its required reference is unarmed, which is when the `exec` wait above stands for
it.
The harness trusts the report as the operator's statement that the service revoked the
right credential, not as service evidence. The card names the placement by machine, application
name, secret name, path and placement time, and says that a mistaken report could expose a
still-valid key in later output and understate live exposure, that a true one erases no
bytes, copies, earlier model access or earlier disclosure, and that correction can restore
future protection only, leaving the interval without an active scan requirement and any output
already released.
The report is journaled before it
takes effect: `STA-3` says "If the append fails, the transition does not occur." The reference's
state is read at that journal act, so a re-arm journaled before it refuses the report. The card
is not offered for an armed reference, which keeps its scan until a rotation, destruction or
local-store loss ends it; once that reference is unarmed again, after a local-store loss for
instance, the report is offered again. A placement whose key was revoked at its service while its
reference is armed is ended by a rotation that records that placement's rotation under `SEC-5`,
once `ARC-17`'s placement gates admit it, or by destruction. Once the report is
recorded, that placement's required reference ends: the re-arm and the `exec` wait above no
longer require it, a paste or digest record arms nothing for it while the report is uncorrected,
and the trust display moves it
from the live listing to history labelled operator-reported, never "retired" or "rotated". It
ends that placement only. Another placement keeps its own reference and wait even when it holds
the same bytes or names the same application, secret name or path, a later placement at that
path included, and an application and its provider stay listed while a live placement without an
uncorrected report names them (`TRU-E12`). The report lifts no `STA-20` or `STA-24` restriction, replaces no destructive
disposition, establishes no operation's outcome, authorizes no retry (`STA-6`), restores no
ended runtime authority, and clears no command hold, resource barrier, pending check or other
unarmed-reference requirement. A missing file, a changed pin, a reinstall, a new installation
and the stop that stands in for a destroy (`ARC-22`) never produce it. Replay derives it only
from its journal record. The sheet carries it (`STA-16`); a sheet exported before it restores the
wait. Its scan ends under `SEC-5`: output withheld before the report stays withheld, and output
produced after it is no longer compared against that placement's reference but owes every other
reference and release prerequisite, subject to a later correction below. After a mistaken report
the operator may also revoke the key at its service, rotate the placement once its placement
gates admit it, or destroy its machine. A rotation claims no revocation at the service (`SEC-5`),
and none of these recalls output released after the report. Where the wrong placement was
reported, the right one needs its own report, offered on the same terms.

**A report correction restores future protection, not the past.** The operator MAY correct an
uncorrected revocation report for a placement not independently ended by rotation or confirmed
destruction. The correction MUST preserve the original report and its timestamp and append the
correction separately as a later journaled fact. It MUST restore a future required reference,
initially unarmed, before affected output can be released. Eligibility, including the exact
placement and report being corrected and the absence of an independent end, MUST be evaluated
against the state at the durable append; a stale card cannot correct a placement ended before
that boundary. If the append fails, the previous report state, listing and release behavior
remain in force and the failure MUST be shown. No second approval ceremony is required merely
because correction tightens protection.

From that boundary, affected model work waits on the restored reference under the set-wide
`exec` rule above. Every publication path to model or transcript MUST consult the current
protection state before release, including output prepared, ready or checked before correction
but released afterward. An earlier preparation or check supplies no bypass. Fresh re-arm or an
ordinary rotation must meet its prerequisites before the restored requirement permits release;
`SEC-5` owns the scan and the permanent withholding of earlier withheld output. Correction
MUST NOT recall, recover or erase released output, release previously withheld output, erase
history, supply a retroactive scan or claim the service reversed a revocation.

Re-arm MUST construct fresh scan material under the procedures above, never resurrect a retired
scan key or reference. Only a digest dispatched for this restored requirement after the
correction may arm it; an earlier digest is status or a cross-check only, and a disposed digest
still arms nothing. A local paste likewise arms only the current required reference. The
minimum, custody checks, fallback, machine-report provenance and coverage limits, immediate
placement cross-check, late cross-check, disposition and no-overwrite rules above all apply.
Correction grants no contact, session authority, approval, command or retry, clears no
resource barrier, command hold, pending check or disposition, and revives no independently
ended placement. Another placement's reference is unaffected, even with equal bytes.

The display is `SEC-6`'s; the provider-listing predicate is `TRU-E12`'s. Report and correction
history survive replay, Export and Restore under `STA-16` and the credential format, including
any independent end before or after correction. A later report remains offered only while the
restored required reference is unarmed, under the report rule above; it adds a later report
fact without rewriting the original report. Neither correction nor re-arm repairs forgotten or
omitted placements or missing exposure-ledger edges
([ADR-0075](./docs/adr/0075-report-correction-restores-future-protection.md)).

The model's tool set on the LNVPS path is exactly four: `exec` (a box-plane command it composed),
`request_harness_job` (`fetch_artifact`, `ready_to_reset`, `place_secret` or
`place_inference_key`, by name, with the arguments that job admits),
`request_typed_operation` (a cloud-plane operation, approved on facts), and `done`. Each names
its machine (`ARC-7`). There is no tool by which the model
reports a value, so a wrong or hostile report cannot pass `CNF-24` or pin a key. A model in
`ARC-31b`'s candidate order MUST be able to call this tool set — on the aggregator's list that
is the `tools` entry of `supported_parameters`, which `eligible-set.py` reads
(`docs/findings/2026-09-22-provider-routing/`).

## Briefs

**ARC-9** A brief is a document of prose plus example commands, in the shape of an agent
skill. The AI reads it and decides what to actually run; it MUST NOT be executed verbatim
([ADR-0001](./docs/adr/0001-briefs-are-instructions-not-scripts.md)). A script stops dead
at the first surprise — a changed image name, a package that will not install, a service
that will not start — and the AI exists precisely for the surprises. A setup nobody can
finish sends the operator back to a custodian, which is worse than the risks this design
accepts.

The cost is paid honestly: what runs is not known before it runs, which is what forces
approval to draw on structured facts from the cloud plane rather than on command text.
Adaptations also do not accumulate — the same problem may be solved differently on two runs,
and the library does not improve on its own.

**ARC-10** A brief MUST be safe to re-run from the top. Since the AI improvises, there is
no fixed step list to resume against; the recovery path for an interrupted brief is
**reconnect, read the machine's state, and continue from what is found**. Convergence is
therefore an authoring rule, not a subsystem, and a declarative distribution (`ARC-24`)
makes it close to free.

**ARC-11** Briefs MUST ship inside the signed application bundle
([ADR-0005](./docs/adr/0005-briefs-ship-in-the-signed-bundle.md)). Nothing fetches a brief
at runtime and operators cannot supply their own; an operator's **goal** is not a brief
(`ARC-11a`). A brief is prose that steers a model,
which is prompt injection by design, and every machine reads the same brief — so whoever can
change one reaches every machine at once. That defeats the honest-majority assumption rather
than being absorbed by it: n honest, competent models faithfully following poisoned
instructions all produce the wrong machine, and agree with each other perfectly while doing
it. The brief is the one component where diversity buys nothing, so it is locked instead.

**ARC-11a A goal is the operator's own instruction, and no brief is required to act on one.**
A session MAY work from the operator's **goal** alone — what they want, in their words — with
no brief keyed on any of it and no tenant
([ADR-0034](./docs/adr/0034-general-case-first-tenants-are-optional-skills.md), amended by
[ADR-0074](./docs/adr/0074-explicit-personal-goal-reuse-relaxation.md)). Its reach and
permitted sources distinguish it from a runtime-supplied brief:

- **A goal steers one session's bound set and nothing else.** It MUST be journaled with that
  session, together with where it came from. It is never shipped.
- **Explicit personal reuse carries instruction text only.** Where every target profile
  permits goals and declares no independence bound, the harness MAY let the operator
  explicitly select their own retained goal text from the same local store for a new session.
  Goal text in ended history that the operator's own local-store backup restored on import
  (`STA-16`) counts as retained in the importing store; its shown and journaled source names
  that import.
  Before session admission, the harness MUST show the selected instruction text, its source and
  intended target, and let the operator edit the text. It MUST journal the selection,
  source/provenance, chosen text and any edits with the receiving session before admission.
  The selected instruction, after any edits, becomes that session's own recorded goal.
  Reuse transfers no approval, credential, binding, limit, execution outcome or authority.
  The harness MUST establish the receiving session's authority, binding, limits, approvals
  and applicable weaker-mode acceptances normally.
  Repeated unsigned personal text can repeat the same mistake across the operator's sessions;
  declared independence bounds still exclude that common mode, and their profiles use signed
  briefs.
- **Selection is not continuation or replay.** A failed or ended source session conveys no
  approvals or continuation authority. Selection MUST NOT trigger command replay; it promises
  neither that earlier commands will rerun nor that earlier results apply to another machine.
  Returning to an eligible interrupted session is a separate operation under `STA-23`, never
  selection of a goal for a different session.
- **A goal is never imported or shared.** The harness MUST NOT offer automatic cross-session
  propagation, loading a goal from elsewhere, sharing between operators or a marketplace of
  unsigned templates. Explicit personal selection above is the only cross-session reuse
  permission.
- **A goal MUST be refused for a machine under a profile that declares an independence bound.**
  No operator act waives this refusal.
  There the same instruction would steer several members at once, which is the common mode
  the bound exists to exclude; such a tenant ships briefs.
- **What the model reads while acting on a goal informs and never authorizes.** A project's
  README is fetched external content (`SEC-8`, `ARC-28`); its source is recorded with the goal.

Acting with no brief is an acceptable weaker mode (`SEC-14`): a brief is the best practice,
used when the bundle has one and shown as missing when it does not.

*What this requirement used to say* was "A goal is never imported, shared or reused", the
blanket rule recorded in ADR-0034. ADR-0074 partially supersedes it with the explicit personal
selection permission above.

**ARC-40 The publisher writes and signs every brief today, and that is a power worth naming.**
("Signs" is the glossary's *Signed bundle*: compiled into the served build until `OPN-15`
closes.)
Because briefs ship in the bundle (`ARC-11`), the publisher decides **which tenants can exist**
and **when a tenant's change reaches operators**. A tenant is otherwise independent — it supplies
its own software and its own security requirements
([ADR-0016](./docs/adr/0016-the-harness-isolates-and-counts-tenants-set-thresholds.md)) — but it
cannot ship a brief fix, add a vendor, or appear at all without the publisher agreeing and
cutting a release. What the publisher does not decide is whether an operator can act at all: a
goal needs no tenant (`ARC-11a`, `ARC-44`).

This is a **bootstrap seat**, in the same sense as `CHN-11`'s relay: held because there is nobody
else yet, not because the design wants it there. The trajectory is the one agent skills took, and
`ARC-9` already borrows their shape — a curated first-party set first, third-party authorship
after. `ADR-0005` reaches the same place from the other direction when it rejects multi-author
briefs "for now" because an ecosystem cannot be bootstrapped by one project.

**What must survive every step is `ARC-11`'s actual property**: briefs are locked and never
fetched at runtime. What changes as third-party briefs arrive is *who the operator trusts for a
brief's content*, and that is a trust-tier question to answer when it arrives rather than to
guess at now. Until then the honest statement is that the publisher's entry in the added tier
covers governance as well as compromise (`TRU-A1`).

The format is **not** shared with lnrent. That project's *recipes* are executables its
daemon runs with high privilege; these are prose that must never be run as written, and no
format spans both. The real relationship is a **layering** — one of these documents can tell
the AI to invoke an lnrent hook as a deterministic tool. The library is not shared either:
each project ships its own set inside its own bundle.

**ARC-44 Every machine runs under a profile, and a tenant is optional.** A tenant is
skill-shaped content compiled into the signed bundle — briefs, and presets for the facts its
machines carry — and the harness works with none
([ADR-0034](./docs/adr/0034-general-case-first-tenants-are-optional-skills.md)). A machine with
no tenant runs under the publisher's built-in **ad-hoc profile**
([`docs/tenants/ad-hoc/profile.md`](./docs/tenants/ad-hoc/profile.md)), which fixes the access
model at maintained, resolves machine class under `ARC-36a`, and uses the operator-approved
per-machine declaration under `ARC-39`.

Three facts the harness acts on exist for every machine either way: its machine class
(`ARC-36a`), its access model (`ARC-27`) and its delivery declaration (`ARC-39`). Class and its
provenance follow `ARC-36a`; the other facts are preset by a profile or approved by the operator
in plain language. Each MUST be journaled with the machine before anything is installed on it.
A tenant's presets make that path faster and more reliable; they are never a precondition
for it.

## Sessions, binding, and diversity

**ARC-12** A **session** is one run of the harness under one set of model weights,
responsible for its **bound set** — one machine by default. Its lifetime and resume are
`STA-23`'s; its context can be reconstructed after execution loss. It is one context: whatever any
machine of the set returns is read by the model that commands all of them. A federation is
provisioned by several concurrent sessions on a single device
([ADR-0009](./docs/adr/0009-one-device-concurrent-sessions-batched-approval.md)). The
binding rule and its enforcement are `SEC-1`. The figure shows the default, a set of one per
session.

```mermaid
flowchart LR
    OP([Operator]) -->|"binds, before any<br/>channel access"| S1
    OP -->|binds| S2
    OP -->|binds| S3
    subgraph DEV["One device"]
        S1["Session 1<br/>weights A"]
        S2["Session 2<br/>weights B"]
        S3["Session 3<br/>weights C"]
        CO["Post-harness machinery<br/>profile-declared, no channel ever"]
    end
    S1 -->|"keypair 1 only"| M1["Machine 1"]
    S2 -->|"keypair 2 only"| M2["Machine 2"]
    S3 -->|"keypair 3 only"| M3["Machine 3"]
    S1 -.->|"cannot authenticate"| M2
    CO -.->|"profile-declared<br/>credential, after delivery"| M1
    CO -.->|"profile-declared<br/>credential, after delivery"| M2
    CO -.->|"profile-declared<br/>credential, after delivery"| M3
    SC["Scanner<br/>no credential, no channel"] -.->|"public surface only,<br/>through the relay"| M1
    SC -.-> M2
    SC -.-> M3
```

**Why one device.** The separation that matters is between models, not between pieces of
hardware. The device is already a trusted party, so putting five sessions on it adds no
party that was not already trusted. Requiring five devices would defend against a
compromised phone while guaranteeing that an operator who owns one phone never finishes
setup.

**Why concurrent.** Sequential provisioning multiplies elapsed setup time by the machine
count; concurrency can reduce that cost while the browser is scheduled. `STA-23` says
"Phones may freeze or discard the page without a final callback; no background execution window, memory survival, socket continuity or timely cleanup is promised."
Concurrency grants no background execution window or phone-awake requirement.
`SEC-1` says "A session is given exactly the keys of the machines in its bound set and no other, so a session cannot authenticate to a machine outside its set, and the refusal comes from SSH rather than from the harness declining to call its own transport."
Simultaneity does not change which session touches which machine. Inside one session it is
otherwise: `SEC-1` says "**A bound set is one unit of harm and one model context.**"

**ARC-13** Concurrency MUST be bounded for mobile. The archived specification already rates
mobile memory pressure as a high risk and defaults its command-worker pool to one on
mobile; five concurrent sessions each holding a model stream and a remote session need the
same treatment, and so does one session holding a channel to each machine of a larger bound
set. **No number has ever been measured**, and the LNVPS path's acceptance runs exactly one
session with one machine, which makes it the only cheap opportunity to learn whether five is
possible — `CNF-45` requires the measurement.

**ARC-14** A trust domain MUST be counted at **three configured layers**, never as one blended
number ([ADR-0007](./docs/adr/0007-trust-is-counted-in-two-layers-and-shown.md)):

- **Weights** — the model itself. Two machines on different weights survive one set of
  weights being backdoored, even through a shared proxy.
- **Proxy** — the aggregator routing the request. A compromised proxy can alter every
  prompt and response it carries, whatever weights sit behind it.
- **Provider, requested** — the party that actually runs the inference behind the aggregator.
  The harness **requests** a provider in the call itself, the same way it requests a model —
  per session, and so one for every machine of that session's bound set — using the aggregator's routing object — `order`, `only`, `ignore`, `zdr` among its
  fields, documented on its `api-docs` page and absent from its `llms.txt`, both read
  2026-09-23. On the procured path this is the selected candidate's provider (`ARC-31b`).
  The display shows what was requested.
  **The aggregator may override it**, and its documentation scopes that to the few models with
  routing rules it enforces — some Anthropic and Gemini variants — while keeping the `zdr`
  request; when measured, an unsatisfiable request was refused rather than rerouted
  (`docs/findings/2026-09-22-provider-routing.md`). Either way it is no new trust, since
  `TRU-E2` already names the proxy as able to alter everything it carries.
  This is the same shape `OPN-4` reached for weights: configured and unverifiable is a
  better-shaped gap than observed with no source.

*What this layer used to be.* It was **observed** — read off a response header after the fact —
and the header it was specified around was a **different aggregator's**, recorded while that one
was still the candidate. The chosen aggregator exposed no equivalent when checked on 2026-09-05
(`TRU-E3`); on 2026-09-22 a `provider` field appeared in its responses to a `provider.only`
request, following the pin (`docs/findings/2026-09-22-provider-routing.md`). Requesting the
provider replaces a signal that did not exist with one the harness controls. Whether the request
was honoured is still not observable independently of the proxy — the field is its report
(`TRU-E2`), compared and never counted (`SEC-9`) — and nothing a response carries can make it
so; `OPN-23`'s standing ask is now for the report's semantics and its name mapping.

A 3-of-5 federation on five sets of weights behind one proxy is 3-of-5 against backdoored
weights and 1-of-1 against a backdoored proxy. Both numbers are true; one number would be a
lie about whichever layer is thin, and the thin layer is the one that gets exploited. A
**collision** — two machines sharing a domain at any counted layer — is *shown, not
blocked*, because procured inference shares a proxy by design. The machines of one bound set
share every layer by construction, and are shown as one unit (`SEC-1`).

**ARC-15** The machine creations a setup names are known before anything starts, so their
approvals MUST batch:
one screen showing the whole setup and its true recurring cost — each session's bound set,
machine by machine, and any jump host a first contact will need (`CHN-R6`), with what it
costs. Approvals placed on the setup screen under their owning rules MUST be presented
together, rather than as sequential confirmations. Shared presentation does not authorize facts
unavailable for approval; the one exception is `CHN-16`'s advance approval of a server host
resolved after this screen, an owner-directed amendment
([ADR-0079](./docs/adr/0079-setup-approval-server-destination-relaxation.md)). A machine added
to a bound set afterwards is one operator act per machine, through the mid-flight queue, on the card `SEC-1` describes. An untyped call's scope
rides the same rules — approved with the up-front batch when the brief names the service,
joining the mid-flight queue when one is discovered later. **No untyped call runs before its
scope is approved.** When an untyped vendor scope's local permission closes is `SEC-4`'s. Five concurrent workers producing interleaved popups on a phone is
modal fatigue in its purest form, and the operator cannot tell which machine is asking.
A replacement that the in-setup replacement rung orders at LNVPS (`ARC-22`) is a new approved
entry of the same setup, with its own approval and original structured facts; it is never a
re-order of the old entry or a new label for the old machine. A different entry replacing a
never-sent entry of a one-machine setup in its live session (`STA-22b`) is a separate route:
one operator act through the mid-flight queue, bound to that session, on the card `SEC-1`
describes for an added machine, which also names the entry it retires and the replacement's own
structured facts. What makes the replacement distinct from the entry it retires is
`STA-22b`'s. Where an earlier preparation step of the retired entry is unresolved, the card
shows it as `STA-24`'s card for a different entry does, which “shows the unresolved sibling and
that it may be billing”, and, where the replacement owes its own step of the same kind, says
that it is its own step, such as its own email submission (`STG-21`), and where the old step is
an email submission, that its verification link verifies nothing for the replacement. Where
both entries use one vendor account and the replacement's step of that kind itself names no
per-entry resource or key, `STA-22b` says it “repeats that step even when its call or request
bytes differ”, that step being the old entry's; the card, in place of calling it the
replacement's own step, says that it waits for the old step's terminal record and is then sent
only as `STA-24` permits. The replacement is never a re-order of the old entry or a new label for it.

**ARC-16** Recovery is a ladder. Retry; then escalate to a stronger model behind the same
proxy; then destroy the machine and restart under a different domain, which costs a server.
Successor-set selection belongs to `SEC-1`.

Conceptual recovery navigation: “Retry” routes through [STA-5/STA-6](./03-state-and-recovery.md#durable-state)
and [STA-8/STA-24](./03-state-and-recovery.md#durable-state).
`STA-5` says “No retry classification bypasses STA-8/STA-24.” `STA-6` says
“Box-plane work is never-retry-automatically.” `STA-8` says “It MUST NOT be retried
automatically and no timer may clear it.” `STA-24` says “A re-issue under either is the
operator's explicit choice”. The LNVPS third rung takes the form `STG-17` gives it
([tw-ae7](./.beads/issues.jsonl)). Once admitted (`STG-17`), the third rung's machine at LNVPS
is stopped, not destroyed, and its exposure stands until its deletion is confirmed; the vendor
stand-ins, the rung's form and its order at LNVPS remain
[ARC-22](#post-harness-machinery-and-finishing-a-setup)'s.

```mermaid
stateDiagram-v2
    [*] --> Working
    Working --> Stuck: model cannot finish
    Stuck --> Retry: rung 1
    Retry --> Working: succeeds
    Retry --> Escalate: still stuck
    Escalate --> Working: succeeds — re-bound to<br/>the successor session
    note right of Escalate
        Free at the PROXY layer only.
        The stronger model is NEW WEIGHTS
        on this machine. Where a profile
        declares an independence bound it is
        permitted only inside that bound;
        elsewhere it is counted and shown. SEC-1.
    end note
    Escalate --> Destroy: still stuck
    Destroy --> [*]: machine destroyed,<br/>exposure ends with it
    note right of Destroy
        Never handed to another session.
        Costs a server. At LNVPS, once
        admitted (STG-17), a stop stands in;
        the machine stays shown existing and
        billed, and its exposure stands,
        until deletion is confirmed. ARC-22.
    end note
```

Partial failure is the normal case and MUST be a coherent state the operator can act on,
not an error.

## What a session delivers

**ARC-17** A session's deliverable is a machine that is provisioned, hardened, running the
software its declaration calls for **in the state that declaration calls for**, reachable,
and **shown to be locked down** by a lightweight self-directed pentest — default credentials,
sshd posture, and everything `ARC-39`'s declaration names
([ADR-0011](./docs/adr/0011-the-ai-delivers-a-locked-down-machine.md)). Hardening is a
property the session demonstrates, not a step it reports having performed.

**Delivered, or handed over with findings — never something between.** A machine is
**delivered** only when the delivery check finds no difference from its declaration in force
and the fixed lockdown checks — default credentials and sshd posture, from the signed lockdown
checklist (`OPN-14`) — pass, with `ARC-43`'s evidence labels where applicable. A finding is
cleared by a re-check and by nothing else: after the
machine is fixed, or after the operator amends its declaration by a journaled act. A finding is
never accepted in place of an amendment, and an amendment cannot widen what the harness gates —
it cannot declare spendable key material on a multi-tenant machine (`ARC-37`, ADR-0030's first
guard). A machine restored from a sheet after store loss does not carry its findings: the sheet
holds none (`STA-16`), so its findings show as unknown, and no secret is placed on it, until a
re-check. A machine restored from an imported local-store backup is treated the same way, since
the backup can predate a finding (`STA-22b`). The
operator MAY take a machine while findings stand. That machine is **handed over
with findings**: it is not delivered, it MUST NOT be described as locked down, each finding
stays shown until a later check clears it, and no application secret is placed on it while a
finding other than a lifecycle finding stands — the rule below, applied by `ARC-43`'s
`place_secret`.

**A stopped service is a finding, and it does not refuse a secret.** A declared service that a
harness-composed read does not find in its declared lifecycle is a **lifecycle finding**
except for `ARC-43`'s labelled evidence states (its stopped-since-restart note does not count
in a placing session's post-placement demonstration),
whenever that read runs — at a delivery check or a later re-check, whether or not any secret is
placed on the machine, and whether or not the service needs one to start. It is a finding like
any other: the machine is not delivered while it stands, it stays shown, and only a re-check
clears it. It does not refuse `place_secret`, in the session that built the machine or in any
later one: the harness does not know which service a secret is for, and a refusal would block a
first key and a rotated one alike. Every other finding, a lockdown finding included, still
refuses placement, and the fixed lockdown checks MUST have passed first. Whether a finding is a
lifecycle finding follows from the declaration field that produced it (`services`), never from
the model. A session that places secrets demonstrates the declared lifecycle after its
placements, and delivery rests on that demonstration; placement itself clears no finding.
A session that places a secret MUST find every `running-at-delivery` service running after its
last placement; the note "stopped since a restart, as approved" does not count. A
session that ends before its final demonstration leaves the verdict of its last check standing,
shown with any placement made since.

**ARC-39** Every machine MUST have a **delivery declaration**: a statement of what must be true
of the finished machine, approved before anything is installed on it. A tenant's profile presets
it. With no tenant the model proposes it from the operator's goal (`ARC-11a`), starting from
the ad-hoc profile's signed minimum — sshd and nothing else — and the operator approves it in
plain language. Either way the approved declaration is journaled with the machine, and the
journaled one is the declaration in force (ADR-0030's second guard). The lockdown check and the
scanner measure the machine against it, and **the finding is a difference from the
declaration**, never a property the harness assumed.

**The declaration schema is an internal contract, not a required user form.** When the operator
approves a proposed declaration (the no-tenant case above), the approval MUST present the
declaration's meaningful effects in plain language. It MAY read as an installation preview
combining the declaration and the setup's other records: what will be installed, who can reach
it (public listeners and access restrictions), startup and restart expectations, which
application secrets it needs and where they go, known costs, and how completion is judged,
with any limits of that delivery claim. This combines presentation only: it adds no schema
field and moves no ownership. Departures from the ad-hoc profile's signed minimum MUST be
prominent; the structured declaration MUST remain available in details. The signed rendering in
`bundle/lockdown.toml` keeps its field meanings and evidence limits, and the preview shows those
limits rather than claiming more.

That approval MAY occur on `ARC-15`'s single setup screen; `ARC-15` says "approvals MUST batch:
one screen showing the whole setup and its true recurring cost".
The exact accepted declaration MUST be the one summarized, and MUST be journaled with the machine
before anything is installed. Changes to exposed services or other approved facts MUST be shown
before acting on them, under their own approval and amendment rules. This presentation
changes no approval authority, timing, target or durable-record guard; unspecified facts and
failed authoritative checks MUST NOT become success.

**A proposed declaration carries no check the model wrote.** The model proposes typed values
such as ports, service names and hosts; the operator approves them. It never supplies the
procedure that measures them. Its `required` and `drift_checks` fields are the explicit empty
set or entries drawn from the signed bundle. A check the model composes may run through its
own `exec` and be shown beside the declaration as a report (`SEC-2`). Neither success nor
failure counts toward Delivered, creates or clears a finding, or blocks delivery or secret
placement. Such commands MUST NOT be retained for automatic re-execution. Their historical
command records remain; a later session may choose its own commands,
subject to the same report-only rule. The source of measured values is `ARC-43`.

**The harness does not know what a finished machine looks like, and must not guess.** One tenant
needs a service enabled and surviving every reboot, because it has to answer while the operator
sleeps (`ARC-35`). Another needs a node that is running now and dies on the first reboot, because
sealing is what makes its duress protection real. Both are correct, and any general rule the
harness invented would contradict one of them. This is the same move the design already makes for
the threshold (ADR-0016), the access model (`ARC-27`), and now everything else it needs to
demonstrate.

**Its structured form is
[`docs/design/delivery-declaration-v1.md`](./docs/design/delivery-declaration-v1.md)**, which is
normative: every field is present, as a concrete value, an explicit empty set, or the marker
`unspecified`. An absent field is a schema error; `unspecified` blocks delivery (ADR-0030). The
harness invents no default for any field. Presence and meaning are carried as
`TauWeb.Declaration.check` (ADR-0032): `TauWeb.Declaration.delivered_specified` proves over every
trace, declaration and machine that no path reaches delivered while any field is missing or
unspecified, and the 2026-09-16 rule that an empty list's meaning is the field's own is the
parameter whose pair is `TauWeb.Declaration.empty_inbound_refused` and
`TauWeb.Declaration.empty_inbound_admitted`.

A declaration covers at least:

- **The listening surface.** What should answer, so that *undeclared* surface is the finding
  rather than open ports as such. Checking against a fixed deny-everything rule only works for a
  machine that serves nothing; `SEC-T1` is that rule and it is btc-policy's. A vault node declares
  its one protocol port and loses no strictness; a machine selling slices declares its range and
  gains a check that finds a guest who escaped their slice, a service a brief started and forgot,
  or a debug port left by the install.
- **Service lifecycle.** Whether the tenant's software must merely be running at delivery, or be
  enabled and survive a restart. The harness has no opinion; it demonstrates whichever was
  declared. `ARC-43`'s evidence clause supplies the lifecycle evidence labels.

**What the check does not find** is hostile use of *declared* surface, or a machine that satisfies
a declaration which is itself wrong. A vague or wide declaration buys a weak check. That is the
choice of whoever wrote it — a tenant, or the model whose proposal the operator approved — and
the operator's to see, and it may not be reported as more than it is (`SEC-2`).

**The pentest is a competence check, not an integrity check.** A model examining its own
machine proves nothing against a malicious model. Where the tenant has a threshold it does
not need to — malice is what the threshold absorbs. On a machine with no threshold nothing
absorbs malice and the pentest does not pretend to: that risk is accepted, as `SEC-CLAIM`
states plainly. Either way, honest-but-sloppy is the likely failure on a first-time setup,
and it is the one this catches. It never runs from another machine.

**ARC-18** The job MUST NOT assume uniformity across vendors. Hetzner Cloud has no image
upload API at all and requires a rescue-and-write approach, while others offer import paths
that differ from each other and from that. That heterogeneity is an argument *for* the AI,
not against it.

## Post-harness machinery, and finishing a setup

**ARC-19** **Post-harness machinery** — whatever a profile declares in its post-harness
handoff slot — is AI-free deterministic code running from the signed bundle on the operator's
device.

**It is the tenant's machinery, and it runs only after the harness is finished.** What it does
belongs to the tenant the way the threshold does (ADR-0016) and the delivery declaration does
(`ARC-39`): the harness does not know what the machinery is forming. It begins when every
machine of the setup is provisioned, locked down, delivered and — where the profile's access
model seals (`ARC-27`) — **sealed**, and that ordering is what makes the rest of this
requirement possible to state.

**ARC-19a** Post-harness machinery therefore **never holds a channel to any machine, at any
point**. Where the profile seals there is no channel to hold: SSH is uninstalled at sealing
([ADR-0013](./docs/adr/0013-ongoing-operation-periodic-pentest-and-advisory-watch.md)). Where it
does not seal, the channel exists and the machinery is simply never given one, which `CNF-8`
verifies by inspection rather than by SSH's refusal. What it holds is **at most the credential
the profile's handoff slot declares**, used over the relay like any other TCP (`CHN-10`), and
that credential MUST be one the tenant's own protocol already assumes a hostile holder of: a
peer's worth of reach, never administrative reach the tenant does not design against. `SEC-1`
says "no party other than a machine's bound session — or, for a jump host, which has none, the
harness flow that makes the contact (`CHN-R6`), or, while Replace migrates it, the harness's
model-free Replace flow (`STA-17`), or, while the harness's model-free rescue rekey (`STA-17`)
rekeys it, that flow — ever holds that machine's client key", and post-harness machinery is
none of these
([ADR-0026](./docs/adr/0026-the-coordinator-is-the-tenants-and-runs-after-sealing.md)).

**Where that credential comes from, stated because the obvious source is closed.** The
machinery's credential is never a private key a machine generated for itself handed over —
no `SEC-5` row is one, and the rule above bars a machine's channel key. It is a **distinct keypair the
browser derives from the seed** (`STA-22`, `SEC-5` row 17); its public half is installed **during
setup, before the handoff point**, over the bound session's own channel, with its private half
staying in the browser to re-derive. It is a credential the harness places, so it is a row in
`SEC-5` rather than an unlisted grant, and being seed-derived it survives a lost phone the way
every other per-machine key now does: the handoff can be finished or rebuilt without it having
been stored.

**ARC-20** Moved to the btc-policy tenant profile,
[`docs/tenants/btc-policy/profile.md`](./docs/tenants/btc-policy/profile.md), slot
"Machine set" (ADR-0030). The identifier is kept so existing references resolve.

**ARC-21** Abandonment MUST be a first-class action — a cloud-plane operation with the same
approval treatment as creation — because all machines exist and bill from the moment they
are created, while one machine is retried or replaced. It runs as the **deterministic operator
flow** `STA-18` already defines, before or outside any session, never through a session: a
session's typed operations reach the machines of its own bound set and nothing else (`SEC-4`,
`CNF-26`), so no session can destroy a machine outside its set, and borrowing one to do so would
be reach `SEC-1` does not grant. Against a machine with an unresolved call it is an operator disposition (`STA-24`),
recorded as one and never as evidence of what the call did. The flow's authorization is
`SEC-4`'s abandonment paragraph, checked at dispatch. Under an untyped vendor scope the
harness has no cloud-plane operation to carry it out with and hands the act to the operator, at
the vendor by hand; what holds meanwhile is `STA-24`'s.

The single Abandon card MUST name every session holding any setup machine and say:
“Abandon ends these sessions and loses their pending approvals. Their machines outside this
setup lose their session but are not destroyed.” Show those sessions and outside machines
explicitly, plus what may still bill. Bound-set selection remains under `SEC-1`.
For machines this abandonment flow stops, the same card MUST also disclose:
“Status will be checked while the app is available.”

Serialize the approved holder list under the sole writer and durably record this existing
Abandon approval, including the card's deletion-read disclosure, and its resource dispositions.
The Abandon approval carries the deletion-read permission through these journaled card facts;
for its authority and initiation, see `SEC-4`. For each named holder, durably append its
End under `STA-23`, then attempt its paid-key revocation and journal the attempt and observed
outcome under `ARC-31a`. Every holder's End MUST be durable before the first destroy. A failed
End append permits no destroy; previously committed Ends remain irreversible and the flow
shows incomplete with the missing Ends. Nonholding sessions are untouched. This is not a
shrink of any live set and no destroy is sent by a session.

The existing journaled flow approval and standing abandonment dispositions carry unfinished
Abandon across openings, including death after Ends before first destroy or midway through
destruction. Resume that deterministic flow under its recorded approval, re-supplying the
vendor credential to the flow alone for its authorized inventory/reconciliation reads and
mutations. Continuation includes a holder whose End is durable but whose revocation intent
was not yet appended: discharge the owed attempt under `ARC-31a`, using the account credential
for revocation separately from the vendor credential. Track every named holder independently,
including death between holder Ends or before the first destroy; this adds no destroy gate.
Reconcile possibly sent effects before any fresh operator-chosen issue; never
automatically replay a destroy. Existing dispatch target provenance and per-resource
restrictions remain `SEC-4`'s and `STA-24`'s. End or revocation is no deletion evidence. The
opening screen retains each unresolved create and every possibly billed machine until its
own admissible evidence settles it. At LNVPS the reader behind `ARC-22`'s "until deletion is
confirmed under the LNVPS operation contract" is the deletion check (`SEC-4`), for an abandoned
setup's stopped machines as for any other, and it is no part of this flow; for its authority
and initiation, see `SEC-4`.

**ARC-22** An unfinished setup MUST own the first screen. Nothing runs while the app is
closed and no push channel exists, so the moment the app opens is the only moment the
product can speak, and it spends that moment on the thing that is costing money.
For holding-session Ends and cross-opening abandonment continuation, see `ARC-21`.
Resume-or-abandon *is* the opening screen, not a badge: it shows roughly what has been
billed so far and what it bills per month until finished or abandoned. After roughly a week
without progress the emphasis flips and abandonment leads. Abandonment destroys every
machine of the setup through typed operations where the vendor offers the operator a destroy route; the
LNVPS treatment below applies where it does not, and under an untyped vendor scope, which has no
typed operation, the harness hands the destruction to the operator (`STA-24`). The screen states plainly what stops
billing on confirmed destruction — the machines — and what does not: the vendor accounts
themselves. It names every
machine carrying an unresolved call and what that call was, and it says of an unresolved
create that no vendor listing matches that it **cannot be destroyed from here and may still
exist and bill**: an allocation index is not a deletion target, and destroying the known
machines is not a complete abandonment while that one is outstanding. The inventory listing
that looks for it is a read and is permitted (`STA-24`); on Robot the match is by the
registered key fingerprint the entry holds. A jump host whose destroy is unresolved (`CHN-R6`)
is named the same way: it may still exist and bill.

**The unfinished setup presents one resumable view of the next needed action and its observed status.** The
view reuses recorded facts, keeping each machine's facts separate, and names the actual reason
for a wait or block. For LNVPS, useful statuses include:

| Step | Useful status |
|---|---|
| Email | Waiting for verification of this machine's account. |
| Relay | Waiting for publisher enrollment of the public key. |
| Machine payment | Awaiting payment or qualifying vendor confirmation. |
| Installation | Ready, running, blocked or complete, with the actual reason. |
| Recovery | Current recovery sheet still needs to be saved. |

These describe progress, not a layout or a schema. Prerequisites are checked as early as the
authorized protocol permits, especially before a billable order; a prerequisite that cannot
yet be checked is shown as such. The view discloses dependence on publisher enrollment before
the operator commits. For the path's limits, `STG-18` says "There is no purchase flow or
automated reacquisition story" and "Assumed already funded."

Returning from email or a wallet reconciles through the authorized evidence path. Opening a
link, returning, elapsed time and an operator report supply no observation of success or extra
authority. Reopening reuses the recorded approved entry, order, invoice and unresolved state;
it authorizes no extra purchase, mutation, account or credential. For the email handoff, see
`STG-21`. For invoice payment, `ARC-30` says "The operator pays each invoice; nothing pays one
for them." `ARC-30` also says "For an LNVPS machine, the wallet invoice MUST come over TLS from the vendor's
recorded HTTP order or renew response." For reconciliation, `STA-24` says "Confirmation
evidence MUST identify the expected account, machine and operation and be durably appended
before taking effect." For order confirmation, `STG-21a` says "It establishes no host
creation, IP allocation, invoice production, payment, boot or contact readiness." For retries,
replay and interruption handling, see `STA-5`, `STA-7`, `STA-8` and `STA-23`; a handoff itself
does not determine whether a worker survives or what work may resume.

The recovery status presents the recorded export state; `STA-15` says "The recovery sheet
MUST be exported before a **maintained cloud** machine's setup completes." For its contents
and saved-file confirmation, see `STA-16` and the
[credential format](docs/design/credential-format-v1.md#recovery-sheet). The view keeps
infrastructure delivery distinct from application functionality: `STG-18` says "Hermes's
functional behavior, and whether its provider answers, are not gates of the LNVPS path".
For Delivered and handed over with findings, see `ARC-17`.

**An unfinished setup is device-bound.** It is resumed on the device that started it, or
abandoned. That follows from all-or-nothing plus exposure ending with the machine (`SEC-1`),
and needs no new mechanism. A second device shows a clean app while the first device's
machines keep billing, which the abandonment screen's cost figures are the only defence
against.

**At LNVPS, which offers the operator no destroy route, destruction remains unconfirmed
until the admitted deletion evidence is durably recorded.** Destroy and recreate take different
forms there. Where the harness would destroy a machine — an abandonment, or the old machine of a Replace rebuild — it stops that machine, turns automatic renewal off, and shows it as still existing and billed, with the vendor's stated deletion date, until deletion is confirmed under the LNVPS operation contract.
Where the old seed or index is missing, it cannot stop the machine: `STA-17` says "the harness
can neither reinstall nor stop it; the machine remains shown as existing and billed".
`STG-21a` owns that contract and says "This is accepted vendor risk, not proof of host destruction in every source-permitted execution."
Its completion limit is "No post-confirmation reappearance handling is specified: the resulting billing-display gap remains,
and completion does not claim permanent id absence or coverage of that gap."
Confirmed deletion counts as destruction; `SEC-5` owns the lifecycle duties.
A stop is neither confirmed destruction nor confirmed billing cessation. The
routes the operator can call omit destroy, while stop, renewal control and reinstall are available
(`docs/findings/2026-10-08-lnvps-research.md` §3). **Where the harness would recreate a
machine** to re-run its first contact, a vendor-API reinstall of the same machine stands in
and is a **new first contact**: the old pin does not authorize contact with the reinstalled
system; `CHN-R7` governs the publication route and installed-pin retirement, while a
different eligible source follows its own admission rule. A Replace rebuild
is neither: it is a new order under the new seed's key, because a reinstall leaves the machine
in the account the retired seed controls
([ADR-0042](./docs/adr/0042-the-vendor-identity-is-derived-per-machine.md)). The screen
retains unresolved-machine and incomplete-abandonment truth until deletion is confirmed.
For a Replace rebuild's old machine, Replace's own flow is the caller of the stop and the
renewal-off, under that machine's own key as `SEC-4` grants; for when Replace is complete, see
`STA-17`.

**The in-setup replacement rung at LNVPS** (`ARC-16`'s third rung, once admitted under `STG-17`)
takes this form. The old machine's existing authorized caller stops it and turns its automatic
renewal off, and that stop takes the unavailable-destroy treatment above, as an abandonment's
machine and a Replace rebuild's old machine do. The terminal reconciliation of the old machine's
stop and renewal-off MUST finish before the replacement is ordered; no wait for confirmed
deletion comes before the order. `STA-24` says "A disposition keeps the outcome *unknown*", so
none stands in for a confirmation the stop or the renewal-off needs. The replacement is the
entry `ARC-15` describes, with its own allocation (`STA-22b`), per-machine identity, and verification, invoice and first-contact admissions, subject to its own approval,
the unavailable-identity exclusion and every other check (`STA-24`). Existing holds, unresolved
outcomes and the no-automatic-retry rules stand. Ordering or binding the replacement grants no
authority over the old machine. Authorization, allocation, uncertainty, operation predicates
and exposure stay with their own requirements.

**The replacement's delivery is what this entry contributes to its setup's completion**; the
old machine's deletion evidence is not waited for, and what else the setup needs to finish is
unchanged. Before that delivery the setup is unfinished and the rules above hold. Once the setup
has finished, the old machine is no longer one of the machines the abandonment
flow reaches: `SEC-4` says that flow "MUST act only on machines of the unfinished setup".

**A stopped machine stays on the screen after its setup.** The opening screen MUST also show
each machine of a finished setup that was stopped under the unavailable-destroy treatment and
whose deletion is not yet confirmed, as still existing and billed, with its cost and the
vendor's stated deletion date, until `STG-21a`'s deletion evidence is durably recorded. This is
a display rule, not an authority, and it does not make a finished setup own the first screen.
`SEC-5`'s duties for that machine are unchanged. The reader behind "until deletion is confirmed
under the LNVPS operation contract", here and for an abandoned setup's machines, is the
deletion check; for its authority and initiation, including the manual rule for a machine the
in-setup replacement rung stopped even when its setup is later abandoned, see `SEC-4`.

## Machine networking

**ARC-23** Moved to the btc-policy tenant profile,
[`docs/tenants/btc-policy/profile.md`](./docs/tenants/btc-policy/profile.md), slot
"Delivery declaration" (ADR-0030). The identifier is kept so existing references resolve.

**ARC-41** An equal-view claim for a recorded destination requires the relay-side view of the
machine to match the world's. The firewall MUST NOT privilege the relay's source addresses — no
allowlist, no relay-only port — because a privileged source makes that view larger than the
world's. This includes a co-tenant's
allowlist of a shared relay egress source; disclosure does not make that source unprivileged.
For eligibility and reachability, see [paid-tcp-relay][relay-source] DST-2 and DST-4 and the
publisher hosting profile in `CHN-11`. For the scanner's no-access argument, see `ARC-26`.

Self-address or profile-environment exclusions, policy-port refusals and missing destination
families MUST be reported as unavailable coverage. The report MUST NOT count that coverage as
closed ports or successful outside-in verification. Management or scanning of an excluded
target MUST use an eligible external route. Demonstrate an eligible external route for any
omitted coverage before making an equal-view claim. Address classification in
both families establishes only policy eligibility; demonstrate reachability separately.

**OpenSSH's penalty for a source address.** OpenSSH since 9.8 penalises a source address that
misbehaves: 1 s for a connection closed before authentication, 5 s for a refused key, enforced
once 15 s have accrued, growing to a 10-minute refusal. A relay's customers all reach a machine from
the relay's address, and nothing stops one of them from recording another one's machine. With the
penalty on, anybody behind that address can keep the operator out with refused keys alone, for as long
as they repeat them.

The penalty slows the guessing of passwords. Where no password can sign in there is nothing to
guess. The standard setup therefore MUST turn the penalty off (`PerSourcePenalties no`) on a machine
whose `sshd -T` reports the option, whose SSH configuration includes no file besides the
distribution's own `/etc/ssh/sshd_config.d/*.conf`, and that passes, in `bundle/lockdown.toml`,
either both `sshd-password-off` and `sshd-no-match`, or `no-account-password` while
`/etc/nsswitch.conf` names no source of accounts outside the machine. It MUST leave the penalty
alone on any other machine, and an administrator's own setting of the option stays. It MUST have
`sshd -t` accept the new configuration before the running service reads it, and MUST take its own
file away again when that check or the reload fails. The setting holds for every source alike, so it
is not the privilege the sentence above forbids. It does not make sshd immune: any source can still
fill the places for connections that have not signed in yet (`MaxStartups`), with or without a
relay, and the penalty no longer slows that. The setup decides once: who allows sign-in with a
password later has to turn the penalty on again, and the file says so.

A machine keeps the penalty until its setup has run, and where the setup left it alone. So a refused
authentication or a halted key check **ends the attempt**: the harness does not reconnect on its own,
and the reconnect-after-network-loss path (`STA-20`) is not reused after a refusal. The harness can
also trip the penalty itself, by a pin halt (`SEC-11`) or a refused key (`STG-13`). A penalised source
is not refused by TCP: sshd accepts the connection and closes it before the key exchange. A scan
through the relay therefore still finds port 22 open, and a port that TCP refuses is closed for another
reason. Observed 2026-09-08 on the channel spike (`docs/findings/2026-09-07-wasm-spikes.md`) and
measured 2026-12-27 (`docs/findings/2026-12-27-ssh-source-penalty.md`).

## The operating system, and where it comes from

**ARC-24** The chosen distributions are **Alpine and NixOS**: the two the bundle is designed to
pin. Today it carries Alpine's (`bundle/artifact-alpine.toml`); NixOS is not offered until the
bundle carries its pin and its evidence exists (`07-conformance.md`'s LNVPS-path required row). When another
distribution an operator's goal names — Arch or Omarchy — is installed, it is **unpinned**
under `ARC-25`'s rule until the bundle carries a pin for it. Neither
chosen distribution is offered by the
dedicated vendor's automatic installer — verified against the live API on 2026-08-31, whose
catalogue is AlmaLinux, Arch, CentOS Stream, Debian, openSUSE, Rocky and Ubuntu — so **custom
image installation is mandatory on that path**, not the optimisation ADR-0011 calls it. That is one of the two reasons the install
runs from inside a rescue session; the other is that rescue is what publishes the host key
(`CHN-R1`).

For the LNVPS path's catalogue plain Arch (`STG-21`), that is the unpinned label until the publisher
adds an Arch pin, if it does; record that choice when taken.

A declarative distribution also repays `ARC-10`: a system whose state is described rather
than accumulated is one a reconnecting session can converge on rather than reconstruct. And
two machines built from the same pinned revision is a stronger statement than two machines
that ran the same brief — though it is a statement about the **build**, not a hash of the
installed system, for the reason `ARC-25a` gives.

**ARC-25** The **artifact source** — an image, a mirror, a channel — MUST be treated as an
untrusted dependency, **pinned as tightly as the distribution allows and never trusted on
retrieval**. The rescue session pulls from a URL; the browser supplies the expected value; a
mismatch halts the install. This is the same shape as the machine pinned by host key and the
bundle pinned by published hash, and it is the third instance of a pattern already in use.
The source is a named party in `TRU-E8`, because whoever decides what every machine runs has
the same blast radius as the bundle.

**The expected value ships in the signed bundle**, alongside the briefs
([ADR-0005](./docs/adr/0005-briefs-ship-in-the-signed-bundle.md)). No party is added: the pin
is worth exactly what the bundle is worth, which is the concentration `TRU-A1` already names.
Fetching the expected value at provisioning time instead would not be a pin but a lookup, and
it would hand `TRU-E7` the blast radius `TRU-E8` exists to name — a second party with
bundle-scale reach, of which only one would be written down.

**The pinned URL MUST be an immutable versioned path, never a moving alias.** Alpine serves
both: `.../v3.24/releases/x86_64/alpine-virt-3.24.1-x86_64.iso` accumulates beside its
predecessors, while `latest-stable/` and `latest-releases.yaml` are rewritten in place. Against
a moving alias the mismatch is continuous rather than occasional, and a halt that fires on every
install is a halt the operator learns to route around.

**A mismatch is an outage, not a warning to bypass.** An upstream release does not invalidate
an older immutable URL by itself. Provisioning with the older artifact remains possible while
that exact artifact is available and allowed by the bundle's release policy. If it disappears,
changes, or is withdrawn from the allowed policy, provisioning halts until a new signed bundle
carries an acceptable pin. The publisher must track releases and refresh this policy.

**A failed pinned check halts; it never degrades into a weaker mode.** Installing a
distribution the bundle carries no pin for is an acceptable weaker mode (`SEC-14`): the
operator chooses it up front, from what the bundle lacks, and the machine is recorded and shown
as **unpinned** from then on. A machine that began under a pin and failed it MUST NOT continue
unpinned, whoever asks.

**ARC-25a Both pinned installation paths combine a pinned bootstrap with signature-admitted packages**
([ADR-0027](./docs/adr/0027-the-artifact-pin-is-per-distribution.md)). The construction test bed's
Alpine brief made the previously claimed hash-only distinction false.

- **Alpine:** the signed bundle pins the immutable minirootfs URL and its hash. The installed
  kernel, SSH server, bootloaders and dependencies then come from `apk` repositories. The
  bundle declares their release branch, repository URLs and accepted signing keys
  (`bundle/artifact-alpine.toml`). **The key list is declared, then verified at build time:**
  the build extracts `/etc/apk/keys` from the pinned minirootfs and fails if the set differs
  from the declaration, so a new bootstrap with a changed keyring is reviewed rather than
  inherited, and the pre-install check is not a tautology. Check `/etc/apk/keys` against that
  set before fetching packages, require signature checking, and never enable
  `--allow-untrusted`. Branch indexes may advance within the declared branch;
  the minirootfs hash does not pin their contents. Record index digests, accepted signer
  fingerprints and installed package versions in the transcript. These are observations,
  not a preapproved content hash of the resulting system.
- **NixOS:** pin the installer image hash, source/flake revision and binary-cache signing
  keys. Require signature checking for substituted paths. Paths already carried by the
  pinned installer are covered by its image hash; additional outputs are admitted by the
  cache signature. A source revision fixes the requested build graph, not the received
  binaries. A moving channel name does not satisfy the source-revision requirement.

**Both paths trust package signers (`TRU-E8a`).** A signed bundle bounds which keys are
accepted; it does not remove those key holders' authority over later packages. Choosing
Alpine does not avoid this party. Pinning the entire installed package closure would be a
separate design, and the construction test bed's brief does not implement it. The trust display
names the distribution, bootstrap hash, package policy and accepted signers rather than
calling the resulting installation hash-pinned.

An unpinned installation (`ARC-25`) has no bundle-checked bootstrap hash or package signer
set and MUST be displayed as **unpinned** without claiming either. Its package-manager baseline is
the distribution release's stock policy, distinguished by repository packages, local package
files, remote package files, repository databases, signature presence and signer trust.
That baseline MUST require a package signature for repository packages. Missing
repository-database signatures, and missing signatures on local or remote package files,
that it permits — including local files under `LocalFileSigLevel=Optional` — are permitted
by this unpinned policy. Optional presence MUST NOT be described as accepting invalid
signatures or arbitrary signing keys.

Under the lenient plain-Arch baseline, unsigned local package files are permitted when the
recorded effective local-file policy permits missing signatures. No package-policy or
installed-package-validation read is required at delivery or re-entry by this baseline,
and absent recorded signature validation creates no package-inventory finding.

The harness applies no command filter for package-signature lowering: free shell on an
unpinned installation can lower checking or install unsigned code without refusal. Literal
lowering forms are read in raw bytes split at LF. ASCII whitespace is HT, LF, FF, CR and space
(bytes 0x09, 0x0A, 0x0C, 0x0D and 0x20), and a line whose first non-whitespace byte is `#`
contains none. Words are maximal ASCII letter, digit or underscore runs, compared
case-sensitively. A line contains a literal lowering form when a whole `SigLevel`,
`LocalFileSigLevel` or `RemoteFileSigLevel` word is followed later on that line by `=` and
then by a `Never`, `PackageNever`, `DatabaseNever`, `TrustAll`, `PackageTrustAll` or
`DatabaseTrustAll` word; punctuation and other directives between them do not prevent the
form. No command text the harness composes contains a literal lowering form or lowers
package-signature checking; the session command a harness launch wrapper carries and executes
is the session's own bytes, not harness-composed text, and carries no such guarantee. Beside
**unpinned**, the trust display states that unsigned local package files are permitted and
that free shell can lower checking or install unsigned code without refusal. Neither
persistent signature enforcement nor universal unsigned-package refusal is guaranteed.

## Ongoing operation

**ARC-26** A machine MUST be periodically re-checked, and upstream releases and security
advisories for the software it runs reviewed
([ADR-0013](./docs/adr/0013-ongoing-operation-periodic-pentest-and-advisory-watch.md)). The
re-check has an inside and an outside, with different owners
([ADR-0021](./docs/adr/0021-the-surface-pentest-is-outside-in.md)):

- **Inside** — anything needing the channel — belongs to the machine's own session and
  nobody else, because access composes.
- **Outside** — the public surface through the relay: which ports answer, and whether that
  matches `ARC-39`'s declaration — is the **scanner's**: a specialist model of the
  operator's choosing, run after first-online and periodically, holding machine addresses and
  no credential, no channel, no binding. **The model never composes probe traffic**: the
  probes are a deterministic allowlisted toolset, and the model picks targets and reads
  observations, so even a malicious specialist cannot attack through the probe. **The relay
  pass stays in the browser too** (`CHN-15`): the harness opens the connection and runs the
  probe toolset, and the model receives observations. The relay key that opens a pass is a
  credential, and a scanner holding it would break the addresses-and-nothing-else rule. The tool contract bounds
  invocation too — per-run and per-target call limits, pacing, cancellation, bounded output.
  Pacing is load-bearing beyond politeness: it is what `CHN-16` relies on to keep a wide port
  range from being a scanning service.

  **Every scan target is a machine the harness provisioned.** The scan is not a general
  capability pointed anywhere; it reaches the destinations recorded against the operator's own
  pass and nothing else.

What the scanner costs is **topology**: its full inference path sees the machine set, model,
proxy and provider alike, a named row in the trust display (`TRU-E5`). What it produces is
reports: observations that never gate, never act, and are never called verified.

**ARC-27** How much of the re-check is possible follows from the machine's **access model**,
which its tenant's profile presets. With no tenant it is **maintained**: sealing cannot be
undone, so it needs a tenant whose own design calls for it, and neither the operator's goal nor
the model's proposal can seal a machine. On **maintained** machines — lnrent boxes, a machine with no tenant — the
machine is re-entered by a later session bound to it. On **sealed** machines nothing
re-enters, by the tenant's own design: btc-policy uninstalls SSH after setup and forbids
upgrade-in-place, precisely so nobody can be forced back into a vault node. There the inside
half does not exist and the re-check *is* the scanner's surface probe, plus an advisory
watch whose only remedy is rotating to a successor vault.

**ARC-28** Fetched external content MUST be typed as untrusted, advisory review **reports
rather than acts**, and the set of feeds MUST ship signed like the briefs. An advisory
reading "critical: upgrade immediately to package X from repository Y" is a supply-chain
attack delivered through the feature meant to make the vault safer. The first of those is a
general rule, not a rule about advisories: any box-plane command already returns
attacker-influenceable text, and the archived specification types *all* tool output as
untrusted (§20.5) for that reason.

## Money

**ARC-29** Recurring costs — the machines — are billed by the vendor to the operator: to
their own account on their own payment method, or, at a vendor that sells by invoice, by an
invoice the operator's own wallet pays (`ARC-30`). The app never pays for a machine and cannot
stop a vendor's billing; only the operator can.

**ARC-30** Costs paid by invoice — inference credits, and a machine at a vendor that sells by
invoice — are assisted. The app retrieves the invoice from the provider or the vendor and hands
it to the operator's wallet to pay. It relays an invoice; it
MUST NOT hold, forward, or custody funds
([ADR-0014](./docs/adr/0014-the-app-relays-invoices-and-never-holds-funds.md)). A payment
intermediary would be the one place in the design where the operator is asked to trust
*more* rather than less.

**A machine's invoice is tied to its approved entry.** The invoice handed to the wallet is the
one harness code read from the vendor's recorded response, never one the model presents; it
names the approved machine entry it pays for (`ARC-15`, `STA-24`), and its amount is shown
beside the cost the operator approved. The operator pays each invoice; nothing pays one for
them.

For an LNVPS machine, the wallet invoice MUST come over TLS from the vendor's recorded HTTP
order or renew response. If neither response supplies an invoice, no invoice is handed to the
wallet. In `OPN-24`'s phase B the order response carried none and the renew response supplied
it (`docs/findings/2026-10-11-lnvps-phase-b.md`).

**A deposit into a prepaid vendor balance is offered only when the balance can be reached again.**
At an account-free vendor the invoice funds a balance, not one machine. Before the harness hands
the wallet the first deposit's invoice, the vendor balance credential MUST be durably sealed and the
operator's confirmation of having saved the vendor recovery credential durably recorded (`SEC-5`
rows 27 and 28). The invoice is the one harness code read from the vendor's recorded response to
that deposit, at the enrolment's exact origin. Its amount, its expiry, the smallest amount that opens
the balance and the vendor's refund terms are shown before the operator pays, with the statement that
losing both credentials loses the balance. In a store whose passphrase is empty or short, `STA-23`'s
statement is shown there too, and the operator confirms it. A paid deposit approves
no machine: each creation and extension needs its own approval with its own maximum cost (`ARC-15`,
`STA-24`).

**ARC-31** Payment evidence MUST NOT be overstated. A **settled invoice** proves the
operator funded credits at a provider and bounds which proxies are available; it does not
prove which machine used which proxy, because one top-up buys many queries. Per-machine routing
is **requested** in each call, and what the display shows is what was asked for (`ARC-14`). A
response may carry the aggregator's own report of the provider — it did on the `provider.only`
path, measured 2026-09-22 (`docs/findings/2026-09-22-provider-routing.md`) — but that report is
the proxy's word (`TRU-E2`), not evidence read back from the party that served.

**Inference has two paths.** *Procured* is the default: the operator funds an account-free
balance at one aggregator, and the publisher selects the models, so every machine is routed
through a single proxy. **The publisher handles neither the money nor the credential** — it
supplies the model choice in the signed bundle (`bundle/inference.toml`) and nothing else
([ADR-0028](./docs/adr/0028-procured-inference-is-the-operators-balance.md)). *Bring-your-own*
is the advanced path: the operator supplies provider tokens or runs inference locally, removing
the publisher from model selection and, locally, the proxy layer entirely.

**ARC-31a The procured credential is two-tier, and a session holds only the lower tier.**

- The **account credential** funds and governs. It mints and revokes session keys, and
  application inference keys under `ARC-1b`, and it is the only thing that can attach a funding
  source. An application inference key is an application's, not a third tier of the harness's
  credential: no session uses one, it is not a key a session minted, and of the session-key
  rules here only those `ARC-1b` names govern it. It is the operator's, held encrypted at rest and
  exported in the recovery sheet (`STA-16`), because it is spendable balance and nothing
  re-derives it.
- A **session inference key** is minted per session with a spend cap and an expiry, and revoked
  when the session ends. A session whose Start confirmed its one automatic renewal holds at most
  one more key, minted at the first key's expiry with the same cap and lifetime (below), and End
  revokes both. A key MUST NOT be able to raise its own cap, mint another, or attach
  funding. Verified 2026-09-05 to be a property of the chosen aggregator rather than a
  convention: its key-management endpoints reject the session key and require the account
  credential.
- **A session MUST NOT receive the account credential, and no model sees either tier.** The key
  is used by harness code, exactly as `CHN-15` keeps the relay key out of the scanner's hands.
- **Automatic top-up MUST NOT be enabled.** It converts a prepaid bound into an open draw on a
  connected wallet. It is off by default and only the account credential can turn it on, which
  is one more reason a session never holds one.
- **The retention tier MUST be requested explicitly on every call.** The aggregator's API
  defaults to the weaker tier even where its own web app defaults to the stronger, so a harness
  that omits the flag gets prompt retention at the upstream and is not told. It is also
  documented to drop silently on at least one model-plus-web-search combination.
- **The zero-retention badge is the eligibility filter; the request is the request.** The
  request above has a wire form on the chosen aggregator: `provider.zdr: true` in the routing
  object, accepted together with the pinned provider (cases G and I of
  `docs/findings/2026-09-22-provider-routing.md`), and its `api-docs` page, read 2026-09-23,
  says "Requesting zdr on a model that has no ZDR endpoint at all will fail to route".
  `retention = "strictest"` in `bundle/inference.toml` means that request. The **badge** is a
  different thing: the aggregator's `privacyLevel: "zdr"` model attribute, which the same page
  defines as "The ZDR badge is a stricter PPQ classification (open-source models that also have
  a ZDR endpoint)". The badge is the eligibility filter for the candidate order (`ARC-31b`,
  ADR-0033), computable from a committed snapshot, and it is not a reading of the request rule
  above; the publisher's allowlist that admits models beside it is `TRU-A1a`'s. The list's
  `e2e` tier is out of reach on the direct browser path and so outside the eligible set: those
  entries are the aggregator's `private/*` models, and its `llms.txt`, read 2026-09-24, says
  "`private/*` models are not supported on this endpoint — use the local TEE proxy described
  below for end-to-end-encrypted requests" and "you can't hit
  `https://api.ppq.ai/v1/chat/completions` with a `private/*` model directly". *Strictest* is
  therefore the strongest tier the browser can request, which is `zdr`. Which entries carry
  `e2e`, and how many, is `eligible-set.2026-09-23.txt`'s and the snapshot's beside it
  (`docs/findings/2026-09-22-provider-routing/`). No copy of either page is committed; the
  sentences are as read, dated.
- **An inference request is the inference adapter's own off-machine call**, composed by harness
  code and approved once at session creation. It is neither a typed operation the operator sees
  nor an untyped scope: no scope object exists for it and the aggregator is `TRU-E2`, not a
  `TRU-E6` entry. `SEC-12` applies in this shape: before sending, an **intent** record with a
  local call id in unresolved state; on response, a **terminal** record with model, requested
  provider, the reported provider when the response carries one (`SEC-9`), token counts, spend
  and the aggregator's request id. Prompt bodies are not
  journaled — the action transcript already records every command the model chose. `ARC-6`'s
  redirect rule and `CNF-32`'s route probe apply to the aggregator origin as to any other.

`STA-23` says "Ordinary hiding, suspension and return MUST NOT extend a procured session key's original absolute expiry, replenish its remaining cap, mint a replacement key or renew that key."
This changes none of the spend-cap, expiry, per-session minting, account/session
separation or session-end revocation rules above. It authorizes no funding alongside sessions.

**Units and application policy.**

The spending limit MUST be expressed in the issuer account's own spend-accounting unit. A pinned protocol profile MUST name that unit, its exact mapping to the mint request and returned usage, accepted precision and bounds, and the issuer's non-resetting cap and expiry semantics, with dated nonsecret evidence. The profile is a dated, nonsecret reviewed record committed in the specification repository beside `bundle/inference.toml`, consumed only through the implementation's exact specification pin; a labeled fixture profile exists only in test builds. The reviewed contract lands with only that labeled fixture profile. Production minting remains refused until a real profile and its dated evidence are reviewed and pinned. No currency, token, satoshi or useful-work conversion is inferred. Until the mapping is established, the interface MUST call it account units, MUST NOT use a currency sign or claim a conversion, and production minting MUST be refused; fixture contract evidence is labeled separately.

The application amount envelope is 0.01 through 100.00 account units inclusive, in exact increments of 0.01, represented internally as an integer count of hundredths and canonically as a two-fractional-digit decimal. This is an application envelope, not an assertion that the issuer accepts it or that its maximum is a small or affordable expenditure. Changing either application ceiling requires a specification amendment. The supported amounts are its intersection with the evidenced pinned profile; unknown or incompatible support refuses minting, without rounding, clamping or changing unit. Offered 0.10 is usable only when that exact amount is supported. No remaining-balance read is a reservation or an assurance that the cap can be spent. Observed spend keeps the issuer's exact decimal text, including any precision finer than hundredths; cap, spend and remaining-allowance arithmetic is exact decimal arithmetic, never binary floating point, and a displayed remaining allowance is never rounded upward. Transfers through interface, worker and evidence boundaries MUST preserve the exact cap integer; decimal strings are used wherever the receiving numeric representation cannot do so.

Lifetime is entered as a whole number of minutes from 1 through 1440 inclusive, converted by checked multiplication to 60 through 86400 seconds. The visible offered default is 1440 minutes (24 hours), exactly 86400 seconds ([ADR-0078](./docs/adr/0078-paid-session-key-24-hour-default-lifetime.md)). The pinned profile MUST support the selected lifetime and absolute-expiry representation; narrower evidenced support restricts the available choices visibly. An unsupported default is disclosed as unavailable and is not replaced silently. The selected limits remain fixed while hidden. Hidden, frozen and suspended time after the lifetime origin counts toward the lifetime exactly as visible time does; it is never excluded, paused or added back. The range and the confirmed lifetime apply per key: a renewed key (below) has the same lifetime from its own origin, so paid time from one Start can run to two lifetimes, about 48 hours at the default. Nothing promises a hard stop at twice the lifetime, because a renewal that is scheduled late starts its own lifetime late.

**Confirmation, binding and one attempt.**

Before a procured session starts, the operator MUST explicitly confirm its displayed limit and lifetime. The primary Start action explicitly confirms both displayed values for this session in one action, without a separate confirmation ceremony. Where the one automatic renewal is available at the displayed cap (below), the same action also confirms that renewal and its displayed session total, with no further input. Confirming unchanged visible defaults counts; merely opening the screen, leaving fields blank, hiding, returning, or issuing an inference request does not. Confirmation binds the exact canonical amount and unit, lifetime, session identity, local account identity and credential generation, pinned profile version and a unique choice generation. The worker may reserve the session identity before admission; reserving it supplies no session authority. The local account identity and credential generation is the journal record number of the event that admitted the inference account credential; a different or replacement credential is a different record and therefore a different generation. It is never the bearer credential, a digest of it or any other value derived from it. A choice generation is never reused within the store. Changed fields, session, account credential generation or profile invalidate any unconsumed confirmation and require another explicit confirmation. Cancellation processed before the mint intent prevents that mint; it does not erase or imply non-execution of an already recorded preflight or account read.

The worker MUST serialize each of the session's mint attempts, the first key's and the one renewal's where confirmed, and compare that tuple before recording each intent and again before transmission. The recorded top-up-off read MUST belong to the same local account identity and credential generation as the confirmed choice and mint intent. The confirmed choice and the mint intent MUST be durably related before a request can leave; an append failure supplies no authority to send. Intent records the choice/account/session/profile identities, exact requested cap/unit/lifetime, original expiry and its clock-origin evidence. Terminal evidence records success, refusal or uncertainty and preserves the distinction between requested limits and whatever accepted limits or issuer facts were actually observed. It MUST NOT present copied request values as independent observations.

An account-credit change alone changes neither the credential generation nor the confirmed limits.

A durable mint intent consumes that mint's one attempt, the first key's or the renewal's, even when a response is lost, refused, malformed, withheld, a terminal append fails, or the send is subsequently fenced. Concurrent callers join that attempt or receive its state; they do not create another. Joining the attempt never authorizes another mint transmission. After intent, edits cannot change the attempted limits or substitute another confirmation, account or profile into that attempt. A processed cancellation fences any still-unsent mint and follows the ordinary session-end path, retaining accounting and revocation obligations if transmission or issuance may already have occurred. Replay restores the procured key only from its durably sealed, validated terminal below, never authority to re-mint; the one renewal comes only from the confirmation, under its own rules below. A completed or interrupted session is not resumed as a new owner of the old confirmation. Returning to the same eligible hidden worker retains the tuple and original mint identity, without renewed consent or minting. A failed mint is not a license to choose another allowance within that session. To use different limits or bindings after a durable mint intent, the operator ends that session and starts a new session with its own confirmation and admission.

Issuer acceptance MUST NOT broaden or otherwise change the confirmed choice. Existing finalization and credential-custody requirements apply to every new evidence field. No raw bearer, session key, prompt, credential-value-derived identifier or duplicate public proof is introduced into public evidence or projections; only the private encrypted paid-key seal above changes custody.

**Seal and lost-key hold.** Validate the mint response's identifier and exact issuer-reported
accepted limits under the issuer contract below before making the key usable. The existing
mint terminal carries the key privately in the encrypted local record under the data key;
its durable append MUST precede first use. The secret is not a protected public fact, transcript
field, witness value or recovery-sheet member. A locally prepared or staged seal without
a durably committed validated terminal supplies no usable key on resume. Required issuer
evidence is never replaced by sealed response bytes. Replay validates terminal provenance,
requested versus accepted facts and original identities, then revalidates current issuer/clock
eligibility before use; no new mint or extension follows.

If a paid key is lost before that terminal is durable, hold the session until End or original
expiry: nothing runs, including SSH and harness jobs; approvals and bindings stay. For a renewed
key the original expiry is its own fixed expiry. There is no further mint, the renewal included,
and no same-key recovery. A resume with a seal but no committed validated terminal
keeps the key withheld until End, not repaired by reading back that key. The operator can End
and create another paid session. Missing or unverifiable acceptance with a known key id still
requests revocation immediately under the existing issuer-validation rule; known-id revocation
is also attempted at End, including late identifiers. A lost-key hold alone adds no other
pre-End revocation trigger. Unknown revocation remains unknown. Exposure is bounded only
conditionally by the accepted cap where issuer acceptance was evidenced, issuer enforcement
holds and automatic top-up is off; unseen acceptance leaves the account balance as the hard
bound. Unknown spend is unaccounted, never zero or refunded.

**Exact validation.**

Accept unsigned ASCII decimal amounts consisting of one or more integer digits, optionally followed by a decimal point and exactly one or two fractional digits, subject to the supported exact grid and bounds. The interface MAY also translate its selected locale's unambiguous decimal separator using exact decimal parsing before confirmation; a comma-decimal interface can translate `0,10` to exactly `0.10`. This permission changes only the amount's decimal separator: digits remain ASCII, and a separator with no following digit or no preceding digit is refused. Do not infer locale from the input, guess a separator or accept grouping, mixed separators, other separators or ambiguous notation. Apart from this exact separator translation, canonicalize only by adding trailing fractional zeros or removing redundant leading integer zeros, before confirmation. The canonical amount MUST be shown on the Start confirmation; the exact confirmed value MUST be the value the worker authorizes and preserves through intent, journal, wire and cap display. Localized numeric strings MUST NOT cross the interface-to-worker, journal or issuer boundaries; those boundaries retain canonical exact values. Accept only ASCII decimal whole minutes consisting of one or more digits, within supported bounds; their only canonicalization is removal of redundant leading zeros. The amount's separator translation does not apply to lifetime. Whitespace, signs, exponent notation, disallowed separators, grouping, ambiguity, extra precision, non-finite values, missing input, zero, negatives, out-of-range and unsupported values MUST be visibly refused; no float conversion, rounding, truncation, clamping, fallback or value-changing normalization is permitted. In particular, `0.105` and translated-path `0,105` are refused, never rounded or shortened to supported precision. A canonical form is always shown before confirmation.

Worker-owned checks MUST establish the exact confirmed tuple, current session/account/profile, top-up-off evidence, that mint's unused slot, valid expiry/clock, and durable-evidence availability before the mint intent. Before every transmission, including after route probing, append or other await, current authority and the same limits/expiry are checked again. Missing/stale confirmation, unsupported protocol semantics, uncertainty or a failed durable append MUST prevent the mint send. A post-intent refusal preserves the existing intent truthfully and does not free the mint slot. A refusal displays its reason and creates no session inference authority. Foreground and scheduled hidden work use identical checks.

**Original lifetime and expiry.**

The selected lifetime begins at the fixed issuer-time origin used to authorize that key's mint intent, after explicit confirmation and the recorded top-up-off read; a renewed key's origin is fixed at its own renewal mint authorization (below). It does not begin at the first completion, at response receipt, on hide/return or at a retry. The request's absolute expiry is the checked sum of that origin, expressed as whole Unix UTC seconds, and the selected lifetime in seconds. The original origin and expiry are recorded with the intent and MUST NOT be recomputed after intent, including after delay or suspension. Before mint authorization the interface says that lifetime has not started; after authorization all delays consume the same lifetime.

The clock contract defines a conservative issuer-time interval. Use its lower bound as the fixed whole-second origin, so uncertainty can shorten but cannot extend the requested lifetime measured at the issuer. Show the resulting original absolute expiry as requested, with its uncertainty; never promise a full selected duration after reply. An expired or clock-uncertain intent cannot be sent. A reply arriving after expiry supplies no usable authority and triggers the ordinary session-end/revocation path if it supplies an identifier. No other mint is admitted: the one renewal below follows only a usable key's established expiry.

**Issuer clock and acceptance.**

The issuer’s clock governs remote expiry. A pinned protocol profile MUST specify, with dated nonsecret evidence, an authenticated observation of the same issuer UTC time that governs expiry, its timestamp meaning, unit, precision/error interval, and a guarantee that the timestamp was generated during the measured request/response exchange rather than served from an older cached response. It MUST also specify evidenced bounds relating continuous local monotonic elapsed time to advancement of that issuer clock. These are explicit profile data, never implementer-selected tolerances. A generic HTTP Date header, device wall time or copied request field supplies none of these guarantees by assumption. Missing or unsupported profile data refuses production minting. A fixture time source establishes the fixture contract only.

Let m0 be the monotonic reading immediately before the time request leaves, m1 the reading when its complete authenticated response is available, and [a,b] the profile’s exact interval containing the issuer timestamp at its generation event. The profile MUST supply finite exact rational rates r_min and r_max, with 0 < r_min <= r_max, which bound issuer-clock advancement over a continuously measured monotonic interval and include the declared clock and measurement error. While those bounds and monotonic continuity remain established, the conservative issuer-current-time interval at monotonic reading m >= m1 is:

L = floor(a + r_min × (m − m1))

U = ceil(b + r_max × (m − m0))

L and U are whole Unix UTC seconds. This calculation includes the entire request round trip and timestamp precision. Recompute from the anchor, without accumulating repeated rounding. If the profile cannot substantiate this interval rule, or any input or continuity assumption is unavailable, the clock is uncertain and supplies no ordinary authority.

At the mint-authorization event after confirmation and the recorded top-up-off read, advance the interval to that event, fix its lower bound L as the original origin, and compute the original expiry by checked addition of the selected lifetime. Record the origin, expiry and supporting clock evidence with the intent. Require U to be strictly less than that expiry before recording the intent and again before transmission. There is no separate five-second interval-width or observation-age limit: eligibility follows the conservative current interval and unchanged expiry. A delayed append, probe, send or response consumes the same lifetime.

All arithmetic, duration multiplication, UTC conversion and wire conversion MUST be checked, finite, nonnegative and exactly representable in their declared integer or rational domains. The specified outward interval rounding is permitted; overflow, wrapping, saturation and an inexact wire conversion are not. Supported canonical absolute expiry is a whole Unix UTC second from 1 through 253402300799 inclusive, further restricted by the evidenced profile. An unsupported value refuses before transmission.

Before every ordinary dispatch or actionable continuation, including after an await, advance the valid interval and use its upper bound for admission. Equality with or passage beyond the original expiry ends the affected session before further ordinary work, unless the session still holds its one confirmed renewal; then ordinary work stays withheld for that renewal (below). An unavailable interval withholds authority without claiming that remote expiry or revocation has occurred. Device wall time is a display and discrepancy-check input; it cannot create a later expiry. Each monotonic reading is paired with a wall-clock reading; a difference greater than five seconds, in either direction, between wall-clock elapsed time and monotonic elapsed time since the latest issuer-time anchor is a detected rollback or inconsistent forward movement. Each monotonic reading is paired with a wall-clock reading taken with it; a disagreement greater than five seconds between their elapsed amounts since the last valid pair is a detected rollback or inconsistent forward movement. Detected rollback, inconsistent forward movement, negative or non-finite monotonic readings, lost evidence, or suspension that defeats the elapsed-time bounds makes clock validity uncertain.

A processed suspension requires revalidation before ordinary sends or actionable publication, whether execution resumes hidden or visible. Ordinary hide alone neither invalidates established continuous clock evidence nor pauses time. A narrowly scoped, journaled authenticated clock-verification read, with its necessary route validation, is permitted while ordinary session authority is withheld, provided the worker retains the required store ownership and the session has not ended. This permission supplies no completion, funding, minting or renewal authority and does not give an account credential to a session.

A fresh valid observation may establish remaining validity of the same key and unchanged expiry. A withheld, never-transmitted mint intent MAY then be transmitted unchanged, as that mint's one attempt, only while U is strictly less than its recorded expiry and current authority holds. A fresh observation MUST NOT change the recorded origin or expiry, reset consumption, or revive an ended session. If expiry is established, end at that execution opportunity, or, while the one confirmed renewal is still held, renew there under its rules below. If validity cannot be established, remain withheld or explicitly end. No browser algorithm promises detection of every unobservable hostile clock change or scheduling during a freeze; enforcement of the original absolute expiry remains the issuer’s duty.

The profile MUST evidence a non-resetting aggregate cap over the key’s whole lifetime and absolute-expiry enforcement for new requests. Before making a key usable, the harness MUST check its identifier and exact accepted cap/unit/expiry against the immutable request using the profile’s evidenced response or readback semantics. A successful status alone, or metadata copied from the request, is insufficient. Broader, different, missing or unverifiable acceptance supplies no usable session authority: preserve the attempt, display the discrepancy or uncertainty, and request revocation when an identifier is known. Returned or read-back acceptance is labeled as an issuer report with its provenance; it is not by itself proof of enforcement. A refresh, account-credit change, clock repair or hide/return cannot reset consumption, extend expiry or authorize a replacement key.

**One automatic renewal at expiry.**

The one automatic renewal is offered only at a confirmed cap of 50.00 account units or less, so one confirmation's keys together stay within the 100.00 application ceiling. At such a cap the Start action confirms it with the cap and lifetime. At a cap above 50.00 the Start surface discloses renewal as unavailable at that cap, and the session has one key and ends at its expiry ([ADR-0085](./docs/adr/0085-one-automatic-paid-key-renewal-at-expiry.md)).

- **Expiry only, once.** The renewal follows only the established expiry of the session's first key, at that execution opportunity. Cap exhaustion of either key, including the first key's late exhaustion by work it accepted before the renewal, ends the session and never renews, and so does the renewed key's expiry. A session holds at most two keys.
- **Same terms.** The renewal mint requests the same canonical cap and unit and the same lifetime, for the same session, local account identity and credential generation, pinned profile version and choice generation, with the top-up-off evidence every mint intent needs. Any change of these stops the renewal, and the session ends at that expiry. The renewed key has its own origin, the lower bound L fixed at its renewal mint authorization, and its own fixed expiry, that origin plus the confirmed lifetime, recorded with its intent and never recomputed. The renewal intent is recorded only once L has reached the first key's recorded expiry: there is no lead window and no overlap. Ordinary work stays withheld from the first key's expiry until the renewed key is usable, and a call already accepted on the first key may finish within that key's cap.
- **Holds.** The renewal needs the first key's durably sealed, validated terminal and no lost-key hold. Without them the session ends at expiry, as it does with no renewal. While the clock is uncertain, or while any mint or revoke belonging to the session is unresolved, no renewal intent is recorded and nothing mints. Ordinary work stays withheld until the bar clears or the session ends; a renewal that has recorded no intent has used no attempt. `STA-20`'s and `STA-24`'s holds, the End and cancellation fences, End's irreversibility, the top-up ban and the funding rules are unchanged. End or cancellation processed before the renewal intent prevents the renewal.
- **One attempt, no retry.** The renewal's durable intent consumes its one attempt under the rules above. A refused, lost, malformed or uncertain renewal, or broader, different, missing or unverifiable acceptance, is never retried. It ends the session at that execution opportunity, with End reason `expiry`, and a late identifier goes to the revocation owed after End.
- **Seal and use.** The renewed key follows the same intent, terminal, seal, lost-key and issuer-validation rules as the first key. Its terminal's durable append precedes its first use, and evidence for the superseded first key supplies no authority after the renewal.
- **Revocation.** Nothing is revoked at renewal. The superseded key stays unrevoked until End, up to one more lifetime after its expiry; the issuer's enforcement of its absolute expiry for new requests remains the bound on its use. End's revocation duty below covers every key the session minted.
- **Only this renews.** Hiding, suspension, return, account funding, payment settlement, refresh and clock repair never renew; the renewal comes only from the Start confirmation.

**In-flight work and accounting.**

Immediately before a mint or completion transmission, and before every ordinary dispatch or actionable result/continuation after an await, validate the same session, key, original limits, clock and current authority. At or beyond expiry, cap exhaustion, actual session end or a known incompatible issuer result, admit no new ordinary dispatch or actionable continuation. A delayed first completion receives no extra time. While scheduled hidden, these are the same boundaries as foreground; after freeze the check precedes continued work. No callback is assumed at the physical deadline while unscheduled.

A call already accepted remotely may finish and may incur spend after local expiry or end. The issuer's non-resetting aggregate cap MUST bound all settled and in-flight consumption together; request concurrency cannot multiply the allowance. No claim that local cancellation stops remote execution or billing is made. The profile MUST state and evidence whether expiry stops only new admission or also in-flight work, and how concurrent/in-flight charges remain within the cap; unsupported behavior refuses production minting. The app makes the conservative promise of no further local authority, not guaranteed remote cancellation at expiry.

Late evidence is retained through the ordinary safe journal/finalization path as outcome/accounting only, never as an actionable result or revived authority. A lost/aborted reply remains unresolved and any spend remains unaccounted, not zero or refunded. It creates no automatic retry or replacement mint. The inference unresolved-intent exception remains: STA-24 says “The inference request (`ARC-31a`) keeps its unresolved intent under `STA-8`, shown as unaccounted spend against the session key's cap, and does **not** bar the next request: its only effect is bounded spend, and the next request is the session's only way to continue.” A next request is allowed only while the unchanged session/key/clock/limits remain eligible; no machine-resource barrier or invented local spend reservation is added.

**Revocation owed after End.** A durable End and the existing mint/revocation records MUST
retain the required paid-key revocation attempt, for every key the session minted, even if the
page dies before any revoke intent is appended. On reopening, the existing model-free cleanup/finalization path MUST
derive the outstanding duty from those records, including late mint identifiers, and discharge
it when the account credential and key identifier are available. The account credential is
re-supplied or unwrapped under its existing custody, never supplied to a session or model;
neither a vendor credential nor recovery of the lost paid key is required for revocation.
Absent prerequisites leave cleanup visibly pending, with issuance/revocation unknown where
unestablished. An existing possibly sent revoke remains unresolved for reconciliation under
its ordinary rules, never blindly retried. End creates no new cleanup record family and
supplies no revocation-success evidence. This applies to ordinary End and every holder ended
by Abandon; its sequencing and cross-opening flow remain at `ARC-21`. Existing pre-End
known-id revocation triggers above are unchanged.
Unknown revocation stays unknown through replay; expiry is not evidence of revocation success.
Safe accounting and cleanup may finish after ordinary authority ends under their existing rules;
nothing unlocks another credential tier or revives an ended session.

Cap exhaustion is established when the exact decimal sum of the key's observed spend reaches or exceeds its cap, or by an issuer response that the profile evidences as that key's cap exhaustion; unaccounted spend never establishes that allowance remains. An account-balance refusal is not by itself key-cap exhaustion: it refuses that request and is recorded and shown, and it neither ends, renews nor extends the session. Cap exhaustion of a session's first or renewed key ends that session, even after the renewal has superseded the first key; it never renews. An expiry or cap-exhaustion end is that session's own end; it does not lock the store or end another eligible session.

The conditional symbolic eligibility check is `TauWeb.Authority.keyEligible`, within
[STA-23's checking interpretation](./03-state-and-recovery.md#durable-state).
Its current issuer/clock evidence includes both discrepancy checks as distinct hypotheses;
it establishes no arithmetic, real issuer behavior or production inference admission.
`TauWeb.Authority.request_original_limits_refused` /
`TauWeb.Authority.request_original_limits_without_check` retain changed evidence presented at
the request boundary after a valid original assessment, with
`TauWeb.Authority.request_unchanged_limits_progress` as the unchanged-evidence continuation.
The one renewal is `TauWeb.Authority.renew`, with `TauWeb.Authority.renewalLeft` as the
remaining renewal authority; its availability by cap, the session total and End's revocation of
every key stay outside the checking interpretation. `TauWeb.Authority.renewal_at_expiry_progress`
admits work on the renewed key after its seal and assessment. Each refused/admitted pair keeps
one guard: `TauWeb.Authority.superseded_key_refused` / `TauWeb.Authority.superseded_key_without_check`,
`TauWeb.Authority.successor_requires_seal` / `TauWeb.Authority.successor_seal_without_check`,
`TauWeb.Authority.third_key_refused` / `TauWeb.Authority.third_key_without_check`,
`TauWeb.Authority.early_renewal_refused` / `TauWeb.Authority.early_renewal_without_check`,
`TauWeb.Authority.failed_renewal_ends` / `TauWeb.Authority.failed_renewal_without_end` and
`TauWeb.Authority.changed_terms_renewal_ends` / `TauWeb.Authority.changed_terms_renewal_without_check`.
`TauWeb.Authority.barred_renewal_withholds`, `TauWeb.Authority.cap_exhaustion_never_renews`,
`TauWeb.Authority.superseded_cap_exhaustion_ends`, `TauWeb.Authority.held_key_expiry_ends` and
`TauWeb.Authority.ended_session_cannot_renew` keep the bars, the cap of either key, the hold and
End. `TauWeb.Authority.repair_cannot_renew` and
`TauWeb.Authority.cap_end_cannot_repair` are unchanged; under renewal authority they are joined by
`TauWeb.Authority.renewing_repair_cannot_renew`,
`TauWeb.Authority.renewing_cap_end_cannot_repair` and `TauWeb.Authority.expired_key_cannot_repair`.

**Display.**

Before confirmation, show the supported exact cap and selected whole-minute lifetime together on one Start surface, editable in place, with the cap's truthful account unit and supported range, the visible offered defaults 0.10 and 1440 minutes, and a clear primary Start action naming both limits for this session. Show both as per key. Where the renewal is available at the shown cap, show beside them, in the same account unit, the session total of twice the cap, and that the session renews once, automatically, at the first key's expiry; where it is not, say that renewal is unavailable at that cap. Explain that the lifetime starts at mint authorization after confirmation, before a response or first completion, and that subsequent delays and hidden, frozen and suspended time consume it. Explain that the session mints one key and, where the renewal is available, one more at that key's expiry with the same cap and lifetime, never a third; that cap exhaustion never renews; and that the cap and the session total are not reserved funds, a balance guarantee, an affordability claim or a promise of useful work. It bounds spending in the evidenced account unit only conditionally, as above: where issuer acceptance was evidenced, issuer enforcement holds and automatic top-up is off. Choice-generation identifiers and clock-evidence mechanics MUST stay internal to the worker, journal, binding and validation duties above, outside this ordinary decision surface. Show the account's local display identity without exposing its bearer credential. Cancellation before the mint intent sends no mint; edits or changed binding invalidate the earlier confirmation.

After mint authorization, distinguish offered defaults, confirmed choice, requested original absolute expiry and actually observed issuer facts. Show the original requested expiry in unambiguous UTC, optionally with a labeled local-time view, and a remaining-time estimate only while the clock is valid. Uncertainty is displayed as unknown/verification required, not a reset countdown. Remaining spend is based on observed accounting and labels unaccounted spend; no estimate is shown as a reserved or guaranteed balance. Mint pending/refused/unresolved, clock-withheld, expired/exhausted, renewal pending/withheld, renewed, ended and locked/lost states remain distinct; after a renewal, the renewed key's requested expiry and observed facts are shown as its own. A late reply does not restore a live action or rewrite a request as an issuer observation.

After the session ends at expiry, show observed completed work, unresolved operations and the next eligible Start action, distinguishing completed work from outcomes that have not been established. Retained progress and its presentation supply no remote-completion evidence or fresh actionable result under the ended session. Keep the original session visibly ended, with its outstanding accounting and cleanup visible. For the next Start's separate session, admission and outstanding machine-operation holds, see `STA-23`.

Ordinary hide/return preserves the same session and confirmation and needs no fresh consent or passphrase merely for the hide. `STA-23` says "Before session admission, and beside the app Lock action, the harness MUST plainly show that switching apps or locking the device screen may leave data-key, seed, account and machine authority unlocked in memory indefinitely; permitted work, including already approved destructive actions such as a disk wipe, may run unseen." The display updates at the next execution opportunity; it promises neither a deadline callback while frozen nor remote cancellation or erasure.

The exposure from a leaked session key is the lesser of the remaining balance and that key's
cap. That bound is the whole reason the tiering is worth building, and it holds only while
top-up stays off. A session with its renewal holds two keys, so its exposure is the lesser of
the remaining balance and the session total of twice the cap, under the same conditions.

**One limit is stated rather than solved.** A session key can read the *account's* usage
history — timestamps, model names and costs across every key, with no prompt content. So a
session observes that its siblings ran and what they cost. `SEC-1` binds what a session can
reach on machines and says nothing about what it can learn about other sessions; this is
weaker than access and is not nothing. There is no remedy available at the aggregator, and the
information carries no address, no content and no credential.

**This is where lnrent becomes structural.** Paying for inference is **solved**, and verified
rather than assumed (2026-09-05): the default aggregator issues a working credential from a
single unauthenticated call with no email address, funds over Lightning from ten cents, and
answers a browser origin directly. Cloud vendors
are not: they want an account, a card, and a recurring billing relationship, and a 3-of-5
federation across distinct vendors means several of those. Without something like lnrent,
`OVR-5` collides with the operator's willingness to open billing relationships, and vendor
diversity quietly collapses to whatever account they already had. A vendor that sells machines
by Lightning invoice with no account is the same escape seen from the buying side; the first
candidate passed `OPN-24`'s target criteria in its phase B; as a jump vendor it is still
open.

**ARC-31b The candidate order is chosen by rule at pin time, read for availability at session
start, and maintained by a job that proposes and never lands its change.** `ARC-31` says "the publisher
selects the models" and that it "supplies the model choice in the signed bundle
(`bundle/inference.toml`)"; this amendment says what that choice is made of and how it is read
([ADR-0033](./docs/adr/0033-the-model-is-chosen-by-rule-at-pin-time.md)).

- **The candidate order is a bundle value.** `bundle/inference.toml` carries an ordered list of
  model slugs, each with its maker recorded beside it — `SEC-9` says "The maker is a fact the
  bundle records beside the model, never parsed from the model's name".
  Each candidate also carries its hand-taken requested `provider`, sent as that selected
  candidate's `provider.only` together with `zdr` — ADR-0033 says "It is a hand-taken value."
  Missing or empty candidate providers MUST be rejected as selection inputs and MUST fail
  the build; the harness MUST NOT select an entry with a missing or empty provider, including
  when the model list is unanswered. The **eligible set** is every model the aggregator lists that carries the zero-retention badge or is named on the
  publisher's allowlist (`ARC-31a`, `TRU-A1a`), can call the tool set (`ARC-43`) and clears the
  context floor below. The order is the eligible models the aggregator flags as popular, in its
  order, then the rest of the eligible set newest first, to a fixed depth. It is ordered for
  availability only and says nothing about strength. Every count the rule produces is what
  `eligible-set.py` prints over the committed snapshot beside it
  (`docs/findings/2026-09-22-provider-routing/`); the recorded output beside them is today's,
  and no count lives in prose.
- **The context floor.** A candidate whose listed `context_length` is below the floor is not
  eligible. The floor is the publisher's decision, carried in `bundle/inference.toml` under
  `context_floor`; an empty value fails the build, as does an empty candidate list.
- **The session-start selection.** The harness reads the aggregator's model list once, at
  session start, and takes the highest-ranked candidate it finds there. "Still listed" is read
  from the list's own entries and never from an HTTP status, and a body that is not a list is
  no answer. A well-formed list containing none of the signed candidates is also treated as
  unanswered. A list that does not answer moves the session nowhere — the harness calls the
  **first** candidate and MUST record the selection as **unconfirmed** — and nothing else moves
  a session down the order: not a failed call, not a stuck session, not a stronger sibling. The read is fetched external
  content, and `SEC-8` says "All tool output and fetched external content MUST be typed as
  untrusted and MUST NOT authorize an action on its own, declare capabilities, or override
  policy"; the read complies, because the signed order is the authorization and the read can
  only remove a candidate from consideration, never add one. The selected candidate is the
  session's **configured model**: `STA-10` says the exposure ledger is "the per-machine history
  of every configured model that has ever touched a machine", and the model `STG-17`'s
  provenance record carries and the `model` in `ARC-31a`'s terminal record are the same
  selection, not the first slug of the order.
- **The proposing job.** A daily scheduled job in this repository recomputes the eligible set
  from a fresh snapshot, runs `TRU-A1a`'s probe over every allowlisted entry, and **opens a pull
  request only when the proposed bundle changes** — a candidate retired, its badge or tool
  support changed, an allowlisted entry that probe proposes for removal, or a new entrant
  clearing the floor. Existing candidate pins MUST stay attached to their slugs when the order
  changes. For a new entrant without a publisher pin, the job MUST propose `provider = ""`
  and include in the pull-request body the zero-retention-capable providers the aggregator
  lists for that specific model, on both creation and update, replacing stale evidence.
  It MUST NOT choose a provider, whether from the maker, the slug or the discovered list.
  Missing credentials or inconclusive discovery MUST fail the run without a proposal;
  an incomplete proposal is neither selectable nor shippable. It MAY commit the proposed
  bundle change on a proposal branch, but
  MUST NOT commit directly to the default branch or merge its proposal: `TRU-A1` says "Model selection ships in
  the signed bundle (`bundle/inference.toml`)", and that authority stays the publisher's. Its
  credential is the **publisher's own** aggregator account and its spend the publisher's, never
  an operator's balance or session key: `ARC-31` says "The publisher handles neither the money
  nor the credential", and that stays true of the operator's procured path. The job's workflow
  file (`.github/workflows/candidate-order.yml`) implements this contract and adds nothing to it.
- **What this is not.** The order is never `ARC-16`'s escalation rung; `STG-17` carries the
  MUST NOT, and this requirement does not repeat it.

## Distribution

**ARC-32** The application MUST be served from a **single origin**, as a static HTTPS host.
No app store, no package manager, no install step — that is the product. Builds MUST be
reproducible and their hashes published, so a third party can verify that the served bundle
matches the published source
([ADR-0006](./docs/adr/0006-single-origin-with-reproducible-builds.md)). The build is made in
the implementation repository from this one pinned at a commit; the publisher-chosen inputs it
compiles in live here under `bundle/`
([ADR-0031](./docs/adr/0031-the-specification-and-the-implementation-are-separate-repositories.md)).
The static host MUST send `ARC-33`'s policy as a `Content-Security-Policy` response header
covering the worker scripts. A site-wide header suffices; per-path control is not required.

Origin diversity — a different mirror per machine — was considered and **rejected on user
safety, not security.** Instructing someone to open a second URL on a second device is
behaviourally identical to phishing, and the target operator is precisely the person least
equipped to tell the difference.

So the bundle remains a common-mode component — the largest, and the one that carries the
briefs, though not the only one: the software signer is another (`TRU-E7`). Reproducible
builds make a compromised bundle detectable, not preventable, and the target operator will
not verify a hash on a phone. The mitigation that matters is **third-party watchdogs** —
independent parties routinely fetching and comparing the served bundle, so an attacker
cannot know who is checking. Neither reproducible builds nor watchdogs exist today
(`OPN-15`).

**ARC-33** Content-Security-Policy is **not** the security boundary for off-machine calls —
approval and recording are (`SEC-4`, `SEC-12`) — but it is the boundary for code the harness
never meant to run, and the two are different directives.

The policy binds every context the bundle runs code in: the page, the harness worker and
any session worker, however started. The harness worker not under the policy MUST refuse to unlock;
a session worker not under it MUST refuse to receive credentials. Each says why. Its self-check MUST be the first
thing it runs, before any dependency loads; dependencies load afterwards by dynamic import.
The check MUST establish refusal of `import()` of a `data:` module and a cross-origin module,
and of `eval` and `Function`. It MUST NOT rest on `eval` alone: earlier code can patch a
global. Comparing a violation event's policy with the directive list below is an
implementation option. ADR-0046 records the rejected inheritance shim.

- **`connect-src` is permissive** for `https:` and `wss:` alike. The design does not restrict
  what the harness can *reach*; it restricts what runs without the operator's say. Exactness
  for the relay was only free while its origin was a constant, and the bring-your-own and
  self-hosted trajectories make it configuration.
- **`script-src`, `object-src` and `base-uri` stay strict** (`script-src 'self'
  'wasm-unsafe-eval'`, `object-src 'none'`, `base-uri 'self'`). Approval and recording are
  functions inside the bundle; **injected code never calls them.** The bundle is already the
  largest concentrated risk, with no reproducible builds and no watchdogs today, so this is
  a control that binds that risk, requiring the host header and worker self-check.

**ARC-34** Continuous integration MUST run the CORS probe on every push, because browser
reachability is an external dependency that can regress silently.

[relay-source]: https://github.com/douglaz/paid-tcp-relay/tree/a32fe8de0a9a972d161221ea606fcee1ba0f3c97
