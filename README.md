# Farseed specification

Farseed is a client-side AI harness for provisioning and operating infrastructure
from a phone browser. The goal is for an operator to do that without handing any one
party the ability to act across all of their machines. Several parties still carry
trust. The design specifies [isolation and credential exposure](04-security-model.md)
and [who must be trusted](05-trust.md). The separate vault threshold claim belongs to
the [btc-policy tenant](docs/tenants/btc-policy/profile.md).

This repository holds the specification, decisions, formal companion and
publisher-chosen inputs. The [Farseed implementation](https://github.com/douglaz/farseed)
pins it as the `spec/` submodule under
[ADR-0031](docs/adr/0031-the-specification-and-the-implementation-are-separate-repositories.md).
Farseed was called `tau-web` until November 2026. Some documents still use the former name.

[`v1.0.0-rc.1`](https://github.com/douglaz/farseed/releases/tag/v1.0.0-rc.1) is a published
pre-release for testing. The lab checks cover installation and browser pairing with a
self-hosted relay. In-app server rental is a preview. The
[release notes](https://github.com/douglaz/farseed/blob/v1.0.0-rc.1/docs/release-notes-1.0.md)
list the evidence and known limits. The [conformance checklist](07-conformance.md)
defines what each path must demonstrate for admission.

## Start here

Read the [overview](00-overview.md) for the problem, scope and constraints, or the
[executive summary](executive-summary.md) for a shorter account of the design.

| Document | What it covers |
| --- | --- |
| [Architecture](01-architecture.md) | Browser, worker, relay and vendor boundaries |
| [Channel](02-channel.md) | Machine access and routes to a pinned host key |
| [State and recovery](03-state-and-recovery.md) | Durable state, crashes and lost devices |
| [Security model](04-security-model.md) and [trust](05-trust.md) | Invariants, credentials and trust assumptions |
| [First stage](06-first-stage.md) and [conformance](07-conformance.md) | Paths and their admission evidence |
| [Open questions](08-open-questions.md) and [task list](TASKS.md) | Unresolved questions, closure criteria and work |
| [Requirement conventions](docs/requirement-conventions.md) and [glossary](CONTEXT.md) | Stable identifiers, withdrawn identifiers and domain vocabulary |
| [Decisions](docs/adr/) and [tenant profiles](docs/tenants/) | Design rationale, optional tenants and the built-in ad-hoc profile |
| [State-machine atlas](docs/state-machine-atlas.md) | Rules and selected witnesses for state and recovery |

See the [bundle](bundle/) for publisher-chosen inputs, and the [prototypes](prototypes/),
[findings](docs/findings/) and [draft briefs](docs/briefs/) for supporting evidence and
material.

## Run the checks

With Nix installed, run these commands from the repository root in order.

```sh
nix develop --command bash tools/check-all.sh
nix develop --command python3 -m unittest discover -s tools/tests -v
nix develop --command bash tools/check-controls.sh
```

The first command builds the [formal companion](tools/formal/) and checks the
specification. The last command checks that deliberate faults are rejected.

## License

Licensed under either of

- Apache License, Version 2.0 ([LICENSE-APACHE](LICENSE-APACHE))
- MIT license ([LICENSE-MIT](LICENSE-MIT))

at your option.

Unless you explicitly state otherwise, any contribution intentionally submitted for inclusion in
this work by you, as defined in the Apache-2.0 license, shall be dual licensed as above, without
any additional terms or conditions.
