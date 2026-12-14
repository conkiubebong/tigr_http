# tigr-http

HTTP/1.1 for Tigr: a sans-IO parser and connection state machines with byte bodies, a server and a client over tigr-net with streaming bodies, multipart/form-data, ranges and conditional requests, static files, gzip, cookies and routing.

## Install

```sh
daomai install tigr-http
daomai install tigr-net     # needed by the socket server and client
```

`daomai install` does not install dependencies. See [installation](tigr_http/docs/installation.md) for what each import needs.

## Quick example

A server on `http://127.0.0.1:8080`. It needs tigr-net and a native build (`daomai build`); sockets of tigr-net do not work under `daomai run`.

```tigr
from tigr_http.netserver import ServerConfig, HttpServer, ServerEvent, http_listen, SE_REQUEST
from tigr_http.message import text_response

cfg: ServerConfig = ServerConfig()
srv: HttpServer = http_listen("127.0.0.1:8080", cfg)
while srv.ok():
    ev: ServerEvent = srv.poll(100)
    if ev.kind == SE_REQUEST:
        srv.respond(ev.conn_id, text_response(200, "hello\n"))
```

## Imports

All imports are under `tigr_http`.

| Import | What it is | Documentation |
| --- | --- | --- |
| `tigr_http` | package: messages, connections, pull session, client session, router, JSON, `str` API, built-in `net` helpers | [protocol core](tigr_http/docs/protocol.md) |
| `tigr_http.netserver` | server over tigr-net | [server](tigr_http/docs/server.md) |
| `tigr_http.netclient` | client over tigr-net | [client](tigr_http/docs/client.md) |
| `tigr_http.router`, `.server`, `.streams` | routing and handler classes | [routing and handlers](tigr_http/docs/routing.md) |
| `tigr_http.multipart` | multipart reader and writer | [multipart](tigr_http/docs/multipart.md) |
| `tigr_http.serve`, `.static_windows`, `.static_linux`, `.mimetypes` | ranges, conditional requests, static files | [content and static files](tigr_http/docs/content.md) |
| `tigr_http.gzip`, `.negotiate` | compression | [compression](tigr_http/docs/compression.md) |
| `tigr_http.cookies` | cookies | [cookies](tigr_http/docs/cookies.md) |

Verified targets: windows-x64 and linux-x64, with the exceptions listed in [platforms](tigr_http/docs/platforms.md).

## Documentation

Start at the [documentation index](tigr_http/docs/README.md). The signatures are in [MODULE_MAP.md](tigr_http/MODULE_MAP.md).

## License

MIT, see [LICENSE](tigr_http/LICENSE). Notices for the reference projects are in [LICENSE-UPSTREAM](tigr_http/LICENSE-UPSTREAM).
