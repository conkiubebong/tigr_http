# Content and static files

## Ranges and conditional requests

`plan_content(req, info, boundary)` is Go's `http.ServeContent` as a pure decision. From the request and a `ContentInfo(size, modtime, etag, content_type)` it returns a `ServePlan`: the status (200, 206, 304, 412 or 416), the headers, and the byte ranges to send. A `BodyCursor` walks the plan in bounded pieces.

```tigr
from tigr_http.serve import ContentInfo, ServePlan, BodyCursor, plan_content, make_boundary, SEG_LITERAL
from tigr_http.message import Request

data: list[int] = [65 + i % 26 for i in range(100)]
req: Request = Request("GET", "/a.txt")
req.headers.add("Range", "bytes=10-19")
plan: ServePlan = plan_content(req, ContentInfo(len(data), 0, "\"v1\"", "text/plain"), make_boundary(1))
print(str(plan.status) + " " + plan.headers.get("Content-Range"))
cursor: BodyCursor = BodyCursor()
out: list[int] = []
while True:
    k: int = cursor.advance(plan, 4096)
    if k == 0:
        break
    piece: list[int] = []
    if k == SEG_LITERAL:
        piece = cursor.data[0:len(cursor.data)]
    else:
        piece = data[cursor.offset:cursor.offset + cursor.count]
    for b in piece:
        out.append(b)
print(len(out))
```

Several ranges give `multipart/byteranges`. The module also has `parse_range`, `content_range`, `etag_for`, `scan_etag`, `etag_strong_match`, `etag_weak_match` and `clean_url_path`.

With the [server](server.md), `srv.serve_bytes(id, req, data, content_type, modtime, etag)` applies the plan to content in memory.

## Static files

`tigr_http.static_windows` and `tigr_http.static_linux` serve files over tigr_fs; see [installation](installation.md). Import the one for your target.

- `serve_file(srv, id, req, path, content_type="")` answers with one file. Methods other than `GET` and `HEAD` get 405.
- `serve_static(srv, id, req, root, url_path, content_type="")` serves a document root. A directory serves its `index.html` or 404; there is no listing.
- `pump_files(srv)` must be called in the server loop after `poll`. It reads the next 64 KiB of each file being sent.

```tigr
from tigr_http.netserver import ServerConfig, HttpServer, ServerEvent, http_listen, SE_REQUEST
from tigr_http.static_windows import serve_static, pump_files

cfg: ServerConfig = ServerConfig()
srv: HttpServer = http_listen("127.0.0.1:8080", cfg)
while srv.ok():
    ev: ServerEvent = srv.poll(10)
    if ev.kind == SE_REQUEST:
        serve_static(srv, ev.conn_id, ev.request, "public", ev.request.path())
    pump_files(srv)
```

`Last-Modified` and a strong `ETag` come from the file size and modification time. When the client accepts gzip and `name.gz` exists beside the file, it is sent with `Content-Encoding: gzip` and `Vary`.

`clean_url_path` decodes `%XX`, resolves `.` and `..` so the path cannot leave the root, and returns `"?"` for a bad escape, NUL, backslash or colon (answered with 400).

The content type comes from the extension table in `tigr_http.mimetypes` (`guess_type`, `guess_type_or_octet_stream`, `extension_of`). The table holds common types only; pass `content_type` for others, for example from tigr_mime. An unknown extension gives `application/octet-stream`, content is not sniffed, and a file that changes while it is sent is not detected.
