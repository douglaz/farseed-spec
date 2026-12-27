# OpenSSH's per-source penalty behind a shared address

Measured 2026-12-27 in throwaway containers with stock packages. One sshd with key sign-in only; an owner
and a stranger connect from the same address, as they do through one relay. The stranger tries a wrong key
four times; then the owner signs in with the right key.

| Distribution | OpenSSH | Default | Owner back after | `PerSourcePenalties no` |
| --- | --- | --- | --- | --- |
| Debian 13 | 10.0p2 | owner refused | about 22 s | owner signs in |
| Ubuntu 26.04 | 10.2p1 | owner refused | about 22 s | owner signs in |
| Arch | 10.6p2 | owner refused | about 20 s | owner signs in |

- sshd logs `drop connection … penalty: failed authentication`. TCP connects; sshd then sends one
  plain line that begins "Not all" ("Not allowed at this time" in OpenSSH's source) instead of its version, and
  closes the connection. An SSH client may show no reason.
- By OpenSSH's documentation repeated failures add up, to 10 minutes by default. Not measured here.
- Setting single penalties to 0 is fragile: Arch's 10.6 has `invaliduser`, which the older versions do not know.
- An sshd before 9.8 does not know the option and refuses a configuration that names it.
- The configuration files inside the distributions' cloud images, read the same day: Debian 13 and Ubuntu
  26.04 say `PasswordAuthentication no`. Arch says nothing, so sshd accepts passwords there, but its default
  account is made with a locked one. A rule that looked only at sshd's setting would miss Arch.

The rule that follows is in `ARC-41`.
