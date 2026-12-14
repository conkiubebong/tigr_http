# Changes in v0.3.0

Everything exported by 0.2.0 still exists and behaves the same on its documented paths. Changes:

- `PullSession.req` and `.ready` internals are gone; use `next_request()`. `PullSession(limits)` sets `limits.max_stream_bytes = 0` (a buffering session never streams).
- `ChunkDecoder` keeps the three limits it needs as integers instead of a reference to the `Limits` object, and `take_out()` returns a copy of the pending bytes.
- `Limits` gained `max_stream_bytes` (default 0, unchanged behavior), `copy()` and `request_body_cap()`. `Request.copy()`, `Response.copy()`, `Headers.copy()` and `Framing.assign()` are new.
- A constructor that stores a `Limits` consumes it under `--strict` (`ServerConn(lim)` moves `lim`). The socket helpers in `stream.tg` copy the limits they are given.
- `Event.request`, `.response` and `.trailers` of `ServerConn` and `ClientConn` are copies of what the parser built.
- `Mux.route()` is new, and a route whose handler was never appended answers 500.
- `ClientConn.send_request_head_length`, `ServerConn.respond_length_head` and `response_done` are new.
- The private class `_Src` of `parser.tg` changed its method signature; it was never exported.

## Since v0.3.0 (unreleased)

- `tigr_http.gzip` imports `compression.compression_stream`; see [compression](compression.md).
- Documentation, license and module map are inside `tigr_http/`.
