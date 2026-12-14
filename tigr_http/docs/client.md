# Client

## Over tigr-net

`tigr_http.netclient` is a blocking client with streaming bodies in both directions. Build natively; see [installation](installation.md). `http_get` and `http_post` collect the whole response, bounded by `ClientConfig.max_body_bytes`.

This example expects a server on `127.0.0.1:8080`, such as the one in [server](server.md).

```tigr
from tigr_http.netclient import ClientConfig, Fetched, http_get, http_post

cfg: ClientConfig = ClientConfig()
got: Fetched = http_get("http://127.0.0.1:8080/hello", cfg)
if got.ok:
    print(str(got.response.status) + " " + got.response.body_text())
else:
    print(got.error)

body: list[int] = [104, 105]
sent: Fetched = http_post("http://127.0.0.1:8080/data", "text/plain", body, cfg)
if sent.ok:
    print(str(sent.response.status))
else:
    print(sent.error)
```

For large bodies use `http_open`, which returns a `ClientStream`. Declare the request length in `send_head` (-1 sends chunked), send pieces, call `end_request`, then `read_head` and `read_data` until `done`.

```tigr
from tigr_http.netclient import ClientConfig, ClientStream, http_open
from tigr_http.message import Request

s: ClientStream = http_open("127.0.0.1:8080", 5000, ClientConfig())
if s.ok:
    req: Request = Request("PUT", "/upload")
    req.headers.add("Host", "127.0.0.1:8080")
    piece: list[int] = [120 for i in range(1000)]
    s.send_head(req, 3000)
    for i in range(3):
        s.send_data(piece)
    s.end_request()
    if s.read_head():
        print(str(s.response.status))
        total: int = 0
        while s.ok and not s.done:
            part: list[int] = s.read_data()
            total += len(part)
        print(str(total) + " bytes")
    s.close()
if not s.ok:
    print(s.err)
```

`reusable()` is true when the connection can carry another request.

Defaults of `ClientConfig`: `timeout_ms` 30000, `max_head_bytes` 65536, `max_body_bytes` 10485760, `max_stream_bytes` 0, `max_headers` 100.

The client speaks `http://` only. It does not follow redirects, pool connections or do TLS.

## Sans-IO session

`ClientSession` (`tigr_http.client`) performs one exchange without owning a socket, so it works over any transport, TLS included. `start` returns the bytes to send; `feed` what arrives until `done()` or `failed()`.

```tigr
from tigr_http.client import ClientSession, Target, split_url, build_get
from tigr_http.message import Limits
from tigr_http._bytes import utf8

t: Target = split_url("http://example.com/index?x=1")
session: ClientSession = ClientSession(Limits())
wire: list[int] = session.start(build_get(t))
print(str(len(wire)) + " bytes to send to " + t.host + ":" + str(t.port))
session.feed(utf8("HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok"))
if session.done():
    print(str(session.response.status) + " " + session.response.body_text())
print(session.reusable())
```

## Over the built-in `net` module

`tigr_http.stream` needs no other module. It is text based: `net` carries UTF-8 text, so bodies that are not valid UTF-8 are not binary safe on a socket. It reads at most 4096 bytes per call. `do_request` accepts only `http://` URLs with an IPv4 address or `localhost`.

```tigr
from tigr_http.stream import fetch, post, FetchResult
from tigr_http.message import Limits

got: FetchResult = fetch("http://127.0.0.1:8080/hello", Limits())
if got.ok:
    print(str(got.response.status) + " " + got.response.body_text())
else:
    print(got.error)

body: list[int] = [104, 105]
sent: FetchResult = post("http://127.0.0.1:8080/data", "text/plain", body, Limits())
print(sent.ok)
```

The same module has `do_request(url, req, limits)`, `exchange_socket`, `socket_read`, `socket_write` and `socket_accept`. `tigr_http.streams.exchange` does the same over any `Stream`.

`tigr_http.transport` is the older `str` helper set: `request_once`, `receive_request`, `send_response`, `serve_once`, `serve_routed_once` and `serve_routed_n`. The serving functions take a listener from `net.tcp_listen`; the routed ones also take a `Router` and a table of prepared `HttpResponse` values.

```tigr
import net
from tigr_http.router import Router
from tigr_http.wire import HttpResponse
from tigr_http.transport import serve_routed_n

router: Router = Router()
router.add("GET", "/hello", 1)
responses: dict[int, HttpResponse] = {1: HttpResponse(200, "OK", {}, "hello\n")}
listener: int = net.tcp_listen("127.0.0.1", 8080)
print(serve_routed_n(listener, router, responses, 2))
net.close(listener)
```
