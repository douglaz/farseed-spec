# 05 — What must still be trusted

Everything runs on something. The phone's silicon, its operating system, the browser, the
model, whoever serves it, the cloud vendor, the server's firmware — any of them could carry a
backdoor, and following that regress to the end leaves you hand-fabricating chips in a
Faraday cage. **There is no zero.** So this document does not try to be short. It tries to be
accurate, and it sorts the parties by the one distinction that changes what anybody can do
about them: **who chose them.**

```mermaid
flowchart LR
    subgraph U["Unavoidable — true of any software"]
        U1[The operator's device]
        U2[The stack underneath]
    end
    subgraph E["Elective — the operator or publisher chose it, and could choose otherwise"]
        E1[Cloud vendor]
        E2[Inference proxy]
        E3[Inference provider]
        E4[A majority of the models]
        E5[Scanner's model]
        E6[Untyped-scope services]
        E7[Software signer]
        E8[Artifact source]
        E8a["Package/cache signing keys<br/>both distributions"]
        E9[Delegated receiving service]
        E10["Public Nostr relay,<br/>if the operator adds one"]
        E11["Jump vendor and path,<br/>where a first contact uses one"]
        E12["An operator application's<br/>model provider"]
        E14["An operator application's<br/>remote-access service"]
    end
    subgraph A["Added by this product — the only tier the design controls"]
        A1[Bundle + publisher]
        A2["TCP relay and, where selected,<br/>public Nostr discovery"]
    end
    A -->|"guarded by SEC-10"| GUARD([Grows only when someone decides it should])
    E -->|grows when the world does| WORLD([Not guarded])
    U --> WORLD
```

## Unavoidable

True of any software anyone runs, and not improved by this design.

**TRU-U1 — The operator's device**, its silicon, its operating system, its browser. It holds
the credentials, runs the bundle, and carries all concurrent sessions, so it is common-mode
across every machine. A deliberate trade: requiring five devices would defend against a
compromised phone while guaranteeing that an operator who owns one phone never finishes setup.

**TRU-U2 — The stack underneath everything**: the operating systems on the machines, their
package repositories, the certificate authorities. Trusted here no more and no less than
anywhere else. Naming each one would make this list unbounded without making it more honest.

## Elective

Real trust, and **the operator or the publisher chose it and could choose otherwise.** This is
exactly the set a hosted service picks on your behalf, silently and unlisted.

**TRU-E1 — The cloud vendor**, under every design considered. It owns the machine's memory and
disk. Host-key pinning buys transport safety, not vendor independence; vendor independence is
what placing machines at several vendors buys.
At LNVPS, the operator's shared email address links the separate per-machine accounts at the
vendor, and HTTP ordering records the buyer's IP address and country
(`docs/findings/2026-10-08-lnvps-research.md` §3).
`STG-21a` says "The combined reads are admitted despite the verified administrative transfer/purge races
recorded in `TRU-E1` and ADR-0042, on the accepted assumption that a staff transfer is improbable."
The source permits both an original-account purge to return a valid
404 before the VM ownership check while the transferred host survives, and a receiving-account
purge racing a transfer to remove the VM row without host teardown. Both can satisfy the
combined reads without host destruction. They are source-derived counterexamples, not live
observations or reproduced database races. Later payment can also un-delete a soft-deleted id
and queue a rebuild. `STG-21a` says "No post-confirmation reappearance handling is specified: the resulting billing-display gap remains,
and completion does not claim permanent id absence or coverage of that gap."
For the rationale, see ADR-0042; for conformance, see `CNF-112`.

**TRU-E2 — The inference proxy: the one the operator funds, and the aggregator it appears to
route through.** Procured inference uses the candidate order in `ARC-31b` behind a single
funded proxy; that selection supplies availability fallback, not different weights per
machine (`OPN-27`). The proxy can alter every prompt and response it carries, so it remains
a common party across the machines even if their configured models differ. Adding a second
is a supported move, not a redesign.

**The row also carries a second name, by inference, dated 2026-09-23: OpenRouter.** A request
carrying a provider selection (`only`) comes back in OpenRouter's response schema — `gen-`
ids, `native_finish_reason`, `usage.is_byok`, `cost_details.upstream_inference_cost` equal to
`usage.cost` — while a request carrying `zdr` alone does not switch, and the funded aggregator's
`api-docs` page (read 2026-09-23) still accepts a legacy `"type": "openrouter:web_search"`
alias (`docs/findings/2026-09-22-provider-routing.md`). An OpenRouter-compatible router run by
the funded aggregator itself would produce the same schema, which is why this is inference and
not verification. The harness sends a selection on every call, so if the inference holds the
default path transits two aggregators. `SEC-10` says "The trusted-party list MUST NOT grow
silently"; a dated name here is the opposite of silence, and whether the inferred party earns a
row of its own — with its own retention posture and jurisdiction, about which nothing is
recorded — waits on the confirmation `OPN-23` now asks for. Two things this row does not cover:
the paragraph below is about the funded aggregator alone, and if a second proxy (`OPN-7`) resold
the same upstream, two proxy domains would share a party and no display shows that today.

**What is known about the default one, verified 2026-09-05 against its own pages and its live
API.** It states that it stores no prompts, keeping only token counts against a random
identifier, and it offers three retention tiers of which the weakest is the API's default
(`ARC-31a`). It holds the operator's funds prepaid and non-withdrawable. Against that: **it
names no legal entity, no jurisdiction and no governing law**, its own About and Contact pages
are linked and return 404, its arbitration clause specifies no forum or seat, and its terms bind
the user to a usage policy and a sharing policy **that do not exist yet** and take effect on
posting. There is no status page and no published reliability record. It is a real, actively
shipping, two-named-person operation with essentially no corporate transparency, and the
exposure is bounded by the balance the operator chose to fund — which is the only reason that
combination is acceptable at all.

**TRU-E3 — The inference provider behind the proxy.** The aggregator does not run the weights;
it routes to whoever does, and that party sees and can rewrite every prompt and response sent
to it. It stays named here because observation is not separation.

**This party is now requested per machine, not observed after the fact.** The row used to promise
an *observed* count read from a response header; checked against the default aggregator on
2026-09-05, **no response field or header named the provider that served a request**, and the
browser could not read one if it did. On 2026-09-22 a `provider` field appeared on the
`provider.only` path, as the proxy's own report (`docs/findings/2026-09-22-provider-routing.md`).
So the harness **asks** for a provider in each call, using the aggregator's routing object, and
the display shows what was asked (`ARC-14`). The aggregator's documentation was recorded as
saying it may override the request — that is this row's trust exactly, not a new one, since the
proxy above it can already alter everything it carries (`TRU-E2`). What cannot be shown is
whether the request was honoured, and the label *requested* is what keeps that honest (`SEC-9`).
The aggregator now reports a provider in its responses to a selection; `SEC-9` says "A
response's own report of the provider is compared, never shown as a count", and `OPN-23`'s
standing ask is for the report's semantics and its name mapping, which no response can supply.

**TRU-E4 — A majority of the models**, being both honest *and* competent.

**TRU-E5 — The scanner's model, when the operator engages one** — trusted to see the machine
topology and to report honestly, never with access. A lying scanner cannot touch a machine;
what it can do is steer the operator, which is why its findings are reports and never triggers.

**TRU-E6 — Any service an approved untyped call reaches.** The operator hands it a credential
whose authority the harness cannot bound, so for the life of that key the service is trusted
with everything the key can do. This class cannot be enumerated in advance — which is why it is
named here as a class, and why each approved scope must appear in the trust display until its
credential is revoked or rotated, not merely while the approval stands. A vendor reached
through an untyped vendor scope (`SEC-4`) is in this class as well as being `TRU-E1`: it holds
a key the harness cannot bound, at an API that can remake the machine.

**TRU-E7 — Whoever signs the software the machines run.** For a single machine the signer is
trusted for that machine, the same shape as any installed software. For a federation it is
sharper: briefs install the same release on every machine, so the signer is common-mode across
the federation in the same shape as the bundle. `ARC-25` pins the bootstrap and `ARC-25a` fixes
which package signers are accepted; neither removes a signer's authority over the packages it
signs later, which is `TRU-E8a`. Software the tenant itself ships is bounded only by its own
release signing.

**TRU-E8 — The artifact source.** The chosen distributions (`ARC-24`) are not offered by the
dedicated vendor's automatic installer, so the system is written from inside rescue and the
bits come from somewhere: an image, a mirror, a channel. **Whoever controls that source decides
what every machine runs**, which is the same blast radius as the bundle. It is pinned from the
browser against a value that ships in the signed bundle (`ARC-25`), which makes it detectable
rather than trusted blindly, in the same discipline as the machine pinned by host key. Until the
pin exists in an implementation, this party is trusted outright.

**TRU-E8a — The package or binary-cache signing key holders.** Both declared distributions
rely on them (`ARC-25a`). Alpine's minirootfs hash does not cover the kernel, SSH server and
other packages fetched afterwards; those are admitted through its signed repositories.
NixOS admits additional store paths through its binary-cache signatures. The bundle fixes
which signing keys are accepted, but a holder of an accepted key can supply changed binaries.
This authority is elective through the package/cache policy, and choosing Alpine does not
remove it. The trust display names the actual accepted signers and never presents a bootstrap
image hash as a hash of the complete installed system.

**TRU-E10 — A public Nostr relay the operator adds to the relay set** (`CHN-18`). Elective in
the plainest sense: the publisher's relay is mandatory and sufficient, and this is a resilience
choice. What it costs is stated because it is not obvious: it sees a cloud address publish a
wrap to an inbox, and — on three of the four public relays tested — it serves that inbox to
**anyone who asks**, not only to the authenticated recipient. It cannot read the introduction
or forge one. Per-machine recipients mean one listable inbox maps to one machine and not to an
operator; the operator's own subscriptions from one address are what correlate them, and that
correlation is available to the relay and to nobody else.

**TRU-E9 — A delegated receiving service, where a tenant uses one.** Under `ARC-38` a runtime
obligation may be met at a third party that notifies the machine, and for Lightning that is the
only way to keep spending authority off a multi-tenant box. That party sees the payment flow and
custodies value between receipt and sweep. It is elective — the operator picks it and can pick
another — and it is named here rather than absorbed, because `SEC-10` prices an unlisted addition
as a schema migration. The exposure is bounded by how often the operator sweeps.

**TRU-E11 — The jump vendor, and the path from a jump host to its target**, where a machine's
first contact is made from a jump host (`CHN-R6`). The jump vendor owns the jump host's memory
and disk; with its image and the networks between the two machines, it is trusted at that one
contact, because any of them can put its own key in front of the browser there. `CHN-R6` says
"The first direct connection to the target through the relay MUST present the key pinned from
the jump host", which leaves a substitution only to a party standing on both paths. One jump
vendor used for machines at several target vendors is one party at the first contact of all of
them, a common mode the display names. Elective: the operator accepted the route by its label,
and a vendor with a route of its own needs no jump host. It is a row because `SEC-10` says "The
trusted-party list MUST NOT grow silently".

**TRU-E12 — The model provider of an operator's application**, where the operator installs one
(`ARC-1a`). An always-on agent with a model of its own sends what it reads on its machine to
whoever serves that model, under a key the operator supplied as an application secret. Under an
application inference key the harness minted for it (`ARC-1b`), the application reaches its
model through the procured path's aggregator, which the operator's press chose for it; otherwise
the harness does not choose that party. Either way the harness asks nothing of it: the retention
request of `ARC-31a` and the counts of `ARC-14` cover the harness's own inference and none of
the application's.
Elective — it comes with the application the operator chose — and listed in the trust display
beside the application for as long as a live placement without an uncorrected operator report names that
application on that machine. An uncorrected report (`ARC-43`) ends only its own placement's part in that
listing; it says nothing about what the provider already received. Recovery of that display is
governed by `STA-16`, including its as-of-export qualification.

**TRU-E13 — The scan-time answerer on the machine's address inside the vendor's network**,
for the LNVPS published-key route (`CHN-R7`). The vendor's hypervisor scans whatever
answers there and publishes the observed keys over TLS
([research](./docs/findings/2026-10-08-lnvps-research.md) §1). This party can influence
which key the vendor publishes at first contact. It is the route's accepted residual,
alongside the vendor in `TRU-E1`; `CHN-R7` owns its rule and display wording.

**TRU-E14 — The remote-access service of an operator's application**, where the operator
connects one, such as T3 Code's. Whoever holds the account the operator links, and the service
itself, can reach the agents on that machine, outside the harness and its approvals. The screen
that offers the connection MUST say so before the operator connects. Elective: the operator
connects it and can disconnect it. This access outlasts the link code (`SEC-5` row 26).

## Added by this product

The only set the design controls, and therefore the only one worth an invariant. **`SEC-10`
guards this tier.** The other two grow when the world does; this one grows only when someone
decides it should.

**TRU-A1 — The app bundle, and the publisher who serves it.** This is the application itself
rather than a third party, but it is not diversified across machines and it carries the briefs,
so a compromised host can serve one build that misbehaves on every machine — and can serve a
good bundle to anyone who looks like a checker. **The largest concentrated risk in the design.**
`ARC-33`'s strict `script-src` is the one cheap control that binds it, and reproducible builds
plus watchdogs (`OPN-15`) are the mitigation that would matter and does not exist yet.

On the default path the publisher also selects the models, which is acceptable only because it
is already trusted for the bundle and because bring-your-own inference exists as the escape
hatch. If that hatch is ever dropped, the arrangement stops being defensible. **That is now the
whole of its procured-path role**: the operator funds the balance and holds the credential, so
the publisher handles no money and issues no credential (`ARC-31a`,
[ADR-0028](./docs/adr/0028-procured-inference-is-the-operators-balance.md)). Model selection
ships in the signed bundle (`bundle/inference.toml`), so this adds nothing the bundle did not
already carry.

**This entry covers governance as well as compromise.** Because briefs ship in the bundle, the
publisher decides which tenants can exist and when a tenant's change reaches operators
(`ARC-40`). That is authority exercised legitimately rather than a failure mode, and it is
listed here because an unnamed power is exactly what this section exists to prevent. It is a
bootstrap seat with a stated trajectory, not a resting state.

**TRU-A1a — The publisher's allowlist of proprietary models.** `TRU-A1` says "On the default
path the publisher also selects the models" and "Model selection ships in the signed bundle
(`bundle/inference.toml`)"; the allowlist is that selection exercised by name. The **allowlist**
of proprietary models that route zero-retention is the publisher's judgement, carried in the
signed bundle (`bundle/inference.toml`) as `{ slug, provider }` entries, each with its own
hand-taken requested provider. Missing or empty allowlist providers MUST be rejected as selection
inputs and MUST fail the build. A model entering the candidate order from the allowlist MUST
inherit that entry's pin. A slug that appears both in the candidate order and on the allowlist
MUST carry the same provider in both; a mismatch MUST be rejected as a selection input and MUST
fail the build. An allowlisted model is admitted to the eligible set beside the models
carrying the aggregator's zero-retention badge (`ARC-31a`) and is never ordered by the
publisher: the order is `ARC-31b`'s, and the allowlist admits candidates without ranking them.
The proposing job probes each allowlisted entry with the model, that entry's own pinned provider and `zdr`
together, even when the slug is outside the candidate order — the bundle's routing shape, case G of
`docs/findings/2026-09-22-provider-routing.md` — and proposes removal when one stops routing.
Unpinned discovery MUST NOT substitute for this routing-success probe.
What the job does with a proposal, its credential and its spend are `ARC-31b`'s contract, and
this entry states no part of it. What the allowlist carries is a risk ADR-0033 records:
"proprietary models are usually served by their maker, which is `SEC-9`'s same-party case by
default".

**TRU-A2 — The relay**, once it exists. It cannot read or alter a session whose host key was
pinned out of band, but **it learns the machine topology** — which operator, which destination,
when, accumulated, is the machine set (`CHN-13`) — and one that authenticates callers and
constrains destinations decides who may connect where. A first contact with no pin is refused
through it (`CHN-R4`), so it is never the party a key is taken from on trust; at a jump-host
first contact it carries the outer ciphertext and sees the jump host (`CHN-R6`). **The Nostr relay beside it** (`CHN-18`) is the same party learning
the same thing by another route — a cloud address publishes to an inbox, the operator's address
reads it — and it cannot forge an introduction, since it never holds a sender key. It is not a
new row.

On the default path its operator is **the publisher**, so the entry is less a new party than
the publisher's second capability — bundle plus topology. The trust display MUST name the relay's
operator, using the compiled operator name for the fixed publisher locator (`CHN-19`). For a fixed
publisher locator, the trust display MUST identify the URL as compiled into the build and state
that it provides no signed continuity or withdrawal. It MUST state that if the relay moves and
its former domain stops serving it, older builds lose access to that default until replaced.
The publisher's seat is a **bootstrap**: the relay is direct-first and minimum-usage
by design, and the product moves the operator to a relay on a maintained machine of their own
once one exists. That machine's own bound model then becomes a potential metadata observer,
priced rather than hidden (`CHN-14`). An external relay still carries management and scans
of the relay-host machine itself (`CHN-11`); self-hosting does not eliminate that route's
availability or topology exposure.

When the build selects signed discovery, CHN-19's compiled discovery set is a separate
publisher-default dependency. Its public endpoints
see the reader's network address, query key and timing, can correlate repeated reads, and can
withhold or replay signed events within the client's validity and ordering limits. Discovery sends
no holder pass key, pass index, seed, destination or private notify wrap. The trust display names
the configured operators of the discovery endpoints and marks them as required for
publisher-default discovery, separately from elective notify additions in TRU-E10. Signature
verification limits locator forgery by those endpoints; it does not hide read metadata or
establish that the newest event was returned. The publisher discovery key can redirect the TCP
route and therefore who observes its topology; a compromised key does not defeat end-to-end host
pins or authorize a call. For relay-state continuity across advertised URLs, see
[paid-tcp-relay][relay-source] `OPR-10`. Public discovery is an additional use of the named Nostr-relay party
class, accounted for here rather than represented as an operator-elected private inbox.

**TRU-A3 — Retired. The coordinator is not a party this product adds.** It was listed because
its reach was believed broader than anything else the application does — every machine's client
keypair, held at once. `ARC-19a` establishes that post-harness machinery holds no channel at
any point and at most the credential its profile declares; btc-policy's coordinator runs after
sealing, when no member has SSH to reach, and its credential is peer-equivalent to a
member's. Its reach is therefore narrower than the application's own, since the application
holds every session. It is deterministic code from the signed bundle, so whatever trust it
needs is already `TRU-A1`'s, and the federation it forms is the tenant's object rather than the
harness's.

The row is kept as a retirement rather than deleted because "the coordinator reaches inside
every member" is the intuitive reading of what a coordinator is, and a reader who re-derives it
should find the answer here.
[ADR-0026](./docs/adr/0026-the-coordinator-is-the-tenants-and-runs-after-sealing.md) carries the
reasoning.

## What this product actually removes

The party that would otherwise pick every entry in the elective tier and hold the credentials
besides: **the service operator.** That is the whole of the claim. It is a smaller claim than
"trustless" and it is one that survives contact with the regress above.

[relay-source]: https://github.com/douglaz/paid-tcp-relay/tree/a32fe8de0a9a972d161221ea606fcee1ba0f3c97
