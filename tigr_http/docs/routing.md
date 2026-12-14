# Routing and handlers

## Router

`Router` matches a method and a path to a handler number. Patterns have literal parts, `{name}` parameters and a final `{*name}` wildcard. Literal paths beat parameters, parameters beat wildcards. A known path with another method gives 405 with the `Allow` value, and `HEAD` falls back to `GET`. Captured values are not percent-decoded.

`add` returns false for an invalid or conflicting pattern. `mount(prefix, child)` copies a group of routes under a literal prefix.

```tigr
from tigr_http.router import Router, RouteMatch

router: Router = Router()
router.add("GET", "/users/{id}", 0)
router.add("GET", "/files/{*rest}", 1)

api: Router = Router()
api.add("GET", "/ping", 2)
router.mount("/api", api)

m: RouteMatch = router.resolve("GET", "/users/42")
print(str(m.status) + " " + str(m.handler_id) + " " + m.params["id"])
f: RouteMatch = router.resolve("HEAD", "/files/a/b.txt")
print(str(f.status) + " " + f.params["rest"])
n: RouteMatch = router.resolve("POST", "/api/ping")
print(str(n.status) + " " + n.allow)
```

Pass `resolve` the path without the query string (`req.path()`).

## Handlers, Mux, middleware

`tigr_http.server` uses class hierarchies (virtual calls). It builds for windows-x64 and runs in the interpreter. For linux-x64 use `Router` with `PullSession` or the [server](server.md).

Override `Handler.serve`. `Mux` routes to handlers and exposes captures as `req.param(name)`. It has `handle`, `get`, `post`, `put`, `delete` and `set_not_found`. `SetHeader` and `MaxBody` are ready-made `Middleware`. `Session` joins a handler with a connection: feed it bytes and write what it returns.

```tigr
from tigr_http.message import Limits, Request, Response, text_response
from tigr_http.server import Handler, Mux, SetHeader, Session
from tigr_http._bytes import utf8, decode_all


class Hello(Handler):
    def serve(self, req: Request) -> Response:
        return text_response(200, "hello " + req.param("name") + "\n")


mux: Mux = Mux()
mux.get("/hello/{name}", Hello())
app: SetHeader = SetHeader(mux, "Server", "demo")
session: Session = Session(app, Limits())
out: list[int] = session.feed(utf8("GET /hello/tigr HTTP/1.1\r\nHost: x\r\n\r\n"))
print(decode_all(out))
```

`Mux.handle` and its shortcuts do not pass `daomai --strict`, because a method cannot take ownership of an argument. Use `route`, which returns the index your handler must have in `handlers`:

```tigr
from tigr_http.message import Request, Response, text_response
from tigr_http.server import Handler, Mux


class Pong(Handler):
    def serve(self, req: Request) -> Response:
        return text_response(200, "pong")


mux: Mux = Mux()
if mux.route("GET", "/ping") >= 0:
    mux.handlers.append(Pong())
req: Request = Request("GET", "/ping")
print(mux.serve(req).body_text())
```

## Stream loops

`tigr_http.streams` has `Stream`, `BufferStream` (in memory), `NetStream` (a `net` socket), `serve_stream`, `serve_listener` and `exchange`. These use virtual calls too.

```tigr
from tigr_http.message import Limits, Request, Response, text_response
from tigr_http.server import Handler
from tigr_http.streams import BufferStream, serve_stream
from tigr_http._bytes import utf8, decode_all


class Ok(Handler):
    def serve(self, req: Request) -> Response:
        return text_response(200, "ok")


stream: BufferStream = BufferStream(utf8("GET / HTTP/1.1\r\nHost: x\r\n\r\n"))
print(serve_stream(stream, Ok(), Limits()))
print(decode_all(stream.written))
```
