# Architecture

## Sans-IO core, thin adapters

`ServerConn` and `ClientConn` are state machines fed with bytes that report events. `netserver` and `netclient` are the tigr-net adapters; they are plain functions and concrete classes with no virtual calls and no module variables, so they build for linux-x64, where `Handler` hierarchies do not. One loop serves any number of connections. A connection waiting for its answer is not read ahead beyond `max_input_buffered`, and `can_send` stops an answer from being produced beyond `max_output_pending`.

```mermaid
flowchart LR
    S[sockets] --> A[netserver / netclient] --> C[ServerConn / ClientConn] --> P[parser, serialize]
    C --> U[your code]
```

## Streaming

A body arrives as `EV_DATA` events. Around that: `Limits.max_stream_bytes`, `respond_length_head` and `respond_stream_data` for answers of known length, a per-request decision (`stream_over`), `Expect: 100-continue` under the application's control, early refusal (`reject`) and backpressure. There are no `Read`/`Write` interfaces like Go's `io`: the loop itself is the source and the sink.

## Multipart

A streaming state machine with the decisions of Go `mime/multipart`: preamble and epilogue ignored, a boundary counts only before white space, a line end or `--`, bare LF files, folded headers, transport padding. Rust `multer` agrees with Go on 42 of the 65 corpus cases; the other 23 are its own choices and are not followed.

## Content serving is a decision

`plan_content` returns status, headers and byte ranges; a cursor hands out the pieces. The same code serves a file, a buffer or a generated stream, and is tested against Go without I/O.

## Strict ownership

The core, netserver, netclient, multipart, serve, params, cookies, gzip and the static adapters are written to pass `daomai build --strict` (their dependencies may not). The exception is `server.tg` and `streams.tg` (`Mux.handle`, `serve_stream`), which store a handler passed to a method.

## Origin

The wire rules are implemented from RFC 9110, RFC 9111 (conditional requests), RFC 9112, RFC 2046, RFC 7578 and RFC 2231. Reference outputs for the golden vectors come from Rust [httparse](https://github.com/seanmonstar/httparse) 1.10.1 and [multer](https://github.com/rwf2/multer) 3.1.0, and Go [`net/http`](https://pkg.go.dev/net/http), `mime`, `mime/multipart` and `net/textproto` (go1.27.4). Design ideas, not code, also come from Rust `http`, `hyper` and `axum`, tower-http `ServeDir`, and Go `ServeMux`, `chi` and `httprouter`. No upstream source code is copied; see [LICENSE-UPSTREAM](../LICENSE-UPSTREAM).
