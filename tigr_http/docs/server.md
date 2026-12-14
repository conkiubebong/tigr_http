# Server

`tigr_http.netserver` serves many connections in one loop over tigr-net. Build natively with `daomai build`; see [installation](installation.md).

You call `srv.poll(timeout_ms)` repeatedly. All socket I/O happens inside it, and each call returns one event. `ev.conn_id` names the connection.

| Event | Meaning |
| --- | --- |
| `SE_NONE` | nothing happened within the timeout |
| `SE_OPEN`, `SE_CLOSED` | a connection opened or closed |
| `SE_REQUEST` | a whole request in `ev.request`, body included |
| `SE_HEAD`, `SE_DATA`, `SE_END` | a streamed request: head (`ev.expect_continue`), body pieces (`ev.data`), end (`ev.trailers`) |
| `SE_DRAINED` | the output queue is empty (after `want_drained`) |
| `SE_UPGRADED` | a `101` response was sent |
| `SE_CIPHER`, `SE_PLAIN` | replaceable transport, see below |

This server answers one request and shuts down:

```tigr
from tigr_http.netserver import ServerConfig, HttpServer, ServerEvent, http_listen, SE_REQUEST
from tigr_http.message import text_response

cfg: ServerConfig = ServerConfig()
srv: HttpServer = http_listen("127.0.0.1:8080", cfg)
if not srv.ok():
    print("cannot listen")
while srv.ok() and not srv.is_done():
    ev: ServerEvent = srv.poll(100)
    if ev.kind == SE_REQUEST:
        srv.respond(ev.conn_id, text_response(200, "you asked for " + ev.request.path() + "\n"))
        srv.shutdown(2000)
```

## Large request bodies

With `cfg.stream_over >= 0`, a request whose declared body is larger than that, and every chunked request, arrives as `SE_HEAD`, then `SE_DATA` pieces, then `SE_END`. Nothing is held by the server.

On `SE_HEAD` you can refuse early with `srv.reject(id, status, text)`, or, when `ev.expect_continue` is true, accept with `srv.send_continue(id)`. `cfg.max_stream_bytes` caps a streamed body (0 means `max_body_bytes`).

```tigr
from tigr_http.netserver import ServerConfig, HttpServer, ServerEvent, http_listen, SE_HEAD, SE_DATA, SE_END, SE_REQUEST
from tigr_http.message import text_response

cfg: ServerConfig = ServerConfig()
cfg.stream_over = 65536
cfg.max_stream_bytes = 1000000000
srv: HttpServer = http_listen("127.0.0.1:8080", cfg)
received: int = 0
while srv.ok():
    ev: ServerEvent = srv.poll(100)
    if ev.kind == SE_HEAD:
        received = 0
        if ev.expect_continue:
            srv.send_continue(ev.conn_id)
    elif ev.kind == SE_DATA:
        received += len(ev.data)
    elif ev.kind == SE_END:
        srv.respond(ev.conn_id, text_response(200, str(received) + " bytes\n"))
    elif ev.kind == SE_REQUEST:
        srv.respond(ev.conn_id, text_response(200, str(len(ev.request.body)) + " bytes\n"))
```

The example keeps one counter, so it assumes one upload at a time. Keep state per `conn_id` for concurrent uploads.

## Large responses

`respond_stream(id, resp, length)` sends the head. A `length` of 0 or more is sent as `Content-Length`; -1 sends the body chunked. Then call `send(id, piece)` and finally `finish(id)`. `can_send(id)` is false while `cfg.max_output_pending` bytes are queued, which gives backpressure.

```tigr
from tigr_http.netserver import ServerConfig, HttpServer, ServerEvent, http_listen, SE_REQUEST
from tigr_http.message import Response

cfg: ServerConfig = ServerConfig()
srv: HttpServer = http_listen("127.0.0.1:8080", cfg)
target: int = 0
left: int = 0
while srv.ok():
    ev: ServerEvent = srv.poll(10)
    if ev.kind == SE_REQUEST:
        target = ev.conn_id
        left = 100
        resp: Response = Response(200)
        resp.headers.add("Content-Type", "application/octet-stream")
        srv.respond_stream(target, resp, -1)
    while left > 0 and srv.can_send(target):
        piece: list[int] = [65 for i in range(1024)]
        if srv.send(target, piece) < 0:
            left = 0
            break
        left -= 1
        if left == 0:
            srv.finish(target)
```

The example produces one response at a time. To send files or in-memory content with ranges, let the server do the work: see [content and static files](content.md).

## Limits

Set the fields of `ServerConfig` before `http_listen`. Sizes are bytes, times milliseconds.

| Field | Default | Effect |
| --- | --- | --- |
| `max_connections` | 1024 | more connections get `503` |
| `max_requests_per_conn` | 10000 | then the connection is closed |
| `head_timeout_ms` | 10000 | incomplete head gets `408` |
| `idle_timeout_ms` | 60000 | idle keep-alive connection is closed |
| `body_timeout_ms` | 30000 | stalled body gets `408` |
| `write_timeout_ms` | 30000 | a peer that does not read is dropped |
| `linger_ms` | 1000 | wait after closing the sending side |
| `max_head_bytes` | 65536 | |
| `max_headers` | 100 | |
| `max_line_bytes` | 16384 | |
| `max_body_bytes` | 10485760 | |
| `max_stream_bytes` | 0 | cap of a streamed body; 0 means `max_body_bytes` |
| `stream_over` | -1 | -1 never streams |
| `max_output_pending` | 262144 | threshold of `can_send` |
| `max_input_buffered` | 1048576 | read-ahead while a response is pending |
| `backlog` | 128 | |

## Shutdown and other calls

`shutdown(grace_ms)` stops accepting, lets running exchanges finish with `Connection: close`, closes idle connections now and the rest at the deadline. `is_done()` is true when all are gone.

Also available: `port()`, `connections()`, `remote(id)`, `pending(id)`, `want_drained(id)`, `flush_blocking(id, ms)`, `close(id)`.

After a `101` response, `take_upgraded(id)` returns the bytes already received for the next protocol, and `detach(id)` hands you the socket (a `tigr_net.Conn`).

## Replaceable transport (TLS hook)

With `cfg.layered = True` the server passes bytes through your layer:

1. `SE_CIPHER`: read them with `take_cipher_in(id)`.
2. Give the plain bytes back with `feed_plain(id, data)` (or `feed_plain_eof(id)`).
3. `SE_PLAIN`: take the HTTP output with `take_plain_out(id)`.
4. Queue the bytes for the socket with `queue_cipher_out(id, data)`.

`cipher_eof(id)` tells whether the peer closed, and `finish_layer_close(id)` closes after the queue is written. No TLS code is in this module. [`tests/net_srv.tg`](../../tests/net_srv.tg) drives this interface with an XOR stand-in layer and is a complete server with every feature above.
