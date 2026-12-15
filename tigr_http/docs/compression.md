# Compression

## Version requirement

`tigr_http.gzip` imports `compression.compression_stream`. That needs the `compression/` folder layout of tigr_compression, which is newer than its v0.2.0 release, and a tigr_deflate that provides `deflate.deflate_encoder`, which its v0.2.0 release does not under that name. Until newer releases exist, pass checkouts of both repositories with `--path`. The released tigr_http v0.3.0 is built for the v0.2.0 releases.

The other dependencies are listed in [installation](installation.md).

## Using it

```tigr
from tigr_http.gzip import compress_response, gunzip_request, GzipStream, gunzip_body
from tigr_http.message import Request, Response, text_response
from tigr_http._bytes import utf8

req: Request = Request("GET", "/")
req.headers.add("Accept-Encoding", "gzip")
page: str = "".join(["<li>a compressible line</li>\n" for i in range(100)])
resp: Response = text_response(200, page, "text/html")
print(compress_response(req, resp))
print(resp.headers.get("Content-Encoding") + " " + resp.headers.get("Vary"))

upload: Request = Request("POST", "/")
upload.headers.add("Content-Encoding", "gzip")
upload.body = resp.body[0:len(resp.body)]
print(gunzip_request(upload, 1000000))

stream: GzipStream = GzipStream(6)
wire: list[int] = stream.feed(utf8("first "))
for b in stream.sync():
    wire.append(b)
for b2 in stream.finish():
    wire.append(b2)
print(len(gunzip_body(wire, 1000)))
```

- `compress_response(req, resp, min_bytes=256, level=6)` compresses in place when the client accepts gzip, the status is 200, 201, 203, 400, 404 or 500, the body has at least `min_bytes`, the type is compressible, the response has no `Content-Encoding`, `Content-Range` or `Cache-Control: no-transform`, and the result is smaller. An `ETag` becomes weak and `Vary: Accept-Encoding` is added.
- `wants_gzip` answers whether it would.
- `start_gzip_stream(req, resp)` prepares headers for a streamed body; then use `GzipStream.feed`, `sync` and `finish`.
- `gunzip_request(req, max_bytes)` replaces a gzip request body by its decompressed bytes and returns false when it is corrupt or too large. `gunzip_body` returns `[-1]` in that case.

To serve precompressed files without compressing at run time, see [content and static files](content.md).

## Negotiation

`tigr_http.negotiate` needs no compression library.

```tigr
from tigr_http.negotiate import encoding_quality, accepts_encoding, compressible_type
from tigr_http.message import Request

req: Request = Request("GET", "/")
req.headers.add("Accept-Encoding", "gzip;q=0.5, br")
print(encoding_quality("gzip;q=0.5, br", "gzip"))
print(accepts_encoding(req, "br"))
print(compressible_type("application/json; charset=utf-8"))
```

Qualities are in thousandths; -1 means the header does not mention the coding.

In long-running servers, read the memory note in [troubleshooting](troubleshooting.md) first.
