# Protocol core

The core owns no socket and no clock. You give it bytes (`list[int]`, 0 to 255) and it gives back events and bytes.

## Messages and headers

`Request` and `Response` carry byte bodies; `body_text()` and `set_body_text()` convert UTF-8. `Request.path()` and `Request.query()` split the target. `text_response(status, text, content_type)` and `bytes_response(status, content_type, data)` build responses; `reason_phrase(status)` gives the standard text.

`Headers` is an ordered multi-map with case-insensitive names: `add`, `set`, `get`, `get_all`, `has`, `has_token`, `joined`, `count`, `remove`, `to_dict`, `copy`, `valid`. `canonical_key` follows Go's `CanonicalMIMEHeaderKey`.

```tigr
from tigr_http.headers import Headers, canonical_key
from tigr_http.message import Request, Response, bytes_response, reason_phrase

h: Headers = Headers()
h.add("set-cookie", "a=1")
h.add("Set-Cookie", "b=2")
print(str(h.count("SET-COOKIE")))
print(canonical_key("content-TYPE"))

req: Request = Request("GET", "/search?q=tigr")
print(req.path() + " " + req.query())

resp: Response = bytes_response(404, "application/octet-stream", [1, 2, 3])
print(str(resp.status) + " " + reason_phrase(resp.status) + " " + str(len(resp.body)))
```

## Server side without I/O

`PullSession` joins a `ServerConn` with a request collector. It uses no virtual calls, so it builds on every target.

```tigr
from tigr_http.message import Limits, Request, text_response
from tigr_http.pull import PullSession
from tigr_http._bytes import utf8, decode_all

session: PullSession = PullSession(Limits())
early: list[int] = session.feed(utf8("GET /hi HTTP/1.1\r\nHost: x\r\n\r\n"))
req: Request = session.next_request()
while req.method != "":
    out: list[int] = session.respond(text_response(200, "hello " + req.path()))
    print(decode_all(out))
    req = session.next_request()
```

`feed` returns bytes that must be written at once (`100 Continue`, error responses). `closed()` and `upgraded()` report the end of the HTTP exchange.

## Connection state machines

`ServerConn` and `ClientConn` (`tigr_http.conn`) report `Event` values from `poll()`: `EV_NEED_DATA`, `EV_HEAD`, `EV_DATA`, `EV_END`, `EV_ERROR`, `EV_CLOSED`, `EV_PAUSED` and `EV_INFO`.

`ClientConn.reset_transport()` prepares a client parser for a new transport
with the same limits. It discards unread bytes, including buffered upgrade
data and incomplete responses. Call it only when retiring the old transport.

```tigr
from tigr_http.conn import ServerConn, ClientConn, Event, EV_NEED_DATA, EV_HEAD, EV_END
from tigr_http.message import Limits, Request, text_response

client: ClientConn = ClientConn(Limits())
server: ServerConn = ServerConn(Limits())
req: Request = Request("GET", "/")
req.headers.add("Host", "x")
server.receive(client.send_request(req))
e: Event = server.poll()
while e.kind != EV_NEED_DATA:
    if e.kind == EV_HEAD:
        print(e.request.method + " " + e.request.target)
    if e.kind == EV_END:
        break
    e = server.poll()
client.receive(server.respond(text_response(200, "done")))
a: Event = client.poll()
while a.kind != EV_END and a.kind != EV_NEED_DATA:
    if a.kind == EV_HEAD:
        print(str(a.response.status))
    a = client.poll()
```

Under `daomai build --strict` a connection takes ownership of the `Limits` you pass; give each one a fresh value or `limits.copy()`.

For streamed answers `ServerConn` has `respond_stream_head` (chunked) or `respond_length_head` (known length), then `respond_stream_data` and `respond_stream_end`.

`Limits` defaults: head 65536 bytes, 100 headers, body 10485760 bytes, line 16384, trailers 8192, chunk extensions 1024, `max_stream_bytes` 0.

## Lower level

`parser` (`parse_request_head`, `parse_response_head`, `request_framing`, `response_framing`, `ChunkDecoder`), `serialize` (`request_to_bytes`, `response_to_bytes`, `encode_chunk`, `encode_last_chunk`, ...) and `oneshot` (`parse_request_bytes`, `parse_response_bytes`) work on byte buffers. Serialization validates header names and values first, so a header cannot smuggle a second message.

```tigr
from tigr_http.oneshot import Parsed, P_OK, parse_request_bytes
from tigr_http.serialize import request_to_bytes
from tigr_http.message import Limits, Request

req: Request = Request("POST", "/x")
req.headers.add("Host", "x")
req.set_body_text("abc")
wire: list[int] = request_to_bytes(req)
p: Parsed = parse_request_bytes(wire, Limits())
if p.state == P_OK:
    print(p.request.method + " " + p.request.body_text() + " " + str(p.consumed == len(wire)))
```

The RFC rules and the choices made where references differ are in [architecture](architecture.md).
