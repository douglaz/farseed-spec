# Publisher relay input schemas

For build selection, see `CHN-19`. The templates below use placeholders.

## Fixed publisher locator

`CHN-19` says "The build MUST compile one `wss://` TCP relay URL and its operator's
name from `bundle/relay-locator.toml` at its pinned specification commit."
The [bundled fixed locator](../../bundle/relay-locator.toml) has exactly two top-level string
fields, `url` and `operator`. For `url` validation, see `CHN-19`. `operator` is the nonempty
operator name. For the trust display, see `TRU-A2`.

```toml
url = "wss://<TCP relay endpoint>/"
operator = "<operator name>"
```

## Publisher-signed relay discovery

For the compiled publisher key and public discovery starting set, see `CHN-19`.
For the announcement format, see [paid-tcp-relay][relay-source] WIR-14. The template
for `bundle/relay-discovery.toml` is below.

```toml
# CHN-19: compiled from the pinned specification commit.
publisher_pubkey = "<64 lowercase hex characters>"
nostr_relays = [
  { url = "wss://<public discovery endpoint>/", operator = "<operator name>" },
  { url = "wss://<independently hosted discovery endpoint>/", operator = "<operator name>" },
]
```

For starting-set and notify-input authority, see `CHN-19` and `SEC-8`.

[relay-source]: https://github.com/douglaz/paid-tcp-relay/tree/a32fe8de0a9a972d161221ea606fcee1ba0f3c97
