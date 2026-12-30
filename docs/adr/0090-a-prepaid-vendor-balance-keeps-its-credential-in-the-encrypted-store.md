# A prepaid vendor balance keeps its spending credential in the encrypted store

Decided 2026-12-30, before any vendor of this kind is offered.

## Context

`SEC-5` row 1 keeps a vendor API credential in "Browser memory only". It was written for an account the operator
already has at a vendor: a login or a password manager brings the credential back, and it may reach machines and
money that have nothing to do with the harness.

An account-free vendor has no such account. The harness enrols, the vendor answers with a spending credential and a
recovery credential, and the operator pays a deposit into the balance they open. That is the shape of the inference
account (`SEC-5` row 14), which the store already keeps.

With the credential in memory only, every reload between the payment and the finished machine would need the
operator to type the recovery credential, and a phone reloads a page whenever it needs the memory. An order that was
sent could not be read again until then.

## Decision and owners

- `SEC-5` row 27 owns the spending credential: in the encrypted local store, for the typed adapter only.
- `SEC-5` row 28 owns the recovery credential: shown for the operator to save, and never stored.
- `SEC-4` owns the flow that enrols, opens a deposit and mints a new credential. `ARC-30` owns what must hold before
  the first deposit. `STA-14` owns what survives the phone, and `STA-17` what Replace must end.
- Row 1 continues to govern the credentials an operator supplies for a typed vendor adapter.

## What it costs

Whoever opens the local store can spend the balance and delete the machines bought with it. With an empty
passphrase that is anyone holding a copy of the store, at once; with a short one, anyone who guesses it offline
(`SEC-5` row 18), as for the inference balance. The balance
cannot be paid out, so what can be lost is the balance and those machines. A new spending credential from row 28 ends
the one in a lost or copied store; it undoes no earlier spending.

Losing row 28 leaves the balance usable on this phone and takes away the only way to end a stolen spending
credential. Losing both strands the balance and leaves its machines out of reach through the vendor.

## Alternatives considered

| Option | Disposition |
|---|---|
| Memory only, as row 1 | Not chosen: a reload in the middle of a paid order stops it until a long credential is typed on a phone |
| Store the recovery credential too | Not chosen: it outranks the spending one, and the operator's copy is what ends the spending credential in a lost store |
| Export the spending credential in the sheet | Not chosen: the recovery credential already restores access, and a sheet would add a second bearer copy |
| Derive the credential from the seed | Not available: the vendor mints it, and `STA-22a` defines no role for one (`SEC-5` row 22) |
