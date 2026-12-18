# tigr_http documentation

- [Installation](installation.md): what to install for each import.
- [Server](server.md): the tigr_net server, streaming bodies, limits, shutdown, replaceable transport.
- [Loopback HTTP](loopback.md) for local browser interfaces.
- [Client](client.md): the tigr_net client, the sans-IO client session, the built-in `net` helpers.
- [Protocol core](protocol.md): messages, headers, connection state machines, pull session.
- [Routing and handlers](routing.md): `Router`, `Handler`, `Mux`, middleware.
- [Function routing](function-routing.md): `FnMux` for function values and closures.
- [Multipart](multipart.md): `multipart/form-data` reading and writing.
- [Content and static files](content.md): ranges, conditional requests, static files.
- [Compression](compression.md): gzip and `Accept-Encoding`.
- [Cookies](cookies.md): server cookies and a client jar.
- [Utilities](utilities.md): media type parameters, HTTP dates, JSON tokens, the `str` API.
- [Architecture](architecture.md): design decisions.
- [Platforms](platforms.md): what runs where.
- [Troubleshooting](troubleshooting.md): memory growth, limits, common failures.
- [Changes in v0.3.0](changes-0.3.md): differences from v0.2.0.
- [Testing](testing.md): how to run the tests and what they compare against.

Signatures of all functions and classes: [MODULE_MAP.md](../MODULE_MAP.md).
